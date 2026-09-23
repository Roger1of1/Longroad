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
    /// 断开 WHOOP（设置页「断开 WHOOP」）：删掉令牌与 client ID / secret——隐私政策承诺「在设置里断开 WHOOP 会删除手机上的
    /// WHOOP 凭据」。本来就没有的项不算失败；某项删不掉时其余照删，最后抛出第一个错误。
    func removeAll() throws
}
