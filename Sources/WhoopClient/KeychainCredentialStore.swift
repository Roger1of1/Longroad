import Foundation
import Security
import os

/// Keychain 实现。可访问性为 `AfterFirstUnlockThisDeviceOnly`：
/// 后台唤醒时（首次解锁之后）可读，但不随备份或 iCloud 钥匙串离开这台设备。
public struct KeychainCredentialStore: WhoopCredentialStore {
    private let service: String
    private let accessGroup: String?
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "keychain")

    private enum Account: String {
        case clientID = "client_id"
        case clientSecret = "client_secret"
        case tokens = "tokens"
    }

    public init(
        service: String = "com.thinkspace.dualvitals.whoop",
        accessGroup: String? = nil
    ) {
        self.service = service
        self.accessGroup = accessGroup
    }

    public func clientID() throws -> String {
        guard let data = read(.clientID), let value = String(data: data, encoding: .utf8) else {
            throw WhoopError.missingCredentials
        }
        return value
    }

    public func clientSecret() throws -> String? {
        read(.clientSecret).flatMap { String(data: $0, encoding: .utf8) }
    }

    public func tokens() throws -> WhoopTokens? {
        guard let data = read(.tokens) else { return nil }
        return try JSONDecoder().decode(WhoopTokens.self, from: data)
    }

    public func save(_ tokens: WhoopTokens) throws {
        try write(.tokens, data: JSONEncoder().encode(tokens))
    }

    public func clearTokens() throws {
        delete(.tokens)
    }

    /// 设置页调用，用户粘贴一次。
    public func storeClientCredentials(id: String, secret: String?) throws {
        try write(.clientID, data: Data(id.utf8))
        if let secret, !secret.isEmpty {
            try write(.clientSecret, data: Data(secret.utf8))
        } else {
            delete(.clientSecret)
        }
    }

    // MARK: - Keychain 原语

    private func baseQuery(_ account: Account) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account.rawValue,
        ]
        if let accessGroup {
            query[kSecAttrAccessGroup as String] = accessGroup
        }
        return query
    }

    private func read(_ account: Account) -> Data? {
        var query = baseQuery(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess else {
            if status != errSecItemNotFound {
                logger.error("Keychain 读取失败 account=\(account.rawValue, privacy: .public) status=\(status)")
            }
            return nil
        }
        return item as? Data
    }

    private func write(_ account: Account, data: Data) throws {
        let query = baseQuery(account)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else {
            throw WhoopError.http(status: Int(updateStatus))
        }

        var insert = query
        insert.merge(attributes) { current, _ in current }
        let addStatus = SecItemAdd(insert as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw WhoopError.http(status: Int(addStatus))
        }
    }

    private func delete(_ account: Account) {
        SecItemDelete(baseQuery(account) as CFDictionary)
    }
}
