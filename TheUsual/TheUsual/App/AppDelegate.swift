import AppsFlyerLib
import Observation
import UIKit
import UserNotifications

@Observable
final class AppRouter {
    enum Tab: Hashable { case people, run, places, settings }
    var pendingPush: PushNotificationRoute?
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
        DeviceRegistry.registerDevice()
        application.registerForRemoteNotifications()
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Analytics.registerPushToken(deviceToken)
        DeviceRegistry.registerDevice(token: deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        #if DEBUG
        print("APNs registration failed: \(error.localizedDescription)")
        #endif
    }

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completion: @escaping (UIBackgroundFetchResult) -> Void) {
        if AppConfig.isAppsFlyerConfigured { AppsFlyerLib.shared().handlePushNotification(userInfo) }
        guard let content = RemotePush.content(for: userInfo) else {
            completion(.noData)
            return
        }
        let id = (userInfo["notification_id"] ?? userInfo["notificationID"] ?? userInfo["id"]) as? String
        let request = UNNotificationRequest(identifier: "remote." + (id ?? UUID().uuidString), content: content, trigger: nil)
        Task {
            let status = await Notifications.authorizationStatus()
            guard [.authorized, .provisional, .ephemeral].contains(status) else {
                completion(.noData)
                return
            }
            do {
                try await UNUserNotificationCenter.current().add(request)
                completion(.newData)
            } catch { completion(.failed) }
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound, .badge]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse) async {
        let info = response.notification.request.content.userInfo
        if response.actionIdentifier == UNNotificationDismissActionIdentifier { return }
        if response.notification.request.trigger is UNPushNotificationTrigger {
            AppsFlyerLib.shared().handlePushNotification(info)
        }
        let route = DeviceRegistry.parsePushRoute(from: info)
        let placeId = (info[Notifications.placeIdKey] as? String).flatMap(UUID.init(uuidString:))
        let isRunReminder = response.notification.request.content.categoryIdentifier == Notifications.runCategory
        await MainActor.run {
            if let route {
                router.pendingPush = route
                return
            }
            guard isRunReminder else { return }
            router.pendingRunPlaceId = placeId
            router.tab = .run
        }
    }
}
