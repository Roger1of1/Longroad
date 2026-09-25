import Foundation
import ModelEngine
import VitalsCore

/// 夏令时切换（阶段 7 Task 2，计划「夏令时」）：`observesDST` 的用户在春季切换后 3–5 夜睡得少一点、HRV 略低、RHR 略高，
/// 秋季切换那一夜多睡一会儿。只对阶段 7 人群；阶段 6 人群为空（旧口径没有这一成分）。
///
/// 幅度（逐次切换均匀抽，**弱**：Harrison 2013 综述里切换后睡眠时长与效率的下降多为 10–40 分钟、持续数日，HRV / RHR 的变化没有可靠的
/// 可穿戴数据，取与晚睡 1 小时同量级的保守值）：春季 U(3, 5) 夜，TST −U(10, 40) 分、ln rMSSD −U(0.02, 0.05)、RHR +U(0.5, 1.5) bpm；
/// 秋季 1 夜 TST +U(0, 30) 分。切换夜 = 实验室夏令时窗（`CivilDate.isNorthernDST`，03-25 起、10-28 前）进出的第一夜。
///
/// 取数：`ReplaySeed.Stream.clockShift` 一条流，每次切换恰好 5 个数（与方向无关）。
public struct ClockShift: Sendable, Equatable {
    /// 逐夜的附加量（与 `SyntheticUser.nights` 对齐）：睡眠时长（分钟）、ln rMSSD、睡眠 RHR（bpm）。
    public let totalSleepMinutes: [Double]
    public let lnRMSSD: [Double]
    public let restingHeartRate: [Double]
    /// 春季切换后受影响的夜段。
    public let springSegments: [ClosedRange<Int>]
    /// 秋季切换那一夜。
    public let autumnNights: [Int]

    public init(
        totalSleepMinutes: [Double], lnRMSSD: [Double], restingHeartRate: [Double], springSegments: [ClosedRange<Int>],
        autumnNights: [Int]
    ) {
        self.totalSleepMinutes = totalSleepMinutes
        self.lnRMSSD = lnRMSSD
        self.restingHeartRate = restingHeartRate
        self.springSegments = springSegments
        self.autumnNights = autumnNights
    }

    static let springNights: ClosedRange<Int> = 3...5
    static let springSleepLoss = 10.0..<40.0
    static let springLnRMSSDDrop = 0.02..<0.05
    static let springRHRRise = 0.5..<1.5
    static let autumnSleepGain = 0.0..<30.0

    public static func generate(user: SyntheticUser) -> ClockShift {
        let count = user.nights.count
        var tst = [Double](repeating: 0, count: count)
        var ln = [Double](repeating: 0, count: count)
        var rhr = [Double](repeating: 0, count: count)
        var spring: [ClosedRange<Int>] = []
        var autumn: [Int] = []
        guard user.traits.population == .phase7, user.traits.observesDST, count > 0 else {
            return ClockShift(totalSleepMinutes: tst, lnRMSSD: ln, restingHeartRate: rhr, springSegments: [], autumnNights: [])
        }
        var g = SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .clockShift
        ))
        let calendar = Calendar.deterministic(offset: 0)
        var previous = CivilDate(dayNumber: user.nights[0].dayNumber - 1, calendar: calendar).isNorthernDST
        for night in 0..<count {
            let isDST = CivilDate(dayNumber: user.nights[night].dayNumber, calendar: calendar).isNorthernDST
            defer { previous = isDST }
            guard isDST != previous else { continue }
            let nights = g.integer(springNights.lowerBound, springNights.upperBound)
            let loss = g.uniform(springSleepLoss.lowerBound, springSleepLoss.upperBound)
            let drop = g.uniform(springLnRMSSDDrop.lowerBound, springLnRMSSDDrop.upperBound)
            let rise = g.uniform(springRHRRise.lowerBound, springRHRRise.upperBound)
            let gain = g.uniform(autumnSleepGain.lowerBound, autumnSleepGain.upperBound)
            if isDST {
                let last = min(count - 1, night + nights - 1)
                for affected in night...last {
                    tst[affected] -= loss
                    ln[affected] -= drop
                    rhr[affected] += rise
                }
                spring.append(night...last)
            } else {
                tst[night] += gain
                autumn.append(night)
            }
        }
        return ClockShift(totalSleepMinutes: tst, lnRMSSD: ln, restingHeartRate: rhr, springSegments: spring, autumnNights: autumn)
    }
}
