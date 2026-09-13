import Foundation

/// 凭据存取。实现必须是线程安全的。
///
/// `client_secret` 永远不进二进制：用户在设置页粘贴一次，存进 Keychain。
/// 一旦 WHOOP 把该 client 改为公共客户端（`token_endpoint_auth_method = none`），
/// `clientSecret()` 返回 nil 即可，其余代码不变。
public protocol WhoopCredentialStore: Sendable {
    func clientID() throws -> String
    func clientSecret() throws -> String?
    func tokens() throws -> WhoopTokens?
    func save(_ tokens: WhoopTokens) throws
    func clearTokens() throws
}
