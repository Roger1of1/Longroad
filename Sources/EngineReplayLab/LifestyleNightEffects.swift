import Foundation

/// 阶段 7 人群在空跑里多出来的逐夜生活成分（阶段 7 Task 2）：夏令时切换（`ClockShift`）、晚间咖啡因与晚锻炼（`BehaviorTruth`）。
/// `PhysiologyModel` 把它们加到睡眠时长、ln rMSSD 与睡眠 RHR 上（`noiseOnly` 口径乘 0，与其余生理扰动一样）。阶段 6 人群没有它。
public struct LifestyleNightEffects: Sendable, Equatable {
    /// 逐夜（与 `SyntheticUser.nights` 对齐）的附加量：睡眠时长（分钟）、ln rMSSD、睡眠 RHR（bpm）。
    public let totalSleepMinutes: [Double]
    public let lnRMSSD: [Double]
    public let restingHeartRate: [Double]

    public init(totalSleepMinutes: [Double], lnRMSSD: [Double], restingHeartRate: [Double]) {
        self.totalSleepMinutes = totalSleepMinutes
        self.lnRMSSD = lnRMSSD
        self.restingHeartRate = restingHeartRate
    }

    /// 用户自己的成分；阶段 6 人群为 nil。
    public static func of(user: SyntheticUser) -> LifestyleNightEffects? {
        guard user.traits.population == .phase7 else { return nil }
        return combine(clockShift: ClockShift.generate(user: user), behavior: BehaviorTruth.nights(user: user))
    }

    /// 夏令时 + 行为（掷币不进来：它没有效应）。
    public static func combine(clockShift: ClockShift, behavior: [BehaviorTruth]) -> LifestyleNightEffects {
        var tst = clockShift.totalSleepMinutes
        var ln = clockShift.lnRMSSD
        var rhr = clockShift.restingHeartRate
        for truth in behavior where tst.indices.contains(truth.night) {
            if truth.lateCaffeine {
                tst[truth.night] -= truth.caffeineSleepLossMinutes
                ln[truth.night] -= BehaviorTruth.caffeineLnRMSSDDrop
            }
            if truth.lateWorkout {
                rhr[truth.night] += BehaviorTruth.lateWorkoutRHR
                ln[truth.night] -= BehaviorTruth.lateWorkoutLnRMSSDDrop
            }
        }
        return LifestyleNightEffects(totalSleepMinutes: tst, lnRMSSD: ln, restingHeartRate: rhr)
    }
}
