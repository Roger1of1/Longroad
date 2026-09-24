import ActionEngine
import Foundation

/// 一次采纳判定的尝试（`ActionService+Adoption`；阶段 4b Task 16 规则 A 与裁定 R-A19）。
enum ActionAdoptionAttempt: Sendable, Equatable {
    /// 窗口还没关（A / D / W 的时刻未到；B / C 的下一夜还没结算）：什么也不落。
    case notDue
    /// 窗口已关、判据的输入这次取不到（`reason` 是证据里的原因码）：不落，下一次结算再判；到顺延上限落 `unassessable`。
    /// `evidence` 是这次已经取到的那部分量（落 `unassessable` 时一并记下）。
    case deferred(reason: String, evidence: [String: Double])
    /// 判定完成：落一条。
    case judged(AdoptionOutcome, evidence: [String: Double])

    /// 证据里的原因码（值恒为 1）：HealthKit 读不到（锁屏、来源缓存未就绪）或读库失败。
    static let readFailedKey = "readFailed"
    /// 证据里的原因码：次夜已结算但仍是临时结算，要的量还没打分。
    static let inputPendingKey = "inputPending"
    /// 证据里的标记：顺延到上限仍取不到，按不可判落下（裁定 R-A19）。
    static let deferralExpiredKey = "deferralExpired"
}
