import CryptoKit
import Foundation
import Security

/// Supplies the history encryption key.
public protocol KeyProvider: Sendable {
    func loadOrCreateKey() throws -> SymmetricKey
    /// Deletes the stored key so the next load creates a new one (history becomes unreadable).
    func resetKey() throws
}

public enum KeyError: Error, Equatable {
    /// The user denied copypasta access to its Keychain item (or cancelled the prompt).
    case accessDenied(OSStatus)
    case keychain(OSStatus)
    case badKeyData
}

/// Stores a 256-bit key as a generic password in the file-based login keychain. Without an Apple
/// team ID, copypasta can't use the data protection keychain (TN3137), so macOS may ask
/// "Always Allow" once after each update.
public struct KeychainKeyProvider: KeyProvider {
    private let service: String
    private let account: String

    public init(service: String = AppIdentity.bundleID, account: String = "history-key") {
        self.service = service
        self.account = account
    }

    public func loadOrCreateKey() throws -> SymmetricKey {
        if let existing = try read() { return existing }
        let key = SymmetricKey(size: .bits256)
        try write(key)
        return key
    }

    public func resetKey() throws {
        let status = SecItemDelete(baseQuery() as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw KeyError.keychain(status) }
    }

    private func baseQuery() -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
    }

    private func read() throws -> SymmetricKey? {
        var query = baseQuery()
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data, data.count == 32 else { throw KeyError.badKeyData }
            return SymmetricKey(data: data)
        case errSecItemNotFound:
            return nil
        case errSecAuthFailed, errSecUserCanceled, errSecInteractionNotAllowed:
            throw KeyError.accessDenied(status)
        default:
            throw KeyError.keychain(status)
        }
    }

    private func write(_ key: SymmetricKey) throws {
        var query = baseQuery()
        query[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
        query[kSecAttrLabel as String] = "copypasta history key"
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else { throw KeyError.keychain(status) }
    }
}

/// In-memory key for tests.
public final class InMemoryKeyProvider: KeyProvider, @unchecked Sendable {
    private let lock = NSLock()
    private var key: SymmetricKey?

    public init() {}

    public func loadOrCreateKey() throws -> SymmetricKey {
        lock.lock()
        defer { lock.unlock() }
        if let key { return key }
        let new = SymmetricKey(size: .bits256)
        key = new
        return new
    }

    public func resetKey() throws {
        lock.lock()
        key = nil
        lock.unlock()
    }
}
