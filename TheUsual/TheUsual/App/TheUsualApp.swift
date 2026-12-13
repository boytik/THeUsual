import SwiftUI

@main
struct TheUsualApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var store = Store()
    @AppStorage("didCompleteOnboarding") private var didCompleteOnboarding = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if didCompleteOnboarding {
                    RootView()
                } else {
                    OnboardingView { didCompleteOnboarding = true }
                }
            }
            .environment(store)
            .environment(delegate.router)
            .preferredColorScheme(.dark)
            .tint(DS.primarySolid)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && didCompleteOnboarding { Analytics.start() }
        }
    }
}
