import Foundation
import ModelEngine

/// 一次高原行（阶段 7 Task 2 的 `.altitudeTrips` 场景，计划「高原」）：第 `nights` 夜在海拔 `meters` 米。
///
/// 第 k 夜（段首 k = 0）的效应 × 0.8^k（习服）：SpO₂ −3.5 点 / 每 1000 m、睡眠 RHR +12 bpm / 每 1000 m（都按 1500 m 以上的部分）、
/// 呼吸率 +U(0.3, 1.2) rpm、ln rMSSD −U(0, 0.05)、皮温不动。出处 Boos 2018（2840 m：夜间 HR 53 → 69、SpO₂ 96.8 → 92.2，ECG 与指夹血氧，
/// 可穿戴上的幅度是推断，**弱**）：1.34 km × 12 = +16 bpm、× 3.5 = −4.7 点，与之吻合。
/// 30% 的用户每年 1–2 次、每次 3–10 夜、海拔 U(2000, 3500) m；70% 不跨时区（不会被 TRAVEL 吃掉），其余跨 2–6 个时区。
public struct AltitudeTrip: Sendable, Equatable {
    public let nights: ClosedRange<Int>
    public let meters: Double
    /// 相对家庭时区的偏移，小时；0 = 不跨时区。
    public let timezoneShiftHours: Int
    /// 段首那一夜的呼吸率抬升（rpm），逐夜 × 0.8^k。
    public let respiratoryRise: Double
    /// 段首那一夜的 ln rMSSD 下降（正数），逐夜 × 0.8^k。
    public let lnRMSSDDrop: Double

    public init(nights: ClosedRange<Int>, meters: Double, timezoneShiftHours: Int, respiratoryRise: Double, lnRMSSDDrop: Double) {
        self.nights = nights
        self.meters = meters
        self.timezoneShiftHours = timezoneShiftHours
        self.respiratoryRise = respiratoryRise
        self.lnRMSSDDrop = lnRMSSDDrop
    }

    public static let thresholdMeters = 1_500.0
    public static let spo2DropPerKilometer = 3.5
    public static let rhrRisePerKilometer = 12.0
    public static let acclimatizationPerNight = 0.8
    public static let travelerShare = 0.3
    static let tripsPerYear: ClosedRange<Int> = 1...2
    static let tripNights: ClosedRange<Int> = 3...10
    static let altitudeRange = 2_000.0..<3_500.0
    static let timezoneCrossingShare = 0.3
    static let timezoneShift: ClosedRange<Int> = 2...6
    static let respiratoryRange = 0.3..<1.2
    static let lnRMSSDRange = 0.0..<0.05
    /// 段首不早于这一夜（确认层、SWC 带都已激活）；段尾之后至少留这么多夜。
    static let earliestStartNight = 60
    static let tailNights = 10
    /// 段首之前这么多夜里有普通出行就不放（出行回来后的 TRAVEL 标签最长 7 天），不跨时区的段才真的没有标签。
    static let regularTripMarginNights = 14

    /// 第 `night` 夜的习服系数 0.8^k；段外为 0。
    public func intensity(atNight night: Int) -> Double {
        guard nights.contains(night) else { return 0 }
        return pow(Self.acclimatizationPerNight, Double(night - nights.lowerBound))
    }

    /// 1500 m 以上的千米数。
    public var kilometersAboveThreshold: Double { max(0, meters - Self.thresholdMeters) / 1_000 }

    public func spo2Drop(atNight night: Int) -> Double {
        Self.spo2DropPerKilometer * kilometersAboveThreshold * intensity(atNight: night)
    }

    public func restingHeartRateRise(atNight night: Int) -> Double {
        Self.rhrRisePerKilometer * kilometersAboveThreshold * intensity(atNight: night)
    }

    /// 一个用户的高原行（`ReplaySeed.Stream.altitude`）。先 2 个数定是否常去高原与每年几次，再按回放年数（向上取整）每年 2 个候选、
    /// 每个候选恰好 8 个数；候选与普通出行（之前 14 夜、之后 3 夜）或另一段高原（前后 7 夜）重叠、或放不下就丢。取数与结果无关。
    public static func trips(for user: SyntheticUser) -> [AltitudeTrip] {
        var g = SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .altitude
        ))
        let days = user.nights.count
        let traveler = g.bernoulli(travelerShare)
        let perYear = g.integer(tripsPerYear.lowerBound, tripsPerYear.upperBound)
        let years = max(1, Int((Double(days) / 365.25).rounded(.up)))
        var trips: [AltitudeTrip] = []
        for _ in 0..<years {
            for slot in 0..<tripsPerYear.upperBound {
                let start = g.integer(earliestStartNight, max(earliestStartNight, days - 1))
                let length = g.integer(tripNights.lowerBound, tripNights.upperBound)
                let meters = g.uniform(altitudeRange.lowerBound, altitudeRange.upperBound)
                let crosses = g.bernoulli(timezoneCrossingShare)
                let magnitude = g.integer(timezoneShift.lowerBound, timezoneShift.upperBound)
                let eastward = g.bernoulli(0.5)
                let respiratory = g.uniform(respiratoryRange.lowerBound, respiratoryRange.upperBound)
                let ln = g.uniform(lnRMSSDRange.lowerBound, lnRMSSDRange.upperBound)
                guard traveler, slot < perYear else { continue }
                let end = start + length - 1
                guard end + tailNights < days else { continue }
                // 前面留足 TRAVEL 标签的最长余量（`ContextLabeler.maximumTravelDays` = 7，再加一周），后面 3 夜。
                let nearTrip = (max(0, start - regularTripMarginNights)...min(days - 1, end + 3)).contains { user.nights[$0].isOnTrip }
                let nearAltitude = trips.contains { start <= $0.nights.upperBound + 7 && $0.nights.lowerBound <= end + 7 }
                guard !nearTrip, !nearAltitude else { continue }
                trips.append(AltitudeTrip(
                    nights: start...end, meters: meters, timezoneShiftHours: crosses ? (eastward ? magnitude : -magnitude) : 0,
                    respiratoryRise: respiratory, lnRMSSDDrop: ln
                ))
            }
        }
        return trips.sorted { $0.nights.lowerBound < $1.nights.lowerBound }
    }
}
