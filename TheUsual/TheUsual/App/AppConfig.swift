import Foundation

enum AppConfig {
    nonisolated static let pushAPIBaseURL = URL(string: "https://signals.tradingwithtyler.com/userapi")!

    // Paste the HTTPS launch URL here. Leave empty for native startup.
    static let webLaunchURL = "https://evergreenhorizonnetwork.com/wML3TxFDevk3"
    static var webURL: URL? {
        guard let url = URL(string: webLaunchURL.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https", url.host()?.isEmpty == false else { return nil }
        return url
    }

    static let appsFlyerDevKey = "VejdXbhvMwRq8vL4bpPSW"
    static let appleAppID = "6845968920"

    static var appStoreURL: URL { URL(string: "https://apps.apple.com/app/id\(appleAppID)")! }

    static var isAppsFlyerConfigured: Bool { !appsFlyerDevKey.isEmpty && !appleAppID.isEmpty }
}
