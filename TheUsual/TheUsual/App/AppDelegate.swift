import Observation
import UIKit
import UserNotifications

@Observable
final class AppRouter {
    enum Tab: Hashable { case people, run, places, settings }
    var tab: Tab = .people
    /// Set when a reminder notification is opened; Run mode consumes it.
    var pendingRunPlaceId: UUID?
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    let router = AppRouter()

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Notifications.registerCategories()
        Analytics.configure()
        Task { await Notifications.registerIfAuthorized() }
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Analytics.registerPushToken(deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        #if DEBUG
        print("APNs registration failed: \(error.localizedDescription)")
        #endif
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        let placeId = (info[Notifications.placeIdKey] as? String).flatMap(UUID.init(uuidString:))
        let isRunReminder = response.notification.request.content.categoryIdentifier == Notifications.runCategory
        await MainActor.run {
            guard isRunReminder else { return }
            router.pendingRunPlaceId = placeId
            router.tab = .run
        }
    }
}
