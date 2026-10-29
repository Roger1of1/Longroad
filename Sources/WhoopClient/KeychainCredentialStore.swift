import Foundation
import Security
import os

/// Keychain 实现。可访问性为 `AfterFirstUnlockThisDeviceOnly`：
/// 后台唤醒时（首次解锁之后）可读，但不随备份或 iCloud 钥匙串离开这台设备。
public struct KeychainCredentialStore: WhoopCredentialStore, WhoopClientCredentialWriting {
    private let service: String
    private let accessGroup: String?
    private let logger = Logger(subsystem: "com.longroad.app", category: "keychain")

    /// Keychain 里的三项。`internal`：测试核对「断开」逐项删到了每一项。
    enum Account: String, CaseIterable {
        case clientID = "client_id"
        case clientSecret = "client_secret"
        case tokens = "tokens"
    }

    public init(
        service: String = "com.longroad.app.whoop",
        accessGroup: String? = nil
    ) {
        self.service = service
        self.accessGroup = accessGroup
    }

    public func clientID() throws -> String {
        guard let data = try read(.clientID), let value = String(data: data, encoding: .utf8) else {
            throw WhoopError.missingCredentials
        }
        return value
    }

    public func clientSecret() throws -> String? {
        try read(.clientSecret).flatMap { String(data: $0, encoding: .utf8) }
    }

    public func tokens() throws -> WhoopTokens? {
        guard let data = try read(.tokens) else { return nil }
        return try JSONDecoder().decode(WhoopTokens.self, from: data)
    }

    public func save(_ tokens: WhoopTokens) throws {
        try write(.tokens, data: JSONEncoder().encode(tokens))
    }

    /// Throws when the tokens are still there afterwards (`delete(_:)`); "there were none" is success.
    public func clearTokens() throws {
        try delete(.tokens)
    }

    /// 设置页调用，用户粘贴一次。
    public func storeClientCredentials(id: String, secret: String?) throws {
        try write(.clientID, data: Data(id.utf8))
        if let secret, !secret.isEmpty {
            try write(.clientSecret, data: Data(secret.utf8))
        } else {
            try delete(.clientSecret)
        }
    }

    /// 断开 WHOOP：三项全删（令牌、client ID、client secret）。之后 `clientID()` 抛 `missingCredentials`，连接状态回到「未连接」。
    public func removeAll() throws {
        try Self.removeEach(Account.allCases) { account in deleteStatus(account) }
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

    /// 把 `SecItemCopyMatching` 的返回状态映射为结果：区分「没有这一项」与「读取真的失败」。
    ///
    /// 抽成纯函数是为了能在不碰真实 Keychain 的前提下用单测锁住这个区分——
    /// 只有 `errSecItemNotFound` 才是「不存在」，其余非成功状态一律当真失败向上抛，
    /// 不能让一次瞬时的 `errSecInteractionNotAllowed` 之类被误读成「从未登录」。
    static func decodeReadStatus(_ status: OSStatus, data: Data?) throws -> Data? {
        switch status {
        case errSecSuccess:
            return data
        case errSecItemNotFound:
            return nil
        default:
            throw WhoopError.keychain(status: status)
        }
    }

    /// 把 `SecItemDelete` 的返回状态映射为结果：删掉了与「本来就没有」都算成功；其余（锁屏时的 `errSecInteractionNotAllowed`
    /// 之类）是真失败，向上抛——断开时不能把一次没删成的凭据当成已删。
    static func decodeDeleteStatus(_ status: OSStatus) throws {
        switch status {
        case errSecSuccess, errSecItemNotFound:
            return
        default:
            throw WhoopError.keychain(status: status)
        }
    }

    /// 逐项删：某项失败其余照删（不因第一项失败就留下后两项），最后抛第一个错误。删除原语注入，测试不碰真实 Keychain。
    static func removeEach(_ accounts: [Account], delete: (Account) -> OSStatus) throws {
        var firstFailure: (any Error)?
        for account in accounts {
            do {
                try decodeDeleteStatus(delete(account))
            } catch {
                firstFailure = firstFailure ?? error
            }
        }
        if let firstFailure { throw firstFailure }
    }

    private func read(_ account: Account) throws -> Data? {
        var query = baseQuery(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        do {
            return try Self.decodeReadStatus(status, data: item as? Data)
        } catch {
            logger.error("Keychain 读取失败 account=\(account.rawValue, privacy: .public) status=\(status)")
            throw error
        }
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
            throw WhoopError.keychain(status: updateStatus)
        }

        var insert = query
        insert.merge(attributes) { current, _ in current }
        let addStatus = SecItemAdd(insert as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw WhoopError.keychain(status: addStatus)
        }
    }

    /// Deletes one item. Deleted and "there was none" both succeed (`decodeDeleteStatus`); any other status (a locked
    /// keychain's `errSecInteractionNotAllowed`) is thrown, so no caller takes an item that is still there for deleted.
    private func delete(_ account: Account) throws {
        try Self.decodeDeleteStatus(deleteStatus(account))
    }

    /// `SecItemDelete` for one item; a status other than success or not-found is logged.
    private func deleteStatus(_ account: Account) -> OSStatus {
        let status = SecItemDelete(baseQuery(account) as CFDictionary)
        if status != errSecSuccess, status != errSecItemNotFound {
            logger.error("Keychain 删除失败 account=\(account.rawValue, privacy: .public) status=\(status)")
        }
        return status
    }
}
