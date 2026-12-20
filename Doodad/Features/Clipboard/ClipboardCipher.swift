import CryptoKit
import Foundation
import Security

/// Encrypts the history at rest with AES-GCM. The key lives in the user's Keychain.
nonisolated struct ClipboardCipher: Sendable {
    private let key: SymmetricKey

    init(key: SymmetricKey) {
        self.key = key
    }

    func seal(_ data: Data) throws -> Data {
        // `combined` is only nil for nonce sizes other than the default.
        guard let sealed = try AES.GCM.seal(data, using: key).combined else { throw CryptoKitError.incorrectParameterSize }
        return sealed
    }

    func open(_ data: Data) throws -> Data {
        try AES.GCM.open(AES.GCM.SealedBox(combined: data), using: key)
    }

    /// A file name for `data`. Keyed, so names can't be used to check a guess at the contents.
    func name(for data: Data) -> String {
        HMAC<SHA256>.authenticationCode(for: data, using: key).map { String(format: "%02x", $0) }.joined()
    }

    /// The stored key, made on first use. `nil` if the Keychain won't give it out, in which case
    /// nothing may be read or written.
    static func fromKeychain() -> ClipboardCipher? {
        let item: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "dev.zarabi.Doodad",
            kSecAttrAccount: "clipboard-key",
        ]
        var found: CFTypeRef?
        let query = item.merging([kSecReturnData: true]) { $1 }
        let status = SecItemCopyMatching(query as CFDictionary, &found)
        if status == errSecSuccess, let data = found as? Data { return ClipboardCipher(key: SymmetricKey(data: data)) }
        // Only a key that doesn't exist is replaced. Any other failure may be temporary.
        guard status == errSecItemNotFound else { return nil }
        let key = SymmetricKey(size: .bits256)
        let attributes = item.merging([
            kSecAttrLabel: "Doodad clipboard history",
            kSecValueData: key.withUnsafeBytes { Data($0) },
        ]) { $1 }
        return SecItemAdd(attributes as CFDictionary, nil) == errSecSuccess ? ClipboardCipher(key: key) : nil
    }
}
