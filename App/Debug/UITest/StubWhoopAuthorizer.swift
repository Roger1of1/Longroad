#if DEBUG
import Foundation
import WhoopClient

/// UI 测试的 WHOOP 授权（裁定 R-P6-17）：不弹授权页、不发网络，授权即往凭据里存一对假令牌（30 天后才过期，期间不会触发刷新）。
/// 与生产同一约定：没有 client ID 时抛 `missingCredentials`（先存凭据才能连）。
struct StubWhoopAuthorizer: WhoopAuthorizing {
    let now: @Sendable () -> Date

    @MainActor
    func authorize(credentials: any WhoopCredentialStore, session: WhoopSession) async throws {
        _ = try credentials.clientID()
        try credentials.save(Self.tokens(at: now()))
    }

    /// 假令牌（夹具与桩授权共用）。
    static func tokens(at now: Date) -> WhoopTokens {
        WhoopTokens(accessToken: "uitest-access", refreshToken: "uitest-refresh", expiresAt: now.addingTimeInterval(30 * 86_400))
    }
}
#endif
