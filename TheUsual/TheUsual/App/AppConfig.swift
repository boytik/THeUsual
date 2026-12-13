import Foundation

enum AppConfig {
    // TODO: fill in from the AppsFlyer dashboard and App Store Connect before release.
    static let appsFlyerDevKey = "YOUR_APPSFLYER_DEV_KEY"
    static let appleAppID = "0000000000"

    static var appStoreURL: URL { URL(string: "https://apps.apple.com/app/id\(appleAppID)")! }

    static var isAppsFlyerConfigured: Bool { !appsFlyerDevKey.hasPrefix("YOUR_") }
}
