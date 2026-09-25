import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// ln rMSSD 慢变化（`SlowChange.Kind.hrvDecline` / `.hrvFastDecline` / `.hrvRise`）一次注入的附加痕迹，注入跑与成对空跑各一份：
/// - 坡度：爬坡 8 周与之后保持 8 周里，SWC 激活日中 Care（上坡）的天数（实地核对 1 的追加验证 (b)：28 日滚动带会吸收多慢的下降）；
/// - 周报候选口径（第 13 节 Q 表的判据，`EffectEvaluator.digestCandidateNights`）：窗内有没有一条方向相符的长期层或行为层发现——
///   2.10.0 下长期层没有 ln rMSSD 通道，只能看这个；2.11.0（裁定 R-F2）起与「长期层 ln rMSSD 发现」并列报告，接得住多少一目了然；
/// - 反方向：窗内长期层有没有报 ln rMSSD 的**反方向**发现（下降报好转、回升报恶化）——方向语义错了会在这里出现。
/// 检出（长期层 ln rMSSD 同方向发现）在 `EffectOutcome` 里。
public struct HRVChangeOutcome: Sendable, Equatable {
    /// 一段窗口里 SWC 激活的天数与其中 Care 的天数。
    public struct Share: Sendable, Equatable {
        public var swcDays = 0
        public var careDays = 0

        public init(swcDays: Int = 0, careDays: Int = 0) {
            self.swcDays = swcDays
            self.careDays = careDays
        }

        public static func + (lhs: Share, rhs: Share) -> Share {
            Share(swcDays: lhs.swcDays + rhs.swcDays, careDays: lhs.careDays + rhs.careDays)
        }

        public var fraction: Double? { swcDays > 0 ? Double(careDays) / Double(swcDays) : nil }
    }

    public let kind: EffectOutcome.Kind
    public let ramp: Share
    public let hold: Share
    public let nullRamp: Share
    public let nullHold: Share
    /// 注入跑的检出窗里有周报候选口径的命中。
    public let digestCandidateHit: Bool
    /// 成对空跑同窗同判据命中。
    public let digestCandidateBackground: Bool
    /// 注入跑的检出窗里长期层报了 ln rMSSD 的反方向发现。
    public let oppositeDirectionHit: Bool

    public init(
        kind: EffectOutcome.Kind, ramp: Share, hold: Share, nullRamp: Share, nullHold: Share,
        digestCandidateHit: Bool = false, digestCandidateBackground: Bool = false, oppositeDirectionHit: Bool = false
    ) {
        self.kind = kind
        self.ramp = ramp
        self.hold = hold
        self.nullRamp = nullRamp
        self.nullHold = nullHold
        self.digestCandidateHit = digestCandidateHit
        self.digestCandidateBackground = digestCandidateBackground
        self.oppositeDirectionHit = oppositeDirectionHit
    }

    /// ln rMSSD 慢变化的三种。
    public static let kinds: Set<EffectOutcome.Kind> = [.hrvDecline, .hrvFastDecline, .hrvRise]

    /// 注入跑里每个 ln rMSSD 慢变化一份；没有这类效应为空。
    public static func outcomes(trace: UserRunTrace, nullTrace: UserRunTrace) -> [HRVChangeOutcome] {
        trace.effects.compactMap { effect in
            guard case .slow(let change) = effect else { return nil }
            let kind = EffectEvaluator.kind(of: effect)
            guard kinds.contains(kind) else { return nil }
            let ramp = change.startNight..<(change.startNight + change.rampDays)
            let hold = ramp.upperBound..<(ramp.upperBound + change.rampDays)
            let window = EffectEvaluator.window(of: effect)
            let candidate = EffectEvaluator.digestCandidateNights(for: kind, in: trace.days)
            let background = EffectEvaluator.digestCandidateNights(for: kind, in: nullTrace.days)
            let wantImprovement = kind == .hrvRise
            let opposite = trace.days.contains { day in
                window.contains(day.night)
                    && day.longTermFindings.contains { $0.key == .lnRMSSD && $0.isImprovement != wantImprovement }
            }
            return HRVChangeOutcome(
                kind: kind,
                ramp: share(trace.days, nights: ramp), hold: share(trace.days, nights: hold),
                nullRamp: share(nullTrace.days, nights: ramp), nullHold: share(nullTrace.days, nights: hold),
                digestCandidateHit: EffectEvaluator.delay(eventNights: candidate, window: window) != nil,
                digestCandidateBackground: EffectEvaluator.delay(eventNights: background, window: window) != nil,
                oppositeDirectionHit: opposite
            )
        }
    }

    static func share(_ days: [DayTrace], nights: Range<Int>) -> Share {
        var share = Share()
        for day in days where day.layers.swcBand && nights.contains(day.night) {
            share.swcDays += 1
            let tier = StatusItem.tier(
                band: day.band, acuteIsYellow: day.isYellow, cusumIsRed: day.cusumIsRed, labels: day.labels, isScored: day.isScored
            )
            if tier == .care { share.careDays += 1 }
        }
        return share
    }
}
