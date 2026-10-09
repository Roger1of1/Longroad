import Foundation

/// 设置页与首启引导显示的 WHOOP 连接状态（规格 11.3；阶段 3 计划 Task 15 设置页「WHOOP 凭据」）。纯函数合成，不碰 Keychain。
///
/// 输入是四个事实：Keychain 里有没有 client ID、有没有令牌；令牌 actor（`WhoopSession`）此进程里是否已判「需要重新授权」；
/// 库里的「需要重新授权」标志行（`VitalsStore.whoopReauthorizationNeeded()`，上一个进程落的；组件经快照里的字幕间接看到它）。
///
/// 判定次序：
/// 1. 没有 client ID → `.notConfigured`（先粘贴凭据）。
/// 2. 有令牌且令牌 actor 没判失效 → `.connected`。库里的标志可能还是 true：刚重新授权成功、下一次结算才把它写回 false
///    （`SettlementCoordinator.resolveReauthorizationIfNeeded`）——此刻令牌确实能用，按已连接显示。
/// 3. 令牌 actor 已判失效，或库里标志为 true → `.needsReauthorization`（刷新被拒后令牌已清，必须重走 OAuth）。
/// 4. 其余（有凭据、从没授权过）→ `.credentialsSaved`。
public enum WhoopConnectionState: String, Sendable, Equatable, CaseIterable {
    case notConfigured
    case credentialsSaved
    case connected
    case needsReauthorization

    public static func resolve(
        hasClientID: Bool, hasTokens: Bool, sessionNeedsReauthorization: Bool, storeFlagNeedsReauthorization: Bool
    ) -> WhoopConnectionState {
        guard hasClientID else { return .notConfigured }
        if hasTokens && !sessionNeedsReauthorization { return .connected }
        if sessionNeedsReauthorization || storeFlagNeedsReauthorization { return .needsReauthorization }
        return .credentialsSaved
    }

    /// 连接按钮该不该出现：没连上、或要重新授权。
    public var offersAuthorization: Bool {
        switch self {
        case .credentialsSaved, .needsReauthorization: true
        case .notConfigured, .connected: false
        }
    }
}
