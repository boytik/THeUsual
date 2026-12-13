import AppTrackingTransparency
import AppsFlyerLib
import Foundation

enum Analytics {
    static func configure() {
        guard AppConfig.isAppsFlyerConfigured else { return }
        let af = AppsFlyerLib.shared()
        af.appsFlyerDevKey = AppConfig.appsFlyerDevKey
        af.appleAppID = AppConfig.appleAppID
        // Holds the first launch event until the ATT prompt (shown after onboarding) is answered.
        af.waitForATTUserAuthorization(timeoutInterval: 60)
        #if DEBUG
        af.isDebug = true
        #endif
    }

    static func start() {
        guard AppConfig.isAppsFlyerConfigured else { return }
        AppsFlyerLib.shared().start()
    }

    static func requestTrackingAuthorization() async {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        _ = await ATTrackingManager.requestTrackingAuthorization()
    }

    static func registerPushToken(_ token: Data) {
        guard AppConfig.isAppsFlyerConfigured else { return }
        AppsFlyerLib.shared().registerUninstall(token)
    }

    static func log(_ event: Event, _ values: [String: Any] = [:]) {
        guard AppConfig.isAppsFlyerConfigured else { return }
        AppsFlyerLib.shared().logEvent(event.rawValue, withValues: values)
    }

    enum Event: String {
        case onboardingCompleted = "af_complete_registration"
        case personAdded = "person_added"
        case roundShared = "round_shared"
        case reminderCreated = "reminder_created"
        case inviteShared = "invite_shared"
    }
}
