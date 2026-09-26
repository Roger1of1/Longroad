import Foundation
import VitalsCore

/// 一个慢变化注入在一种取档规则下的坡度痕迹（阶段 7 Task 16 的 Z 表，裁定 R-P7-H3）：爬坡 8 周（开始后第 0–55 夜）里 SWC 激活日中
/// 目标档（下降与 RHR 上升 → Care，回升 → Go）的占比，成对空跑同窗同规则的占比，以及爬坡期首次出现目标档的延迟。
///
/// - 占比只数 SWC 带层激活的天（与第 16 节 Q 表同一口径）；
/// - 延迟 = 爬坡窗里第一个档位为目标档的夜 − 开始夜（夜，0 = 开始那一夜就是）；窗内一次都没有为 nil（右删失，取中位时按 +∞ 排在最后）。
public struct TierRampOutcome: Sendable, Equatable {

    /// 一段窗口里 SWC 激活的天数与其中目标档的天数。
    public struct Share: Sendable, Equatable {
        public var swcDays = 0
        public var targetDays = 0

        public init(swcDays: Int = 0, targetDays: Int = 0) {
            self.swcDays = swcDays
            self.targetDays = targetDays
        }

        public static func + (lhs: Share, rhs: Share) -> Share {
            Share(swcDays: lhs.swcDays + rhs.swcDays, targetDays: lhs.targetDays + rhs.targetDays)
        }

        public var fraction: Double? { swcDays > 0 ? Double(targetDays) / Double(swcDays) : nil }
    }

    public let kind: EffectOutcome.Kind
    public let ramp: Share
    public let nullRamp: Share
    public let entryDelay: Int?

    public init(kind: EffectOutcome.Kind, ramp: Share, nullRamp: Share, entryDelay: Int?) {
        self.kind = kind
        self.ramp = ramp
        self.nullRamp = nullRamp
        self.entryDelay = entryDelay
    }

    /// Z 表看的四种注入，按这个顺序。
    public static let kinds: [EffectOutcome.Kind] = [.hrvDecline, .hrvFastDecline, .hrvRise, .restingHeartRateRise]

    /// 注入的目标档：HRV 回升 → Go，其余（HRV 下降、睡眠 RHR 上升）→ Care。
    public static func target(of kind: EffectOutcome.Kind) -> StatusTier {
        kind == .hrvRise ? .go : .care
    }

    /// 注入跑里每个这四种慢变化一份（`tiers` / `nullTiers` 与两条轨迹的 `days` 一一对应）。
    public static func outcomes(
        trace: UserRunTrace, tiers: [StatusTier?], nullTrace: UserRunTrace, nullTiers: [StatusTier?]
    ) -> [TierRampOutcome] {
        trace.effects.compactMap { effect in
            guard case .slow(let change) = effect, let kind = EffectEvaluator.kind(of: effect), kinds.contains(kind) else { return nil }
            let window = change.startNight..<(change.startNight + change.rampDays)
            let target = target(of: kind)
            var delay: Int?
            for (index, day) in trace.days.enumerated() where day.layers.swcBand && window.contains(day.night) {
                if tiers[index] == target {
                    delay = day.night - change.startNight
                    break
                }
            }
            return TierRampOutcome(
                kind: kind,
                ramp: share(trace.days, tiers: tiers, nights: window, target: target),
                nullRamp: share(nullTrace.days, tiers: nullTiers, nights: window, target: target),
                entryDelay: delay
            )
        }
    }

    static func share(_ days: [DayTrace], tiers: [StatusTier?], nights: Range<Int>, target: StatusTier) -> Share {
        var share = Share()
        for (index, day) in days.enumerated() where day.layers.swcBand && nights.contains(day.night) {
            share.swcDays += 1
            if tiers[index] == target { share.targetDays += 1 }
        }
        return share
    }
}
