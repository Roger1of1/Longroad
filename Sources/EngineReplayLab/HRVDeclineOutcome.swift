import AgeEngine
import Foundation
import ModelEngine
import VitalsCore

/// ln rMSSD 缓慢下降（`SlowChange.Kind.hrvDecline`）一次注入的坡度痕迹：爬坡 8 周与之后保持 8 周里，SWC 激活日中 Care（上坡）的
/// 天数，注入跑与成对空跑各一份（实地核对 1 的追加验证 (b)：28 日滚动带会吸收多慢的下降、吸收掉的部分有没有别的层接住）。
/// 检出（长期层或周报）在 `EffectOutcome` 里，这里只量「带」这一路还看得见多少。
public struct HRVDeclineOutcome: Sendable, Equatable {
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

    public let ramp: Share
    public let hold: Share
    public let nullRamp: Share
    public let nullHold: Share

    public init(ramp: Share, hold: Share, nullRamp: Share, nullHold: Share) {
        self.ramp = ramp
        self.hold = hold
        self.nullRamp = nullRamp
        self.nullHold = nullHold
    }

    /// 注入跑里每个 ln rMSSD 缓慢下降一份；没有这类效应为空。
    public static func outcomes(trace: UserRunTrace, nullTrace: UserRunTrace) -> [HRVDeclineOutcome] {
        trace.effects.compactMap { effect in
            guard case .slow(let change) = effect, change.kind == .hrvDecline else { return nil }
            let ramp = change.startNight..<(change.startNight + change.rampDays)
            let hold = ramp.upperBound..<(ramp.upperBound + change.rampDays)
            return HRVDeclineOutcome(
                ramp: share(trace.days, nights: ramp), hold: share(trace.days, nights: hold),
                nullRamp: share(nullTrace.days, nights: ramp), nullHold: share(nullTrace.days, nights: hold)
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
