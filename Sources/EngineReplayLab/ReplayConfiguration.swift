import Foundation
import ModelEngine

/// 一次回放实验的规模与场景。结果只由这里的值决定（固定种子、固定取数顺序）。
public struct ReplayConfiguration: Sendable, Equatable {
    /// 总体种子；每个种子一组互相独立的用户。
    public var populationSeeds: [UInt64]
    public var usersPerSeed: Int
    /// 每个用户的回放夜数（闭区间内均匀抽）。任务书：每人 2–3 年。
    public var dayRange: ClosedRange<Int>
    /// AR(1) 校准的模拟条数（生产 10⁴，规格 7.1）。
    public var calibrationSimulations: Int
    /// 要跑的场景；`.null` 必须在内（注入跑的背景命中与反事实的空跑都靠它）。
    public var scenarios: [ReplayScenario]
    /// 确认层冻结上限的变体（R4-5-1）：每个 L 让引擎在空跑、急性注入、缓慢 RHR 上升三个场景（配置里有的）上整段重跑。空 = 不评估。
    public var levelFreezeCaps: [LevelFreezeCapVariant]
    /// 长期层 ln rMSSD 的网格（裁定 R-F3，`HRVTuningGrid`）：每个折扣让引擎在网格场景（配置里有的：四种空跑口径、三个 ln rMSSD 注入）上
    /// 整段重跑，可信水平、节拍与幅度门离线重评。空 = 不评估。
    public var hrvTuningGrid: [LongTermTrendSettings]

    public init(
        populationSeeds: [UInt64], usersPerSeed: Int, dayRange: ClosedRange<Int>, calibrationSimulations: Int,
        scenarios: [ReplayScenario], levelFreezeCaps: [LevelFreezeCapVariant] = [],
        hrvTuningGrid: [LongTermTrendSettings] = []
    ) {
        precondition(scenarios.contains(.null), "场景里必须有 .null")
        self.populationSeeds = populationSeeds
        self.usersPerSeed = usersPerSeed
        self.dayRange = dayRange
        self.calibrationSimulations = calibrationSimulations
        self.scenarios = scenarios.sorted()
        self.levelFreezeCaps = levelFreezeCaps.sorted()
        self.hrvTuningGrid = Array(Set(hrvTuningGrid)).sorted()
    }

    /// 完整版：3 个种子 × 40 人 × 2–3 年 ≈ 300 人年，生产校准预算，全部场景（五种空假设对照——含 ln rMSSD 的两种慢波动口径（R-F3）、急性注入、
    /// 两档慢变化 × 生产口径与 Apple 窗旧口径两种口径、缓慢 RHR 上升、ln rMSSD 缓慢下降 / 较快下降 / 回升），确认层冻结上限的全部候选（R4-5-1）
    /// 与长期层 ln rMSSD 的整个网格（R-F3）。
    public static let full = ReplayConfiguration(
        populationSeeds: [20_260_923, 20_260_924, 20_260_925],
        usersPerSeed: 40,
        dayRange: 730...1_095,
        calibrationSimulations: EngineParameters.CUSUM.calibrationSimulations,
        scenarios: [
            .null,
            ReplayScenario(effects: .none, data: .unroundedRHR),
            ReplayScenario(effects: .none, data: .legacyAppleWindows),
            ReplayScenario(effects: .none, data: .noiseOnly),
            ReplayScenario(effects: .none, data: .hrvWander),
            ReplayScenario(effects: .none, data: .hrvWanderSinusoid),
            .acute,
            .slow(.moderate),
            .slow(.large),
            .slow(.moderate, data: .legacyAppleWindows),
            .slow(.large, data: .legacyAppleWindows),
            .restingHeartRateRise,
            .hrvDecline,
            .hrvFastDecline,
            .hrvRise,
        ],
        levelFreezeCaps: LevelFreezeCapVariant.catalog,
        hrvTuningGrid: HRVTuningGrid.full
    )

    /// 缩小版（测试用）：1 个种子 × 8 人 × 约 2.5 年 ≈ 20 人年，校准 500 条（R-2-4 的测试预算）。
    public static let smoke = ReplayConfiguration(
        populationSeeds: [20_260_923],
        usersPerSeed: 8,
        dayRange: 900...930,
        calibrationSimulations: 500,
        scenarios: [.null, .acute, .slow(.large)]
    )
}
