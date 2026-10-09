import Foundation

/// 回填停下来的原因（`BackfillProgress.issue`，调试页的「失败原因」）。都是「下次触发接着做」，没有终态失败。
public enum BackfillIssue: String, Sendable, Codable {
    /// 没有 WHOOP 凭据（还没连、或在设置里断开了）：连上之后接着拉。
    case whoopNotConnected
    /// WHOOP 令牌被拒：结算路径落「需要重新授权」标志，重新授权后接着拉。
    case whoopNeedsReauthorization
    /// WHOOP 429：暂停到 `pausedUntil`（`X-RateLimit-Reset`）之后。
    case whoopRateLimited
    /// 离线、超时、WHOOP 5xx 等没得到答复的失败：下次触发从同一游标重试，不计入连续失败。
    case whoopTransient
    /// WHOOP 答复了却拒绝（4xx、回包解不开）：下次触发重试；连续 3 次丢掉游标、6 次放弃这一类（`BackfillPlanner`）。
    case whoopRejected
    /// 设备锁定，HealthKit 读不到（规格 11.5「锁屏读不到就留到下次」）。
    case healthLocked
    /// HealthKit 来源缓存还没刷上（依赖 HealthKit 的一半没补齐，首启引导中常见）。
    case healthNotReady
    /// 还没有引擎（档案缺性别或生日）：全量重放等档案齐了再做。
    case engineUnavailable
    /// 全量重放抛错：下次触发只重试重放。
    case replayFailed
    /// 读写库失败。
    case storeFailed
}
