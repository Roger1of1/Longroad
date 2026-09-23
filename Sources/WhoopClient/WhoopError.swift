import Foundation

public enum WhoopError: Error, Sendable, Equatable {
    /// 需要用户重新走授权流程。刷新失败后立即进入此状态，不重试。
    case needsReauthorization
    /// 429。`resetAfter` 来自 `X-RateLimit-Reset` 响应头。
    case rateLimited(resetAfter: TimeInterval)
    /// 404。对 `/v2/cycle/{id}/recovery` 意味着该周期尚无 recovery。
    case notFound
    case http(status: Int)
    case decoding(String)
    /// 用户尚未在设置页填入 Client ID，或已在设置页断开 WHOOP：是「未连接」，不是「需要重新授权」。
    case missingCredentials
    /// Keychain 操作失败。承载 OSStatus，与 HTTP 状态码区分开。
    case keychain(status: Int32)
}
