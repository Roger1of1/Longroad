import Foundation

/// WHOOP OAuth 令牌对。
///
/// 刷新是轮换式的：每次刷新都返回新的 refresh_token，旧的立即失效。
/// 因此新值必须原子落盘，且同一时刻只能有一个刷新在飞。
public struct WhoopTokens: Sendable, Codable, Equatable {
    public let accessToken: String
    public let refreshToken: String
    public let expiresAt: Date

    public init(accessToken: String, refreshToken: String, expiresAt: Date) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
    }

    public func isValid(at now: Date, leadTime: TimeInterval) -> Bool {
        expiresAt.timeIntervalSince(now) > leadTime
    }
}

/// 令牌端点的响应体。
struct TokenResponse: Decodable {
    let accessToken: String
    let refreshToken: String
    let expiresIn: Int

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresIn = "expires_in"
    }

    func tokens(issuedAt: Date) -> WhoopTokens {
        WhoopTokens(
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiresAt: issuedAt.addingTimeInterval(TimeInterval(expiresIn))
        )
    }
}
