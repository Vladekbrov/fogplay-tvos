import Foundation
import FogPlayCore

#if canImport(Darwin)
import Security

/// Хранилище токена авторизации в Keychain (tvOS/iOS/macOS).
///
/// Android-клиент хранит токен в SharedPreferences; на tvOS безопасное место —
/// Keychain. Серверный контракт не меняется: токен уходит в заголовок
/// `Authorization: Basic base64(token)` (`ru/mts/remoteplay/authentification/api/Request_extKt`).
public final class AuthStore {

    // MARK: - Keys

    private enum Key {
        static let token = "ru.mts.fogplay.token"
        static let deviceId = "ru.mts.fogplay.deviceId"
    }

    // MARK: - Identity

    /// `appId` для API: `"android:ru.mts.fogplay"` — единственное значение,
    /// которое принимает сервер (`APIClientIdentity.serverAcceptedApp`:
    /// `tvos:` и пакет без префикса отвечают 403 Forbidden).
    public let appId: String

    /// `deviceName`: у Android `Build.MANUFACTURER + "-" + Build.DEVICE`,
    /// здесь — `"Apple-<hw.machine>"` (например `Apple-AppleTV14,1`).
    public let deviceName: String

    /// `deviceId` — UUID без дефисов в нижнем регистре (как в Android:
    /// SharedPreferences, генерируется один раз на устройство).
    public private(set) var deviceId: String

    // MARK: - Token

    /// Текущий токен; `nil` — пользователь не авторизован.
    public var token: String? {
        get { read(Key.token) }
        set { write(Key.token, value: newValue) }
    }

    public var isAuthorized: Bool {
        guard let token = token, !token.isEmpty else { return false }
        return true
    }

    // MARK: - Init

    public init(
        deviceName: String = AuthStore.systemDeviceName()
    ) {
        //Android шлёт `"android:" + packageName`, и сервер пускает только
        //это значение — см. APIClientIdentity.serverAcceptedApp.
        self.appId = APIClientIdentity.serverAcceptedApp
        self.deviceName = deviceName
        // Swift не разрешает вызывать методы экземпляра до инициализации всех
        // stored-свойств: задаём deviceId заранее, затем читаем/пишем Keychain.
        self.deviceId = ""

        if let stored = read(Key.deviceId), !stored.isEmpty {
            self.deviceId = stored
        } else {
            let generated = UUID().uuidString
                .replacingOccurrences(of: "-", with: "")
                .lowercased()
            self.deviceId = generated
            write(Key.deviceId, value: generated)
        }
    }

    /// Полный сброс: выход из аккаунта на этом устройстве.
    public func clear() {
        delete(Key.token)
    }

    /// `Authorization` для REST-запросов (делегирует в ядро).
    public var authorizationHeader: String? {
        guard let token = token, !token.isEmpty else { return nil }
        return APIClient.authorizationHeader(token: token)
    }

    // MARK: - Device identity

    /// `hw.machine` (AppleTV14,1 / AppleTV11,1 ...) — аналог `Build.DEVICE`.
    public static func systemDeviceName() -> String {
        var size = 0
        sysctlbyname("hw.machine", nil, &size, nil, 0)
        var machine = [CChar](repeating: 0, count: max(size, 1))
        sysctlbyname("hw.machine", &machine, &size, nil, 0)
        let device = String(cString: machine)
        return "Apple-\(device.isEmpty ? "AppleTV" : device)"
    }

    // MARK: - Keychain primitives

    private func baseQuery(_ key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "ru.mts.fogplay",
            kSecAttrAccount as String: key
        ]
    }

    private func read(_ key: String) -> String? {
        var query = baseQuery(key)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8) else {
            return nil
        }
        return value
    }

    @discardableResult
    private func write(_ key: String, value: String?) -> Bool {
        if let value = value, !value.isEmpty {
            let attributes: [String: Any] = [
                kSecValueData as String: Data(value.utf8),
                kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
            ]
            let status = SecItemUpdate(baseQuery(key) as CFDictionary, attributes as CFDictionary)
            if status == errSecSuccess { return true }
            if status == errSecItemNotFound {
                var query = baseQuery(key)
                for (name, attribute) in attributes { query[name] = attribute }
                return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
            }
            return false
        }
        return delete(key)
    }

    @discardableResult
    private func delete(_ key: String) -> Bool {
        SecItemDelete(baseQuery(key) as CFDictionary) == errSecSuccess
    }
}

#endif