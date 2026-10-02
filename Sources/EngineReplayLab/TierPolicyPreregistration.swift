import Foundation
import ModelEngine
import VitalsCore

/// 阶段 7 Task 16 的预注册选取（计划 T16「预注册网格」，写死再跑、未改动；计数口径与平局细则见裁定 R-P7-H3、R-P7-H4，先于任何回放提交）。
///
/// 网格 m ∈ {0, 0.1, 0.2, 0.3} × n ∈ {1, 2, 3}；(0, 1) = 现行（2.12.0 的逐日档）。在调参种子（`--preset full`）上选：
/// - 目标：生产口径空跑的翻档次数 / 激活人年（SWC 带层激活的天 ÷ 365.25）最少；
/// - 约束 (i)：缓慢 HRV 下降（−0.12 × 8 周）爬坡期的 Care 占比 − 成对空跑同窗 Care 占比 ≥ 现行的这个差 − 1 个百分点（占比按人合并：Σ Care 天 ÷ Σ 激活天）；
/// - 约束 (ii)：同一注入爬坡期首次进入 Care 的延迟中位 ≤ 现行 + 3 天（窗内没进 Care 按 +∞，中位落在 +∞ 上即 +∞）；
/// - 约束 (iii)：空跑里看到的 Care → Go（上一个有档日 Care、当天 Go）次数 ≤ 现行（计划「仍为 0」：现行为 0 时即为 0）；
/// - 平局：目标与最小值相差 < 0.05 / 激活人年（计划第 6.2 节第 5 条）视为并列，取离 (0, 1) 网格步数最少的，再取 n 小的、再取 m 小的
///  （计划「平局取更小的 m、n」；一个点在 m、n 上都不大于另一个时它的步数必然更少）。
/// 留出种子（`--preset holdout`）上确认：选中的点对留出种子自己的现行同样满足 (i)–(iii)，且翻档次数 / 激活人年低于现行；不满足 → 不采纳，
/// 停下报告（计划第 6.2 节第 1 条：不许换网格重跑到过为止）。
public struct TierPolicyPreregistration: Sendable, Equatable {

    public static let rampShareTolerance = 0.01
    public static let delayToleranceDays = 3.0
    public static let tieTolerancePerYear = 0.05

    /// 一个网格点的判据量。
    public struct Row: Sendable, Equatable {
        public let settings: SustainedBandSettings
        public let flipsPerYear: Double?
        public let careToGoSeen: Int
        /// −0.12 爬坡期 Care 占比 − 成对空跑 Care 占比。
        public let rampCareDifference: Double?
        /// −0.12 爬坡期首次进入 Care 的延迟中位（夜；+∞ = 过半注入窗内没进 Care）。
        public let entryDelayMedian: Double?
        public let meetsRampShare: Bool
        public let meetsDelay: Bool
        public let meetsCareToGo: Bool

        public var isFeasible: Bool { meetsRampShare && meetsDelay && meetsCareToGo }
    }

    public let rows: [Row]
    /// 选中的点（没有可行点为 nil——现行自己恒可行，所以正常不会是 nil）。
    public let selected: SustainedBandSettings?

    public init(results: ReplayResults) {
        let current = Self.measure(results, .noHysteresis)
        self.rows = SustainedBandSettings.grid.map { settings in
            Self.row(settings, Self.measure(results, settings), current: current)
        }
        selected = Self.select(rows)
    }

    /// 一个点对现行的判据行。
    static func row(_ settings: SustainedBandSettings, _ value: Measure, current: Measure) -> Row {
        Row(
            settings: settings, flipsPerYear: value.flipsPerYear, careToGoSeen: value.careToGoSeen,
            rampCareDifference: value.rampDifference, entryDelayMedian: value.delayMedian,
            meetsRampShare: atLeast(value.rampDifference, current.rampDifference.map { $0 - rampShareTolerance }),
            meetsDelay: atMost(value.delayMedian, current.delayMedian.map { $0 + delayToleranceDays }),
            meetsCareToGo: value.careToGoSeen <= current.careToGoSeen
        )
    }

    /// 车道 I T37 第二部分 (b)（裁定 R-P7-I23）：生产的 (m, n) 在另一种数据口径（Apple）的轨迹上对同口径的 (0, 1)——与留出确认同一条
    ///（`confirms`）：(i)–(iii) 都满足且翻档次数低于 (0, 1)。`current` / `production` 是那种口径上两条规则的合计（`ReplayResults.appleTierPolicy`）。
    public struct DeviceConfirmation: Sendable, Equatable {
        public let current: Row
        public let production: Row

        public init(current: TierPolicyOutcome, production: TierPolicyOutcome, settings: SustainedBandSettings = .production) {
            let reference = TierPolicyPreregistration.measure(current)
            self.current = TierPolicyPreregistration.row(.noHysteresis, reference, current: reference)
            self.production = TierPolicyPreregistration.row(settings, TierPolicyPreregistration.measure(production), current: reference)
        }

        public var passes: Bool {
            guard production.isFeasible, let flips = production.flipsPerYear, let reference = current.flipsPerYear else { return false }
            return production.settings == .noHysteresis || flips < reference
        }
    }

    /// 预注册的选取（见类型注释）。
    static func select(_ rows: [Row]) -> SustainedBandSettings? {
        let feasible = rows.filter { $0.isFeasible && $0.flipsPerYear != nil }
        guard let best = feasible.compactMap(\.flipsPerYear).min() else { return nil }
        let tied = feasible.filter { ($0.flipsPerYear ?? .infinity) - best < tieTolerancePerYear }
        return tied.map(\.settings).min { lhs, rhs in
            (lhs.gridSteps, lhs.requiredEvaluableDays, lhs.marginHalfWidths) < (rhs.gridSteps, rhs.requiredEvaluableDays, rhs.marginHalfWidths)
        }
    }

    public func row(_ settings: SustainedBandSettings) -> Row? {
        rows.first { $0.settings == settings }
    }

    /// 留出种子上的确认（见类型注释）：`settings` 对本结果自己的现行满足 (i)–(iii)，且翻档次数低于现行。
    public func confirms(_ settings: SustainedBandSettings) -> Bool {
        guard let candidate = row(settings), let current = row(.noHysteresis) else { return false }
        guard candidate.isFeasible, let flips = candidate.flipsPerYear, let reference = current.flipsPerYear else { return false }
        return settings == .noHysteresis || flips < reference
    }

    // MARK: - 计量

    struct Measure {
        let flipsPerYear: Double?
        let careToGoSeen: Int
        let rampDifference: Double?
        let delayMedian: Double?
    }

    static func measure(_ results: ReplayResults, _ settings: SustainedBandSettings) -> Measure {
        measure(results.tierPolicy(.hysteresis(settings)))
    }

    /// 一条取档规则的合计（空跑按人相加、爬坡痕迹按用户顺序拼接）上的判据量。
    static func measure(_ policy: TierPolicyOutcome) -> Measure {
        let null = policy.null
        let ramps = policy.ramps.filter { $0.kind == .hrvDecline }
        let ramp = ramps.map(\.ramp).reduce(TierRampOutcome.Share(), +)
        let nullRamp = ramps.map(\.nullRamp).reduce(TierRampOutcome.Share(), +)
        let difference: Double? = ramp.fraction.flatMap { injected in nullRamp.fraction.map { injected - $0 } }
        return Measure(
            flipsPerYear: null.swcDays > 0 ? Double(null.flips) / (Double(null.swcDays) / 365.25) : nil,
            careToGoSeen: null.careToGoSeen,
            rampDifference: difference,
            delayMedian: censoredMedian(ramps.map(\.entryDelay))
        )
    }

    /// 右删失的中位：nil 按 +∞ 排在最后；R type 7 插值，两个邻点任一为 +∞ 时为 +∞。空为 nil。
    public static func censoredMedian(_ delays: [Int?]) -> Double? {
        guard !delays.isEmpty else { return nil }
        let sorted = delays.map { $0.map(Double.init) ?? .infinity }.sorted()
        let position = 0.5 * Double(sorted.count - 1)
        let lower = Int(position.rounded(.down))
        let upper = min(lower + 1, sorted.count - 1)
        let weight = position - Double(lower)
        if sorted[lower] == .infinity || (weight > 0 && sorted[upper] == .infinity) { return .infinity }
        return weight > 0 ? sorted[lower] * (1 - weight) + sorted[upper] * weight : sorted[lower]
    }

    static func atLeast(_ value: Double?, _ bound: Double?) -> Bool {
        guard let bound else { return true }
        guard let value else { return false }
        return value >= bound
    }

    static func atMost(_ value: Double?, _ bound: Double?) -> Bool {
        guard let bound else { return true }
        guard let value else { return false }
        return value <= bound
    }
}
