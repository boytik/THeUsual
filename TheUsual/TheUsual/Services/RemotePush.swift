import UserNotifications

enum RemotePush {
    nonisolated static func content(for info: [AnyHashable: Any]) -> UNMutableNotificationContent? {
        guard info["af-uinstall-tracking"] == nil, info["af-uninstall-tracking"] == nil,
              (info["aps"] as? [String: Any])?["alert"] == nil else { return nil }
        let nested = (info["data"] ?? info["notification"] ?? info["payload"]) as? [String: Any]
        func field(_ keys: String...) -> String {
            for source in [info, nested ?? [:]] {
                for key in keys {
                    if let text = (source[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !text.isEmpty { return text }
                }
            }
            return ""
        }
        let content = UNMutableNotificationContent()
        content.title = field("title")
        content.subtitle = field("subtitle")
        content.body = field("body", "message", "text")
        guard !content.title.isEmpty || !content.body.isEmpty else { return nil }
        let sound = field("sound")
        content.sound = sound.isEmpty || sound == "default" ? .default : UNNotificationSound(named: .init(rawValue: sound))
        if let route = DeviceRegistry.parsePushRoute(from: info) {
            var fields: [String: String] = [:]
            fields["url"] = route.url?.absoluteString
            fields["pid"] = route.pid
            content.userInfo = fields
        }
        return content
    }
}
