import Foundation
import VitalsCore

/// 个人的月经相位偏移「黄体 − 卵泡」（阶段 7 Task 12，裁定 R-P7-19、R-P7-M5；计划第 4.7 节契约）：`MenstrualHandling.offsetNoR0` /
/// `.offsetR0` 下，打了 LUTEAL 的夜的当夜值与基线窗里黄体夜的值都先减去它（`RobustBaseline`），显式扣掉周期效应，代替 R0 的阈值放大。
///
/// # 估计（`estimate`）
///
/// - 只用**已完成**的周期：下次起点不晚于第 t − 7 夜（与滞后基线同一个滞后，不让还在进行的急性扰动进估计），长度落在 20–45 天、起点不在门控里
///  （`CycleModel.completedCycles`），取最近 6 个。
/// - 每个周期按**事后**的边界分段（下次开始已经登记了，这是估计时刻已知的事实）：黄体 = 下次开始前 13 夜，卵泡 = 其余；每段取合格夜
///  （检测器可用、行自带标签与基线剔除集不相交）该通道值的中位，两段各 ≥ 3 夜才有这个周期的差。
/// - 个人值 = 各周期差的中位；向人群先验收缩：(n · 个人 + n₀ · 先验) / (n + n₀)，n₀ = 2，n = 该通道有差的周期数；n = 0 就是先验。
/// - 只看行自带的标签、不看急性层的事后改标：偏移因此只由 rows 与周期模型决定，校准重算过去的 z 时不用跟着改标作废（R-P7-M5）；
///   周期内的中位对个别被改标的夜不敏感。
///
/// 纯函数：只读 `rows[0...t − 7]` 与周期模型里不晚于那一夜的起点，所以逐日推进与全量重放逐位相同。
public struct PhaseOffsets: Sendable, Equatable, Codable {
    public let sleepRHR: Double
    public let skinTemp: Double
    public let respiratoryRate: Double
    public let lnRMSSD: Double
    /// 参与估计的已完成周期数（最近的 ≤ 6 个；各通道实际有差的周期可能更少）。0 = 纯先验。
    public let cyclesUsed: Int

    private typealias M = EngineParameters.Menstrual

    public init(sleepRHR: Double, skinTemp: Double, respiratoryRate: Double, lnRMSSD: Double, cyclesUsed: Int) {
        self.sleepRHR = sleepRHR
        self.skinTemp = skinTemp
        self.respiratoryRate = respiratoryRate
        self.lnRMSSD = lnRMSSD
        self.cyclesUsed = cyclesUsed
    }

    /// 人群先验（R-P7-19）：RHR +2.5 bpm、皮温 +0.3 °C、RR +0.2 rpm、ln rMSSD −0.05。
    public static let prior = PhaseOffsets(
        sleepRHR: M.priorOffsetSleepRHR, skinTemp: M.priorOffsetSkinTemp, respiratoryRate: M.priorOffsetRespiratoryRate,
        lnRMSSD: M.priorOffsetLnRMSSD, cyclesUsed: 0
    )

    /// 该通道的偏移。
    public func offset(for channel: AcuteChannel) -> Double {
        switch channel {
        case .sleepRHR: sleepRHR
        case .respiratoryRate: respiratoryRate
        case .skinTemp: skinTemp
        case .lnRMSSD: lnRMSSD
        }
    }

    /// 第 t 夜用的偏移（见类型注释）。t − 7 < 0 或没有已完成周期时是先验。
    public static func estimate(rows: [FeatureRow], cycle: CycleModel, through t: Int) -> PhaseOffsets {
        let last = t - EngineParameters.Baseline.lagEndDays
        guard last >= 0, rows.indices.contains(last) else { return prior }
        let cycles = Array(cycle.completedCycles(nextStartOnOrBefore: CycleModel.nightDate(of: rows[last]))
            .suffix(M.offsetRecentCycles))
        guard !cycles.isEmpty else { return prior }

        var differences: [AcuteChannel: [Double]] = [:]
        for completed in cycles {
            let lutealStart = completed.nextStart.addingTimeInterval(-Double(M.lutealWindowNights) * 86_400)
            let follicular = eligibleRows(rows, from: completed.start, before: lutealStart, through: last)
            let luteal = eligibleRows(rows, from: lutealStart, before: completed.nextStart, through: last)
            for channel in AcuteChannel.allCases {
                let lutealValues = luteal.compactMap { channel.value(in: rows[$0]) }
                let follicularValues = follicular.compactMap { channel.value(in: rows[$0]) }
                guard lutealValues.count >= M.offsetMinimumNightsPerPhase,
                      follicularValues.count >= M.offsetMinimumNightsPerPhase,
                      let lutealMedian = DeterministicStats.median(lutealValues),
                      let follicularMedian = DeterministicStats.median(follicularValues)
                else { continue }
                differences[channel, default: []].append(lutealMedian - follicularMedian)
            }
        }
        func shrunk(_ channel: AcuteChannel) -> Double {
            let prior = Self.prior.offset(for: channel)
            guard let values = differences[channel], let personal = DeterministicStats.median(values) else { return prior }
            let n = Double(values.count)
            return (n * personal + M.offsetPriorCycles * prior) / (n + M.offsetPriorCycles)
        }
        return PhaseOffsets(
            sleepRHR: shrunk(.sleepRHR), skinTemp: shrunk(.skinTemp), respiratoryRate: shrunk(.respiratoryRate),
            lnRMSSD: shrunk(.lnRMSSD), cyclesUsed: cycles.count
        )
    }

    /// 夜锚点落在 [from, before) 的行里、下标 ≤ `through` 的合格行（检测器可用、自带标签与基线剔除集不相交），升序下标。
    /// 行按周期开始时刻递增，夜锚点单调不减，二分找起点。
    private static func eligibleRows(_ rows: [FeatureRow], from: Date, before: Date, through: Int) -> [Int] {
        let limit = from.addingTimeInterval(-43_200)
        var low = 0
        var high = through + 1
        while low < high {
            let middle = (low + high) / 2
            if CycleModel.nightDate(of: rows[middle]) < limit {
                low = middle + 1
            } else {
                high = middle
            }
        }
        var result: [Int] = []
        var index = low
        while index <= through {
            let night = CycleModel.nightDate(of: rows[index])
            if CycleModel.days(from: before, to: night) >= 0 { break }
            if CycleModel.days(from: from, to: night) >= 0, rows[index].isDetectorEligible,
               rows[index].labels.isDisjoint(with: EngineParameters.Baseline.excludedLabels) {
                result.append(index)
            }
            index += 1
        }
        return result
    }
}
