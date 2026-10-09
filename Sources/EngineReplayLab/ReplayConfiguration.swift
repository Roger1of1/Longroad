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
    /// 合成人群的版本（阶段 7 Task 1）：`phase6` 逐位复现第 8–15 节的人群，`phase7` 是阶段 7 的人群。
    public var population: ReplayPopulation

    public init(
        populationSeeds: [UInt64], usersPerSeed: Int, dayRange: ClosedRange<Int>, calibrationSimulations: Int,
        scenarios: [ReplayScenario], levelFreezeCaps: [LevelFreezeCapVariant] = [],
        hrvTuningGrid: [LongTermTrendSettings] = [], population: ReplayPopulation = .phase7
    ) {
        precondition(scenarios.contains(.null), "场景里必须有 .null")
        self.population = population
        self.populationSeeds = populationSeeds
        self.usersPerSeed = usersPerSeed
        self.dayRange = dayRange
        self.calibrationSimulations = calibrationSimulations
        self.scenarios = scenarios.sorted()
        self.levelFreezeCaps = levelFreezeCaps.sorted()
        self.hrvTuningGrid = Array(Set(hrvTuningGrid)).sorted()
    }

    /// 调参种子（阶段 7 计划第 6.2 节）：`full` 与 `rf3` 用；各任务在它们上面选值。
    public static let tuningSeeds: [UInt64] = [20_260_923, 20_260_924, 20_260_925]
    /// 留出种子（阶段 7 计划第 6.2 节，Task 1 新增）：`holdout` 用；只确认、不选值。
    public static let holdoutSeeds: [UInt64] = [20_260_926, 20_260_927, 20_260_928]
    /// T11 第四轮的新确认种子（裁定 R-P7-C12，回放第 20.3 节）：预注册时核过从没在任何预设、测试与回放里跑过；只确认、不选值。
    public static let freshSeeds: [UInt64] = [20_261_001, 20_261_002, 20_261_003]

    /// T12 第二次预注册的选择种子与确认种子（裁定 R-P7-M13）：预注册时核过从没在任何预设、测试与回放里跑过。
    public static let menstrualSelectionSeeds: [UInt64] = [20_261_004, 20_261_005, 20_261_006]
    public static let menstrualConfirmationSeeds: [UInt64] = [20_261_007, 20_261_008, 20_261_009]

    /// 阶段 7 的完整版（第 16 节起的「现行」）：阶段 7 人群，3 个调参种子 × 40 人 × 2–3 年 ≈ 300 人年，生产校准预算，
    /// 场景 = `rf3` 的全部 + 高原行与 WHOOP 读数阶跃（Task 2），确认层冻结上限的候选同 `rf3`；长期层 ln rMSSD 的网格
    ///（R-F3，已裁定维持 2.11.0）不再跑（裁定 R-P7-42）。
    public static let full = ReplayConfiguration(
        populationSeeds: tuningSeeds,
        usersPerSeed: rf3.usersPerSeed,
        dayRange: rf3.dayRange,
        calibrationSimulations: rf3.calibrationSimulations,
        scenarios: rf3.scenarios + [.altitudeTrips, .whoopStep],
        levelFreezeCaps: rf3.levelFreezeCaps,
        population: .phase7
    )

    /// 留出版（阶段 7 Task 1）：与 `full` 同构成、同场景、同规模，只换三个种子（计划第 6.2 节）。
    public static let holdout: ReplayConfiguration = {
        var configuration = full
        configuration.populationSeeds = holdoutSeeds
        return configuration
    }()

    /// T11 第四轮的新确认组（裁定 R-P7-C12）：与 `full` 同构成、同场景、同规模，只换三个新种子。
    public static let fresh: ReplayConfiguration = {
        var configuration = full
        configuration.populationSeeds = freshSeeds
        return configuration
    }()

    /// T12 第二次预注册的选择组与确认组（裁定 R-P7-M13）：与 `full` 同构成、同规模，只换种子（网格只跑空跑与急性注入，由调用方收窄场景）。
    public static let menstrualSelection: ReplayConfiguration = {
        var configuration = full
        configuration.populationSeeds = menstrualSelectionSeeds
        return configuration
    }()

    public static let menstrualConfirmation: ReplayConfiguration = {
        var configuration = full
        configuration.populationSeeds = menstrualConfirmationSeeds
        return configuration
    }()

    /// 第 15 节（裁定 R-F3）那次的构成（引擎是现行的；第 15 节是 2.11.0 的数字）：阶段 6 人群，3 个种子 × 40 人 × 2–3 年 ≈ 300 人年，生产校准预算，全部场景（五种空假设对照——
    /// 含 ln rMSSD 的两种慢波动口径（R-F3）、急性注入、两档慢变化 × 生产口径与 Apple 窗旧口径两种口径、缓慢 RHR 上升、ln rMSSD 缓慢下降 /
    /// 较快下降 / 回升），确认层冻结上限的全部候选（R4-5-1）与长期层 ln rMSSD 的整个网格（R-F3）。
    public static let rf3 = ReplayConfiguration(
        populationSeeds: tuningSeeds,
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
        hrvTuningGrid: HRVTuningGrid.full,
        population: .phase6
    )

    /// Apple 单持的成对队列（阶段 7 车道 I Task 29）：阶段 7 人群、调参种子、`full` 的规模与校准预算；场景只要成对的四个
    /// （WHOOP 空跑与急性注入、同一批人只戴 Apple Watch 的空跑与急性注入），不跑冻结上限。`--preset apple` 写第 24 节（第 23 节冻结）；
    /// `apple-gate`、`apple-t37` 与 `--final --preset apple` 同用它（第 26、27、37a 节）。
    public static let apple = ReplayConfiguration(
        populationSeeds: tuningSeeds,
        usersPerSeed: rf3.usersPerSeed,
        dayRange: rf3.dayRange,
        calibrationSimulations: rf3.calibrationSimulations,
        scenarios: [.null, .acute, .appleNull, .appleAcute],
        population: .phase7
    )

    /// 同上，留出种子（`--preset apple-holdout` 写 24h.；`apple-gate-holdout`、`apple-t37-holdout`、`--final --preset apple-holdout` 同）。
    public static let appleHoldout: ReplayConfiguration = {
        var configuration = apple
        configuration.populationSeeds = holdoutSeeds
        return configuration
    }()

    /// 车道 I T37 第二部分（裁定 R-P7-I23，预注册见车道 I 计划 T37「第二部分」）：同一批人（与 `apple` 同种子、同规模），WHOOP 与 Apple 口径
    /// 各一份空跑、急性注入、ln rMSSD −0.12 × 8 周（T16 约束 (i)(ii) 用的注入）；不跑冻结上限。写第 35 节（`--preset apple-t37b`）。
    public static let appleT37b = ReplayConfiguration(
        populationSeeds: tuningSeeds,
        usersPerSeed: rf3.usersPerSeed,
        dayRange: rf3.dayRange,
        calibrationSimulations: rf3.calibrationSimulations,
        scenarios: [.null, .acute, .hrvDecline, .appleNull, .appleAcute, ReplayScenario(effects: .hrvDecline, data: .appleWatch)],
        population: .phase7
    )

    /// 同上，留出种子（`--preset apple-t37b-holdout`，写 35h.）。
    public static let appleT37bHoldout: ReplayConfiguration = {
        var configuration = appleT37b
        configuration.populationSeeds = holdoutSeeds
        return configuration
    }()

    /// 车道 I T33b（裁定 R-P7-I24，预注册见车道 I 计划 T33「T33b 执行口径」）：同一批人（与 `apple` 同种子、同规模），WHOOP 口径与
    /// Apple 白天负荷的三种用法（L∅ / L0 / L1，显式口径、不随生产变）各一份空跑与急性注入；不跑冻结上限。写第 36 节（`--preset apple-load`）。
    public static let appleLoad = ReplayConfiguration(
        populationSeeds: tuningSeeds,
        usersPerSeed: rf3.usersPerSeed,
        dayRange: rf3.dayRange,
        calibrationSimulations: rf3.calibrationSimulations,
        scenarios: [.null, .acute] + [ReplayScenario.DataVariant.appleWatchLoadNone, .appleWatchLoadStrain, .appleWatchLoadColumn].flatMap {
            [ReplayScenario(effects: .none, data: $0), ReplayScenario(effects: .acute, data: $0)]
        },
        population: .phase7
    )

    /// 同上，留出种子（`--preset apple-load-holdout`，写 36h.）。
    public static let appleLoadHoldout: ReplayConfiguration = {
        var configuration = appleLoad
        configuration.populationSeeds = holdoutSeeds
        return configuration
    }()

    /// 车道 I T38（预注册见车道 I 计划 T38 节）：只有 SDNN 的表的坡度变体。同一批人（与 `apple` 同种子、同规模），WHOOP 与 Apple 口径
    /// 各一份空跑与三个 HRV 慢变化注入（−0.12 × 8 周、−0.24 × 8 周、+0.12 × 8 周，同 Z 表）；不跑急性注入与冻结上限。
    /// 写第 29 节的 AN 表（`--preset apple-slope`）。
    public static let appleSlope = ReplayConfiguration(
        populationSeeds: tuningSeeds,
        usersPerSeed: rf3.usersPerSeed,
        dayRange: rf3.dayRange,
        calibrationSimulations: rf3.calibrationSimulations,
        scenarios: [.null, .hrvDecline, .hrvFastDecline, .hrvRise, .appleNull]
            + SDNNSlopeTally.rampKinds.map { ReplayScenario(effects: $0, data: .appleWatch) },
        population: .phase7
    )

    /// 同上，留出种子（`--preset apple-slope-holdout`，写 29h.）。
    public static let appleSlopeHoldout: ReplayConfiguration = {
        var configuration = appleSlope
        configuration.populationSeeds = holdoutSeeds
        return configuration
    }()

    /// 车道 I T33c 诊断（`--preset apple-ablation`，写第 25 节）：调参种子，WHOOP 口径与 Apple 口径的各消融（`AppleAblation`）各一对
    /// 空跑与急性注入。引擎不改；看 Apple 的感染检出差距来自哪一样测量。
    public static let appleAblation = ReplayConfiguration(
        populationSeeds: tuningSeeds,
        usersPerSeed: rf3.usersPerSeed,
        dayRange: rf3.dayRange,
        calibrationSimulations: rf3.calibrationSimulations,
        scenarios: [.null, .acute] + AppleAblation.allCases.flatMap { ablation in
            [ReplayScenario.apple(ablation, effects: .none), ReplayScenario.apple(ablation, effects: .acute)]
        },
        population: .phase7
    )

    /// 缩小版（测试用）：阶段 7 人群，1 个种子 × 8 人 × 约 2.5 年 ≈ 20 人年，校准 500 条（R-2-4 的测试预算）。
    /// 8 人里有激素避孕与晚登记的用户（`HoldoutPresetTests` 钉住），缩小版覆盖得到阶段 7 的周期成分。
    public static let smoke = ReplayConfiguration(
        populationSeeds: [20_260_923],
        usersPerSeed: 8,
        dayRange: 900...930,
        calibrationSimulations: 500,
        scenarios: [.null, .acute, .slow(.large)]
    )
}
