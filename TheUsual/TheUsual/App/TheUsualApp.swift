import SwiftUI

@main
struct TheUsualApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var store = Store()
    @AppStorage("didCompleteOnboarding") private var didCompleteOnboarding = false
    @Environment(\.scenePhase) private var scenePhase

    @State private var webSession: WebSession?
    @State private var nativeMode = AppConfig.webURL == nil

    private func consumePush() {
        guard let route = delegate.router.pendingPush,
              nativeMode || webSession?.probeState == .admitted else { return }
        delegate.router.pendingPush = nil
        if let pid = route.pid { DeviceRegistry.reportPushClicked(pid: pid) }
        guard !nativeMode, let webSession, let url = route.url else { return }
        if WebSession.requiresExternalHandoff(url, primaryDomain: webSession.primaryDomain) {
            UIApplication.shared.open(url)
        } else {
            webSession.openDestination(url)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if !nativeMode {
                    if let webSession {
                        WebView(relay: webSession)
                    } else {
                        ProgressView().onAppear {
                            guard webSession == nil, let url = AppConfig.webURL else { return }
                            let session = WebSession()
                            webSession = session
                            session.beginEntryProbe(url)
                        }
                    }
                } else if didCompleteOnboarding {
                    RootView()
                } else {
                    OnboardingView { didCompleteOnboarding = true }
                }
            }
            .onChange(of: delegate.router.pendingPush, initial: true) { _, _ in consumePush() }
            .task(id: webSession?.probeState) {
                guard webSession?.probeState == .admitted else { return }
                await Analytics.requestTrackingAuthorization()
                while UIApplication.shared.applicationState != .active {
                    do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
                }
                if await Notifications.authorizationStatus() == .notDetermined {
                    await Notifications.requestAuthorization()
                }
            }
            .onChange(of: webSession?.probeState) { _, state in
                if state == .declined {
                    nativeMode = true
                    webSession = nil
                } else if state == .admitted {
                    Analytics.start()
                }
                consumePush()
            }
            .environment(store)
            .environment(delegate.router)
            .preferredColorScheme(.dark)
            .tint(DS.primarySolid)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && (didCompleteOnboarding || webSession?.probeState == .admitted) { Analytics.start() }
        }
    }
}
