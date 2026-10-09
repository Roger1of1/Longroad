import Foundation

/// WHOOP 连接步骤的画法（阶段 6 裁定 R-P6-7）。WHOOP 回信前不知道正式版是 PKCE 公共客户端还是登录中继，但两者对用户都是
/// 「一个按钮」；现在的开发者凭据（粘贴 Client ID / Secret，规格 11.3）是过渡。引导与设置嵌同一个连接视图，按它分支。
public enum WhoopConnectMethod: String, Sendable, CaseIterable {
    /// 粘贴开发者凭据（Client ID / Secret）再走 OAuth。
    case developerCredentials
    /// 「Sign in with WHOOP」一个按钮（将来）。
    case oneTap
}
