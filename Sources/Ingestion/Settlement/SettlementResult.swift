import Foundation
import VitalsCore

public enum SettlementResult: Sendable, Equatable {
    /// 本次完成了结算。
    case settled(CycleID)
    /// 该周期已结算且来源未更新。
    case alreadySettled(CycleID)
    /// WHOOP 尚未打分。
    ///
    /// 注意 `nextAttempt` 为 nil **不**等于「已过截止」—— 按本编排器的调用顺序，
    /// 已过截止会先走 `.provisional` 分支，所以这里的 nil 只会是
    /// 「尚未过截止但下一次排程会越过截止线」那种情形。见 `RetrySchedule.nextAttempt`
    /// 的注释。这段窗口内不主动安排重试，等下一次触发自然重新进入结算即可。
    case pending(nextAttempt: Date?)
    /// 过了当地 14:00 仍未打分，用昨日行为项做了临时结算。
    case provisional(CycleID)
    /// 来源事后重算（用户编辑了睡眠），已覆盖。
    case corrected(CycleID)
    /// 还没有可结算的周期。
    case noData
    case needsReauthorization
    case rateLimited(retryAfter: TimeInterval)
}
