import ActionEngine
import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// 一眼坡度的档位分布与动作 D 的两个 HRV 来源（实地核对 1，裁定 R-F1 的回放对照），加上档位稳定性（阶段 7 Task 16 的 Z 表）。
/// 只数 SWC 带层激活的天（`layers.swcBand`）。
///
/// - 档位与结算同一条链：`StatusItem.tier`（带位置 + 急性黄 / 确认红 + TRAVEL / 未打分 → 缺档）；缺档在画面上取缓坡（Steady）并置虚线，
///   这里单列。坡度：Go 平地、Steady 缓坡、Care 上坡、Recover 陡坡。生产档位的带位置是引擎的持续带（AgeEngine 3.6.0，
///  `DayTrace.productionTier`）；Z 表的变体传自己的档位（`init(days:tiers:)`）。
/// - 动作 D 的来源与 `ActionEngine.TriggerEvaluator` 同一判据：「带下」= **逐日**带位置 `.below`（不经滞回，R-A5）；「单夜骤降」= Kiviniemi
///   日级触发且当夜 d_t(ln rMSSD) ≤ `ActionConstants.Triggers.hrvDailyDropMaximumDeviation`（R-A5）。第三个来源（前两天 strain ≥ 个人 P90）
///   与带无关，不在这里数。
/// - 连续 Care 段：相邻两个 SWC 激活日都是 Care 才续；每个用户记最长的一段（`longestCareRuns`，合并时按用户拼接）。
/// - Care → Go（P 表口径）：前一个 SWC 激活日是 Care、当天直接是 Go（中间没经过 Steady）——带中心跳变留下的台阶。
/// - 稳定性（Z 表，`StatusTierStability`，裁定 R-P7-H3）：跳过缺档日、与上一个有档日比——翻档次数、段长（全部档位与 Care 段）、
///   「看到的」Care → Go（隔着缺档日也算）。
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
    /// Z 表：翻档次数（跳过缺档日，与上一个有档日不同；四档都算）。
    public var flips = 0
    /// Z 表：全部段的长度（有档日数），按用户拼接。
    public var segmentLengths: [Int] = []
    /// Z 表：Care 段的长度。
    public var careSegmentLengths: [Int] = []
    /// Z 表：看到的 Care → Go（上一个有档日是 Care、当天是 Go）。
    public var careToGoSeen = 0

    public init() {}

    /// 生产档位（引擎的持续带）。
    public init(trace: UserRunTrace) {
        self.init(days: trace.days, tiers: trace.days.map(\.productionTier))
    }

    /// 给定逐日档位（与 `days` 一一对应；Z 表的变体用）。
    public init(days: [DayTrace], tiers: [StatusTier?]) {
        precondition(days.count == tiers.count, "档位与天数一一对应")
        var previous: StatusTier?
        var run = 0
        var longest = 0
        func closeRun() {
            if run >= 7 { careRunsAtLeastWeek += 1 }
            longest = max(longest, run)
            run = 0
        }
        var activeTiers: [StatusTier?] = []
        for (index, day) in days.enumerated() where day.layers.swcBand {
            swcDays += 1
            let tier = tiers[index]
            activeTiers.append(tier)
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
        let stability = StatusTierStability(tiers: activeTiers)
        flips = stability.flips
        segmentLengths = stability.segmentLengths()
        careSegmentLengths = stability.segmentLengths(of: .care)
        careToGoSeen = stability.careToGo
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
        sum.flips += rhs.flips
        sum.segmentLengths += rhs.segmentLengths
        sum.careSegmentLengths += rhs.careSegmentLengths
        sum.careToGoSeen += rhs.careToGoSeen
        return sum
    }
}
