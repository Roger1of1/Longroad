#if DEBUG
import Foundation
import os
import WhoopClient

/// UI 测试的 WHOOP 凭据：只在内存里（不碰真钥匙串，裁定 R-P6-17）。语义与 `KeychainCredentialStore` 相同：没有 client ID 时
/// `clientID()` 抛 `missingCredentials`，空 secret = 公共客户端，`removeAll()` 三项全删。
final class InMemoryCredentialStore: WhoopCredentialStore, WhoopClientCredentialWriting, Sendable {
    private struct Items {
        var clientID: String?
        var clientSecret: String?
        var tokens: WhoopTokens?
    }

    private let items: OSAllocatedUnfairLock<Items>

    init(clientID: String? = nil, tokens: WhoopTokens? = nil) {
        items = OSAllocatedUnfairLock(initialState: Items(clientID: clientID, clientSecret: nil, tokens: tokens))
    }

    func clientID() throws -> String {
        guard let id = items.withLock({ $0.clientID }) else { throw WhoopError.missingCredentials }
        return id
    }

    func clientSecret() throws -> String? {
        items.withLock { $0.clientSecret }
    }

    func tokens() throws -> WhoopTokens? {
        items.withLock { $0.tokens }
    }

    func save(_ tokens: WhoopTokens) throws {
        items.withLock { $0.tokens = tokens }
    }

    func clearTokens() throws {
        items.withLock { $0.tokens = nil }
    }

    func removeAll() throws {
        items.withLock { $0 = Items() }
    }

    func storeClientCredentials(id: String, secret: String?) throws {
        items.withLock {
            $0.clientID = id
            $0.clientSecret = secret.flatMap { $0.isEmpty ? nil : $0 }
        }
    }
}
#endif
