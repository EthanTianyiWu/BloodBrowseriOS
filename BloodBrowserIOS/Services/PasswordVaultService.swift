import Foundation
import Security

struct SavedCredential: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var domain: String
    var username: String
    var updatedAt: Date = Date()
}

/// iOS 系统钥匙串加密密码本：密码以 kSecAttrAccessibleWhenUnlockedThisDeviceOnly 保存，绝不以明文落盘
@MainActor
final class PasswordVaultService: ObservableObject {
    @Published private(set) var credentials: [SavedCredential] = []

    private let service = "com.local.bloodbrowser.ios.vault"
    private let indexURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("BloodBrowserIOS", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        indexURL = base.appendingPathComponent("vault_index.json")
        loadIndex()
    }

    func saveCredential(domain: String, username: String, password: String) throws {
        let cleanDomain = domain.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let cleanUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanDomain.isEmpty, !cleanUser.isEmpty, !password.isEmpty else {
            throw NSError(domain: "HydrogenVault", code: 1, userInfo: [NSLocalizedDescriptionKey: "域名、账号和密码均不能为空"])
        }

        let accountKey = "\(cleanDomain)|\(cleanUser)"
        let passwordData = Data(password.utf8)

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountKey
        ]
        SecItemDelete(query as CFDictionary)

        let addQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountKey,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData as String: passwordData
        ]
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw NSError(domain: "HydrogenVault", code: Int(status), userInfo: [NSLocalizedDescriptionKey: "钥匙串写入失败 (\(status))"])
        }

        if let idx = credentials.firstIndex(where: { $0.domain == cleanDomain && $0.username == cleanUser }) {
            credentials[idx].updatedAt = Date()
        } else {
            credentials.insert(SavedCredential(domain: cleanDomain, username: cleanUser), at: 0)
        }
        saveIndex()
    }

    func readPassword(for item: SavedCredential) -> String? {
        let accountKey = "\(item.domain)|\(item.username)"
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountKey,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    func deleteCredential(_ item: SavedCredential) {
        let accountKey = "\(item.domain)|\(item.username)"
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountKey
        ]
        SecItemDelete(query as CFDictionary)
        credentials.removeAll { $0.id == item.id }
        saveIndex()
    }

    private func loadIndex() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([SavedCredential].self, from: data) else {
            return
        }
        credentials = decoded
    }

    private func saveIndex() {
        guard let data = try? JSONEncoder().encode(credentials) else { return }
        try? data.write(to: indexURL, options: [.atomic, .completeFileProtection])
    }
}
