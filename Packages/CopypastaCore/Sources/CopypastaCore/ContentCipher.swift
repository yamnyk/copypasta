import CryptoKit
import Foundation

/// AES-GCM encryption for every stored content column, plus a keyed hash for de-duplication
/// (a plain hash of short secrets could be brute-forced from the database file).
public struct ContentCipher: Sendable {
    private let key: SymmetricKey

    public init(key: SymmetricKey) {
        self.key = key
    }

    public func seal(_ data: Data) throws -> Data {
        guard let combined = try AES.GCM.seal(data, using: key).combined else {
            throw CipherError.sealFailed
        }
        return combined
    }

    public func open(_ data: Data) throws -> Data {
        try AES.GCM.open(AES.GCM.SealedBox(combined: data), using: key)
    }

    public func sealString(_ string: String) throws -> Data {
        try seal(Data(string.utf8))
    }

    public func openString(_ data: Data) throws -> String {
        String(bytes: try open(data), encoding: .utf8) ?? ""
    }

    /// HMAC-SHA256 of the content, hex encoded.
    public func fingerprint(_ data: Data) -> String {
        HMAC<SHA256>.authenticationCode(for: data, using: key)
            .map { String(format: "%02x", $0) }
            .joined()
    }
}

public enum CipherError: Error {
    case sealFailed
}
