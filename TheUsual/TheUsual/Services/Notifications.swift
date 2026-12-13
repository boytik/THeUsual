import UIKit
import UserNotifications

enum Notifications {
    static let runCategory = "RUN_REMINDER"
    static let startRunAction = "START_RUN"
    static let placeIdKey = "placeId"

    static func registerCategories() {
        let start = UNNotificationAction(identifier: startRunAction, title: "Start the run", options: [.foreground])
        let category = UNNotificationCategory(identifier: runCategory, actions: [start], intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Asks for permission and registers for remote pushes. Returns whether alerts are allowed.
    @discardableResult
    static func requestAuthorization() async -> Bool {
        let granted = (try? await UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        if granted { UIApplication.shared.registerForRemoteNotifications() }
        return granted
    }

    static func registerIfAuthorized() async {
        let status = await authorizationStatus()
        if status == .authorized || status == .provisional {
            UIApplication.shared.registerForRemoteNotifications()
        }
    }

    /// Replaces all scheduled reminder notifications with the current set.
    static func reschedule(_ reminders: [Reminder], places: [Place]) {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        for reminder in reminders where reminder.isEnabled {
            let placeName = reminder.placeId.flatMap { id in places.first { $0.id == id }?.name }
            for weekday in reminder.weekdays {
                let content = UNMutableNotificationContent()
                content.title = reminder.title
                content.body = placeName.map { "Time for the \($0) run. Everyone's usual is ready." }
                    ?? "Time for a run. Everyone's usual is ready."
                content.sound = .default
                content.categoryIdentifier = runCategory
                if let id = reminder.placeId { content.userInfo = [placeIdKey: id.uuidString] }

                var comps = DateComponents()
                comps.weekday = weekday
                comps.hour = reminder.hour
                comps.minute = reminder.minute
                let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
                center.add(UNNotificationRequest(identifier: "\(reminder.id)-\(weekday)", content: content, trigger: trigger))
            }
        }
    }
}
