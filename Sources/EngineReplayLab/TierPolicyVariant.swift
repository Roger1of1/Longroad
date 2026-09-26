import Foundation
import ModelEngine
import VitalsCore

/// 坡度档的取档规则变体（阶段 7 Task 16 的 Z 表，裁定 R-P7-26、R-P7-27、R-P7-H3、R-P7-H5）。全部按引擎轨迹离线重算，不改生产：
/// - `hysteresis(settings)`：预注册网格 m ∈ {0, 0.1, 0.2, 0.3} × n ∈ {1, 2, 3} 的一个点。持续带用生产同一个纯函数
///  （`SustainedBandState.advance`），输入是轨迹里当天引擎的带中心、半宽与 7 日均值（`DayTrace.swcCenter` 等）；可评估 ⇔ SWC 层激活
///   且逐日带位置不是 `.unavailable`；`swcStateReset` 的日子先清回初值——与引擎第 7 步逐日相同，生产设定的那一点与引擎的
///  `sustainedBand` 逐夜相同（测试钉住）。
/// - `jointTraining`（C5 的 J1，只报告）：在生产持续档上，近 7 天（当夜与前 6 行）有 ≥ 3 个 TRAINING 夜、持续带在带上、且当夜睡眠 RHR
///   低于它自己的个人范围 → Steady（本来是 Go）。
/// - `jointRestingHeartRate`（C5 的 J2，只报告）：在生产持续档上，持续带在带内、且当夜与前两行的睡眠 RHR 都高于各自那一夜的个人范围
///   → Care（本来是 Steady）。
/// 睡眠 RHR 的个人范围 = `RollingPersonalRange`，口径见 `EngineParameters.SleepRHRRange`（最近 28 行不含当夜的合格夜、中位 ± max(0.5 SD, 1 bpm)、
/// ≥ 14 个值）；合格夜用轨迹里当天的有效标签与检测器看到的 RHR（校准夜为 nil）。没有范围的夜不触发 J1 / J2。
public enum TierPolicyVariant: Hashable, Sendable, Comparable, CustomStringConvertible {
    case hysteresis(SustainedBandSettings)
    case jointTraining
    case jointRestingHeartRate

    /// 预注册网格的 12 个点（(0, 1) = 2.12.0 的逐日档）。
    public static let grid: [TierPolicyVariant] = SustainedBandSettings.grid.map { .hysteresis($0) }
    /// Z 表的全部行：网格 + C5 两个变体。
    public static let catalog: [TierPolicyVariant] = grid + [.jointTraining, .jointRestingHeartRate]
    /// 现行（2.12.0：没有滞回）。
    public static let current = TierPolicyVariant.hysteresis(.noHysteresis)
    /// 生产设定（`EngineParameters.SustainedBand`）。
    public static let production = TierPolicyVariant.hysteresis(.production)

    public var settings: SustainedBandSettings? {
        if case .hysteresis(let settings) = self { return settings }
        return nil
    }

    private var order: (Int, SustainedBandSettings) {
        switch self {
        case .hysteresis(let settings): (0, settings)
        case .jointTraining: (1, .noHysteresis)
        case .jointRestingHeartRate: (2, .noHysteresis)
        }
    }

    public static func < (lhs: TierPolicyVariant, rhs: TierPolicyVariant) -> Bool {
        let (l, r) = (lhs.order, rhs.order)
        return l.0 != r.0 ? l.0 < r.0 : l.1 < r.1
    }

    public var description: String {
        switch self {
        case .hysteresis(let settings): "m, n = \(settings)"
        case .jointTraining: "J1：高负荷期 HRV 带上 + 睡眠 RHR 低于范围 → Steady"
        case .jointRestingHeartRate: "J2：HRV 带内 + 睡眠 RHR 高于范围连续 ≥ 3 夜 → Care"
        }
    }

    // MARK: - 逐日档位

    /// 与 `trace.days` 一一对应的档位（nil = 缺档）。
    public func tiers(days: [DayTrace]) -> [StatusTier?] {
        switch self {
        case .hysteresis(let settings):
            return Self.sustainedBands(days: days, settings: settings).enumerated().map { index, band in days[index].tier(band: band) }
        case .jointTraining:
            return jointTiers(days: days)
        case .jointRestingHeartRate:
            return jointTiers(days: days)
        }
    }

    /// 按网格点离线重算的逐日持续带位置（不可评估日 `.unavailable`）。
    public static func sustainedBands(days: [DayTrace], settings: SustainedBandSettings) -> [BandPosition] {
        var state = SustainedBandState.initial
        return days.map { day in
            if day.swcStateReset {
                state = .initial
            }
            guard day.layers.swcBand, day.band != .unavailable,
                  let center = day.swcCenter, let halfWidth = day.swcHalfWidth, let rolling = day.swcRolling7Mean else {
                return .unavailable
            }
            return state.advance(rolling7Mean: rolling, center: center, halfWidth: halfWidth, settings: settings)
        }
    }

    /// C5 两个变体：只改生产持续档的一种情形（见类型注释）。
    private func jointTiers(days: [DayTrace]) -> [StatusTier?] {
        let ranges = Self.sleepRHRRanges(days: days)
        let aboveRange: [Bool] = days.indices.map { index in
            guard let rhr = days[index].rhr, let range = ranges[index] else { return false }
            return rhr > range.upperBound
        }
        return days.indices.map { index -> StatusTier? in
            let day = days[index]
            let tier = day.productionTier
            switch self {
            case .jointTraining:
                guard tier == .go, day.sustainedBand == .above,
                      let rhr = day.rhr, let range = ranges[index], rhr < range.lowerBound else { return tier }
                let window = days[max(0, index - (Self.trainingWindowRows - 1))...index]
                let trainingNights = window.filter { $0.labels.contains(.training) }.count
                return trainingNights >= Self.minimumTrainingNights ? .steady : tier
            case .jointRestingHeartRate:
                guard tier == .steady, day.sustainedBand == .within, index >= Self.consecutiveElevatedNights - 1 else { return tier }
                let run = (index - (Self.consecutiveElevatedNights - 1))...index
                return run.allSatisfy { aboveRange[$0] } ? .care : tier
            case .hysteresis:
                return tier
            }
        }
    }

    /// J1：近 7 天（当夜与前 6 行）。
    static let trainingWindowRows = 7
    /// J1：其中 ≥ 3 个 TRAINING 夜。
    static let minimumTrainingNights = 3
    /// J2：当夜与前两行，连续 3 夜。
    static let consecutiveElevatedNights = 3

    /// 每一行的睡眠 RHR 个人范围（`EngineParameters.SleepRHRRange` 的口径；不够 14 个合格值为 nil）。
    public static func sleepRHRRanges(days: [DayTrace]) -> [ClosedRange<Double>?] {
        typealias P = EngineParameters.SleepRHRRange
        let eligible: [Double?] = days.map { day in
            day.labels.isDisjoint(with: P.excludedLabels) ? day.rhr : nil
        }
        return days.indices.map { index in
            let window = Array(eligible[max(0, index - P.windowCycles)..<index])
            return RollingPersonalRange.range(
                values: window, halfWidthSDMultiplier: P.halfWidthSDMultiplier, floor: P.minimumHalfWidth, minimumCount: P.minimumCount
            )?.range
        }
    }
}
