import Foundation
import WhoopClient

/// WHOOP 的 OAuth 授权一步（规格 11.3）：生产走系统浏览器（`WebWhoopAuthorizer`），DEBUG 的 UI 测试组合注入桩（授权即存假令牌，
/// 不弹授权页、不发网络；阶段 6 Task 3，裁定 R-P6-17）。换到的令牌经 `session` / `credentials` 落进凭据存储。
protocol WhoopAuthorizing: Sendable {
    @MainActor func authorize(credentials: any WhoopCredentialStore, session: WhoopSession) async throws
}
