import SwiftUI
import WebKit

struct WebView: View {
    let relay: WebSession
    @State private var keypadInput = ""

    var body: some View {
        ZStack {
            WebSurface(pane: relay.webViewPane)
                .opacity(relay.probeState == .admitted ? 1 : 0)
            if relay.probeState != .admitted { ProgressView() }
            if let reason = relay.blockReason {
                lockedBanner(reason)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .alert(promptHeader, isPresented: Binding(get: { relay.activePrompt != nil }, set: { if !$0 { resolvePrompt(false) } }),
               presenting: relay.activePrompt) { prompt in
            switch prompt.kind {
            case .notice:
                Button("OK") { resolvePrompt(true) }
            case .verify:
                Button("Cancel", role: .cancel) { resolvePrompt(false) }
                Button("OK") { resolvePrompt(true) }
            case .keypad:
                TextField("", text: $keypadInput)
                Button("Cancel", role: .cancel) { resolvePrompt(false) }
                Button("OK") { resolvePrompt(true) }
            }
        } message: { prompt in
            Text(prompt.message)
        }
        .onChange(of: relay.activePrompt?.id) { _, _ in
            if case .keypad(let text) = relay.activePrompt?.kind { keypadInput = text ?? "" }
        }
    }

    private var promptHeader: String {
        relay.activePrompt?.host.isEmpty == false ? relay.activePrompt!.host : String(localized: "This page says")
    }

    private func resolvePrompt(_ accepted: Bool) {
        guard let prompt = relay.activePrompt else { return }
        relay.activePrompt = nil
        prompt.completion(accepted, keypadInput)
    }

    private func lockedBanner(_ message: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark").font(.largeTitle).foregroundStyle(DS.primarySolid)
            Text("Couldn’t open the page").font(.headline).foregroundStyle(.primary)
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Try Again") { relay.retry() }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: 200)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .padding(24)
    }
}

struct WebSurface: UIViewRepresentable {
    let pane: WKWebView
    func makeUIView(context: Context) -> WKWebView { pane }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
