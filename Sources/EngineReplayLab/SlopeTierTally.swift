import ActionEngine
import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// 一眼坡度的档位分布与动作 D 的两个 HRV 来源（实地核对 1，裁定 R-F1 的回放对照）。只数 SWC 带层激活的天（`layers.swcBand`）。
///
/// - 档位与结算同一条链：`StatusItem.tier`（带位置 + 急性黄 / 确认红 + TRAVEL / 未打分 → 缺档）；缺档在画面上取缓坡（Steady）并置虚线，
///   这里单列。坡度：Go 平地、Steady 缓坡、Care 上坡、Recover 陡坡。
/// - 动作 D 的来源与 `ActionEngine.TriggerEvaluator` 同一判据：「带下」= 带位置 `.below`；「单夜骤降」= Kiviniemi 日级触发且当夜
///   d_t(ln rMSSD) ≤ `ActionConstants.Triggers.hrvDailyDropMaximumDeviation`（R-A5）。第三个来源（前两天 strain ≥ 个人 P90）与带无关，不在这里数。
/// - 连续 Care 段：相邻两个 SWC 激活日都是 Care 才续；每个用户记最长的一段（`longestCareRuns`，合并时按用户拼接）。
/// - Care → Go：前一个 SWC 激活日是 Care、当天直接是 Go（中间没经过 Steady）——带中心跳变留下的台阶（R-1-4 每 28 天重算一次时的形态）。
public struct SlopeTierTally: Sendable, Equatable {
    public var swcDays = 0
    public var tierDays: [StatusTier: Int] = [:]
    /// SWC 激活但没有档位（TRAVEL、未打分、7 日均值不可评估或带未建立）。
    public var missingTierDays = 0
    public var careToGo = 0
    /// 长于等于 7 天的 Care 段数。
    public var careRunsAtLeastWeek = 0
    /// 每个用户最长的 Care 段（天）。
    public var longestCareRuns: [Int] = []
    public var hrvBelowBandDays = 0
    public var hrvDailyDropDays = 0
    /// 两个 HRV 来源任一成立的天。
    public var hrvEitherDays = 0

    public init() {}

    public init(trace: UserRunTrace) {
        var previous: StatusTier?
        var run = 0
        var longest = 0
        func closeRun() {
            if run >= 7 { careRunsAtLeastWeek += 1 }
            longest = max(longest, run)
            run = 0
        }
        for day in trace.days where day.layers.swcBand {
            swcDays += 1
            let tier = StatusItem.tier(
                band: day.band, acuteIsYellow: day.isYellow, cusumIsRed: day.cusumIsRed, labels: day.labels, isScored: day.isScored
            )
            if let tier {
                tierDays[tier, default: 0] += 1
            } else {
                missingTierDays += 1
            }
            if tier == .go, previous == .care { careToGo += 1 }
            if tier == .care {
                run += 1
            } else {
                closeRun()
            }
            previous = tier
            let below = day.band == .below
            let drop = day.kiviniemiTrigger
                && (day.lnRMSSDDeviation.map { $0 <= ActionConstants.Triggers.hrvDailyDropMaximumDeviation } ?? false)
            if below { hrvBelowBandDays += 1 }
            if drop { hrvDailyDropDays += 1 }
            if below || drop { hrvEitherDays += 1 }
        }
        closeRun()
        longestCareRuns = [longest]
    }

    /// 某档占 SWC 激活日的比例；没有激活日为 nil。
    public func share(_ tier: StatusTier) -> Double? {
        swcDays > 0 ? Double(tierDays[tier] ?? 0) / Double(swcDays) : nil
    }

    public static func + (lhs: SlopeTierTally, rhs: SlopeTierTally) -> SlopeTierTally {
        var sum = lhs
        sum.swcDays += rhs.swcDays
        sum.tierDays.merge(rhs.tierDays, uniquingKeysWith: +)
        sum.missingTierDays += rhs.missingTierDays
        sum.careToGo += rhs.careToGo
        sum.careRunsAtLeastWeek += rhs.careRunsAtLeastWeek
        sum.longestCareRuns += rhs.longestCareRuns
        sum.hrvBelowBandDays += rhs.hrvBelowBandDays
        sum.hrvDailyDropDays += rhs.hrvDailyDropDays
        sum.hrvEitherDays += rhs.hrvEitherDays
        return sum
    }
}
