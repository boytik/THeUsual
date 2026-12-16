import SwiftUI
import WebKit

@MainActor
@Observable
final class WebSession: NSObject {
    let webViewPane: WKWebView

    var blockReason: String?

    private(set) var primaryDomain: String?
    enum EntryProbeState: Equatable {
        case idle
        case knocking
        case opening
        case admitted
        case declined
    }
    var probeState: EntryProbeState = .idle

    struct WebPrompt: Identifiable {
        enum Kind { case notice, verify, keypad(defaultText: String?) }
        let id = UUID()
        let kind: Kind
        let message: String
        let host: String
        let completion: (Bool, String?) -> Void
    }
    var activePrompt: WebPrompt?

    private var documentCheck: Task<Void, Never>?
    private var probeDeadline: Task<Void, Never>?

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.isFraudulentWebsiteWarningEnabled = true
        configuration.dataDetectorTypes = [.phoneNumber, .link, .address]

        // Expose the installation ID only to the configured site, never to third-party frames.
        if let origin = AppConfig.webURL?.host()?.lowercased() {
            let script = """
            if (location.protocol === 'https:' && location.hostname === '\(origin)') {
                window.__native = {device_id: '\(DeviceRegistry.webDeviceID)'};
            }
            """
            configuration.userContentController.addUserScript(WKUserScript(
                source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        webViewPane = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        webViewPane.allowsBackForwardNavigationGestures = true
        webViewPane.allowsLinkPreview = true
        webViewPane.navigationDelegate = self
        webViewPane.uiDelegate = self
        webViewPane.backgroundColor = .black
        webViewPane.underPageBackgroundColor = .black
        webViewPane.isOpaque = false

        let refresh = UIRefreshControl()
        refresh.addTarget(self, action: #selector(refreshPage(_:)), for: .valueChanged)
        webViewPane.scrollView.refreshControl = refresh

    }

    private(set) var lastCheckedDestination: URL?

    func openDestination(_ destination: URL) {
        blockReason = nil
        lastCheckedDestination = destination
        webViewPane.load(URLRequest(url: destination))
    }

    func beginEntryProbe(_ checkpoint: URL, timeout: TimeInterval = 20) {
        blockReason = nil
        lastCheckedDestination = checkpoint
        documentCheck?.cancel()
        probeDeadline?.cancel()
        probeState = .knocking
        webViewPane.load(URLRequest(url: checkpoint, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout))
        probeDeadline = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .seconds(timeout))
                self?.abortEntryProbe()
            } catch {}
        }
    }

    func abortEntryProbe() {
        guard probeState == .knocking || probeState == .opening else { return }
        declineEntryProbe()
    }

    private func declineEntryProbe() {
        documentCheck?.cancel()
        probeDeadline?.cancel()
        probeState = .declined
        blockReason = nil
        webViewPane.stopLoading()
    }

    static func acceptsGateCode(_ statusCode: Int) -> Bool {
        (200..<400).contains(statusCode) && statusCode != 204 && statusCode != 205
    }

    static func isOurHost(_ url: URL?, primaryDomain: String? = nil) -> Bool {
        guard let host = url?.host()?.lowercased(), !host.isEmpty else { return false }
        if host == AppConfig.webURL?.host()?.lowercased() { return true }
        if let primaryDomain, !primaryDomain.isEmpty,
           host == primaryDomain || host.hasSuffix("." + primaryDomain) {
            return true
        }
        return false
    }

    static func requiresExternalHandoff(_ target: URL, from origin: URL? = nil, primaryDomain: String? = nil) -> Bool {
        guard let scheme = target.scheme?.lowercased() else { return false }
        if !["http", "https", "about", "data", "blob", "file"].contains(scheme) {
            return true
        }
        guard scheme == "http" || scheme == "https" else { return false }
        return !isOurHost(target, primaryDomain: primaryDomain)
    }

    func retry() {
        if let address = webViewPane.url, address.absoluteString != "about:blank" {
            blockReason = nil
            webViewPane.reloadFromOrigin()
        } else if let lastCheckedDestination {
            openDestination(lastCheckedDestination)
        }
    }

    @objc private func refreshPage(_ control: UIRefreshControl) {
        webViewPane.reload()
        control.endRefreshing()
    }
}

extension WebSession: WKNavigationDelegate {
    func webView(_ pane: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let requestedTarget = navigationAction.request.url, let scheme = requestedTarget.scheme?.lowercased() else { return .allow }
        if !["http", "https", "about", "data", "blob", "file"].contains(scheme) {
            await UIApplication.shared.open(requestedTarget)
            return .cancel
        }

        let isProbing = probeState == .knocking || probeState == .opening
        let isMainOrNewWindow = navigationAction.targetFrame?.isMainFrame != false
        if !isProbing, isMainOrNewWindow,
           Self.requiresExternalHandoff(requestedTarget, from: pane.url, primaryDomain: primaryDomain) {
            await UIApplication.shared.open(requestedTarget)
            return .cancel
        }

        return .allow
    }

    func webView(_ pane: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        if (probeState == .knocking || probeState == .opening), navigationResponse.isForMainFrame {
            if let http = navigationResponse.response as? HTTPURLResponse,
               Self.acceptsGateCode(http.statusCode) {
                probeState = .opening
                return .allow
            } else {
                declineEntryProbe()
                return .cancel
            }
        }
        return .allow
    }

    func webView(_ pane: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        documentCheck?.cancel()
        blockReason = nil
    }

    func webView(_ pane: WKWebView, didFinish navigation: WKNavigation!) {
        if primaryDomain == nil,
           let scheme = pane.url?.scheme?.lowercased(),
           scheme == "http" || scheme == "https" {
            primaryDomain = pane.url?.host()?.lowercased()
        }
        pane.evaluateJavaScript("""
            if (window.__native && typeof window.twSetNativeDeviceId === 'function') {
                window.twSetNativeDeviceId(window.__native.device_id);
            }
            """)
        // A successful navigation can still return an empty HTML document.
        // Give client-rendered pages time to populate before showing an error.
        documentCheck?.cancel()
        documentCheck = Task { @MainActor [weak self, weak pane] in
            do {
                try await Task.sleep(for: .seconds(2))
                guard let self, let pane, !pane.isLoading, self.blockReason == nil else { return }
                let empty = try await pane.evaluateJavaScript("""
                    (() => {
                        const body = document.body;
                        if (!body) return true;
                        return !body.innerText.trim() && !body.querySelector(':scope > :not(script):not(style):not(link):not(meta):not(template)');
                    })()
                    """) as? Bool
                guard !Task.isCancelled, !pane.isLoading, self.blockReason == nil else { return }
                if self.probeState == .opening || self.probeState == .knocking {
                    if empty == false {
                        self.probeDeadline?.cancel()
                        self.probeState = .admitted
                    } else {
                        self.declineEntryProbe()
                    }
                } else if empty == true {
                    self.blockReason = String(localized: "The server returned an empty page. Please try again.")
                }
            } catch {
                guard !Task.isCancelled else { return }
                self?.abortEntryProbe()
            }
        }
    }

    func webView(_ pane: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        if probeState == .knocking || probeState == .opening {
            declineEntryProbe()
            return
        }
        recordFailure(error)
    }

    func webView(_ pane: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard (error as NSError).code != NSURLErrorCancelled else { return }
        if probeState == .knocking || probeState == .opening {
            declineEntryProbe()
            return
        }
        recordFailure(error)
    }

    func webViewWebContentProcessDidTerminate(_ pane: WKWebView) {
        documentCheck?.cancel()
        if probeState == .knocking || probeState == .opening {
            declineEntryProbe()
        }
        if probeState == .admitted || probeState == .idle {
            blockReason = String(localized: "Couldn’t open the page")
        }
    }

    private func recordFailure(_ error: Error) {
        guard probeState == .admitted || probeState == .idle else { return }
        let nsError = error as NSError
        guard nsError.code != NSURLErrorCancelled else { return }
        blockReason = nsError.localizedDescription
    }
}

extension WebSession: WKUIDelegate {
    func webView(_ pane: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let popupTarget = navigationAction.request.url {
            if Self.requiresExternalHandoff(popupTarget, from: pane.url, primaryDomain: primaryDomain) {
                UIApplication.shared.open(popupTarget)
                return nil
            }
            if let scheme = popupTarget.scheme?.lowercased(),
               scheme == "http" || scheme == "https",
               navigationAction.targetFrame == nil || navigationAction.targetFrame?.isMainFrame == false {
                pane.load(navigationAction.request)
            }
        }
        return nil
    }

    func webView(_ pane: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo) async {
        await withCheckedContinuation { continuation in
            activePrompt = WebPrompt(kind: .notice, message: message, host: frame.request.url?.host() ?? "") { _, _ in
                continuation.resume()
            }
        }
    }

    func webView(_ pane: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo) async -> Bool {
        await withCheckedContinuation { continuation in
            activePrompt = WebPrompt(kind: .verify, message: message, host: frame.request.url?.host() ?? "") { ok, _ in
                continuation.resume(returning: ok)
            }
        }
    }

    func webView(_ pane: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo) async -> String? {
        await withCheckedContinuation { continuation in
            activePrompt = WebPrompt(kind: .keypad(defaultText: defaultText), message: prompt,
                                          host: frame.request.url?.host() ?? "") { ok, text in
                continuation.resume(returning: ok ? (text ?? "") : nil)
            }
        }
    }
}
