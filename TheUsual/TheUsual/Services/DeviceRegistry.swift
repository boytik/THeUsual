import AppsFlyerLib
import Security
import UIKit

nonisolated struct DeviceRegistrationPayload: Encodable, Equatable, Sendable {
    let deviceId: String
    let platform: String
    let bundleId: String?
    let appVersion: String?
    let build: String?
    let osVersion: String?
    let locale: String?
    let apnsToken: String?
    let apnsEnv: String?
    let appsflyerId: String?
    let idfv: String?

    enum CodingKeys: String, CodingKey {
        case deviceId = "device_id"
        case platform
        case bundleId = "bundle_id"
        case appVersion = "app_version"
        case build
        case osVersion = "os_version"
        case locale
        case apnsToken = "apns_token"
        case apnsEnv = "apns_env"
        case appsflyerId = "appsflyer_id"
        case idfv
    }
}

nonisolated struct PushNotificationRoute: Equatable, Sendable {
    let url: URL?
    let pid: String?
}

@MainActor
enum DeviceRegistry {
    private static let installationID = deviceID()
    static var webDeviceID: String { installationID }
    private static var currentToken: String?
    private static var registration: Task<Void, Never>?

    nonisolated static let deviceIDService = "com.debragopka.app.device"
    nonisolated static let deviceIDAccount = "tw_device_id"

    nonisolated static func deviceID(
        service: String = deviceIDService,
        account: String = deviceIDAccount
    ) -> String {
        // Unsigned simulator builds may not have Keychain access.
        let cacheKey = service + "." + account
        let defaults = UserDefaults.standard
        if let existing = readDeviceID(service: service, account: account),
           isValidDeviceID(existing) {
            if defaults.string(forKey: cacheKey) != existing { defaults.set(existing, forKey: cacheKey) }
            return existing
        }
        if let cached = defaults.string(forKey: cacheKey), isValidDeviceID(cached) {
            storeDeviceID(cached, service: service, account: account)
            return cached
        }
        let generated = UUID().uuidString
        storeDeviceID(generated, service: service, account: account)
        defaults.set(generated, forKey: cacheKey)
        return generated
    }

    nonisolated static func readDeviceID(
        service: String = deviceIDService,
        account: String = deviceIDAccount
    ) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8) else {
            return nil
        }
        return value
    }

    @discardableResult
    nonisolated static func storeDeviceID(
        _ value: String,
        service: String = deviceIDService,
        account: String = deviceIDAccount
    ) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        let data = Data(value.utf8)
        let status = SecItemUpdate(query as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        guard status == errSecItemNotFound else { return status == errSecSuccess }

        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    nonisolated static func isValidDeviceID(_ value: String) -> Bool {
        guard (8...128).contains(value.count) else { return false }
        return value.unicodeScalars.allSatisfy { scalar in
            let v = scalar.value
            return (0x30...0x39).contains(v)
                || (0x41...0x5A).contains(v)
                || (0x61...0x7A).contains(v)
                || v == 0x2E || v == 0x5F || v == 0x3A || v == 0x2D
        }
    }

    nonisolated static func apnsEnvironment(provisionData: Data? = nil) -> String {
        let data = provisionData ?? Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision")
            .flatMap { try? Data(contentsOf: $0) }
        if let data, let parsed = parseAPNsEnvironment(fromMobileProvision: data) {
            return parsed
        }
        #if DEBUG
        return "sandbox"
        #else
        return "production"
        #endif
    }

    nonisolated static func parseAPNsEnvironment(fromMobileProvision data: Data) -> String? {
        let startMarker = Data("<plist".utf8)
        let endMarker = Data("</plist>".utf8)
        guard let startRange = data.range(of: startMarker),
              let endRange = data.range(of: endMarker, in: startRange.lowerBound..<data.endIndex) else {
            return nil
        }
        let plistData = data[startRange.lowerBound..<endRange.upperBound]
        guard let plist = try? PropertyListSerialization.propertyList(from: plistData, options: [], format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any],
              let apsEnv = entitlements["aps-environment"] as? String else {
            return nil
        }
        switch apsEnv.lowercased() {
        case "development", "sandbox", "dev", "debug":
            return "sandbox"
        case "production", "prod", "release":
            return "production"
        default:
            return nil
        }
    }

    static func currentPayload(apnsToken: String? = nil) -> DeviceRegistrationPayload {
        let resolvedToken = nonEmpty(apnsToken)
        let resolvedEnv = resolvedToken != nil ? apnsEnvironment() : nil
        return DeviceRegistrationPayload(
            deviceId: installationID,
            platform: "ios",
            bundleId: nonEmpty(Bundle.main.bundleIdentifier),
            appVersion: nonEmpty(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String),
            build: nonEmpty(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String),
            osVersion: nonEmpty(UIDevice.current.systemVersion),
            locale: nonEmpty(Locale.preferredLanguages.first ?? Locale.current.identifier),
            apnsToken: resolvedToken,
            apnsEnv: resolvedEnv,
            appsflyerId: AppConfig.isAppsFlyerConfigured ? nonEmpty(AppsFlyerLib.shared().getAppsFlyerUID()) : nil,
            idfv: nonEmpty(UIDevice.current.identifierForVendor?.uuidString)
        )
    }

    nonisolated static func makeRegisterRequest(
        payload: DeviceRegistrationPayload,
        baseURL: URL = AppConfig.pushAPIBaseURL,
        appKey: String? = nil
    ) -> URLRequest {
        var request = URLRequest(url: baseURL.appendingPathComponent("device/register"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let key = nonEmpty(appKey) {
            request.setValue(key, forHTTPHeaderField: "X-App-Key")
        }
        request.httpBody = try? JSONEncoder().encode(payload)
        return request
    }

    nonisolated static func makePushClickedRequest(
        pid: String,
        baseURL: URL = AppConfig.pushAPIBaseURL
    ) -> URLRequest? {
        guard let trimmed = nonEmpty(pid),
              trimmed != ".", trimmed != "..", !trimmed.contains("/") else { return nil }
        let url = baseURL.appendingPathComponent("push")
            .appendingPathComponent(trimmed)
            .appendingPathComponent("clicked")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        return request
    }

    static func registerDevice(token: Data? = nil) {
        if let token {
            currentToken = token.map { String(format: "%02x", $0) }.joined()
        }
        let request = makeRegisterRequest(payload: currentPayload(apnsToken: currentToken))
        // Preserve ordering when APNs responds during the first registration.
        let previous = registration
        registration = Task {
            await previous?.value
            await send(request)
        }
    }

    static func reportPushClicked(pid: String) {
        guard let request = makePushClickedRequest(pid: pid) else { return }
        Task { await send(request) }
    }

    private static func send(_ request: URLRequest) async {
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode)
            else { throw URLError(.badServerResponse) }
        } catch {
            #if DEBUG
            print("Push API request failed", (error as NSError).code)
            #endif
        }
    }

    nonisolated static func parsePushRoute(from userInfo: [AnyHashable: Any]) -> PushNotificationRoute? {
        let nested = (userInfo["data"] as? [AnyHashable: Any])
            ?? (userInfo["notification"] as? [AnyHashable: Any])
            ?? (userInfo["payload"] as? [AnyHashable: Any])

        let rawURL = (userInfo["url"] as? String) ?? (nested?["url"] as? String)
        let parsedURL: URL? = nonEmpty(rawURL)
            .flatMap { URL(string: $0) }
            .flatMap { url in
                guard url.host()?.isEmpty == false, let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return nil }
                return url
            }

        let rawPID = nonEmpty((userInfo["pid"] as? String) ?? (nested?["pid"] as? String))
        let queryPID = parsedURL.flatMap { url in
            URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first(where: { $0.name == "pid" })?
                .value
                .flatMap { nonEmpty($0) }
        }
        let pid = rawPID ?? queryPID

        guard parsedURL != nil || pid != nil else { return nil }
        return PushNotificationRoute(url: parsedURL, pid: pid)
    }

    nonisolated private static func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }
}
