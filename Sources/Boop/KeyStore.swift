import Foundation
import Security

/// The Claude API key, in the Mac's Keychain and nowhere else.
enum KeyStore {
    private static let item: [CFString: Any] = [
        kSecClass: kSecClassGenericPassword, kSecAttrService: "app.boop.Boop", kSecAttrAccount: "Claude API key",
    ]

    /// Looks without reading the key, so macOS has no reason to ask for permission.
    static var hasKey: Bool {
        SecItemCopyMatching(item.merging([kSecReturnAttributes: true]) { $1 } as CFDictionary, nil) == errSecSuccess
    }

    /// May wait for the person to allow it, so not for the main thread.
    static func read() -> String? {
        var result: CFTypeRef?
        guard SecItemCopyMatching(item.merging([kSecReturnData: true]) { $1 } as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ key: String) -> Bool {
        // Replaced rather than updated: an update keeps the access list of the build that made the item.
        SecItemDelete(item as CFDictionary)
        let new: [CFString: Any] = [kSecValueData: Data(key.utf8), kSecAttrLabel: "Boop: Claude API key"]
        return SecItemAdd(item.merging(new) { $1 } as CFDictionary, nil) == errSecSuccess
    }

    static func remove() {
        SecItemDelete(item as CFDictionary)
    }
}
