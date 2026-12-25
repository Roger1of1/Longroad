import AgeEngine
import ModelEngine
import Testing

/// 阶段 4 Task 2：规格 5.6 的 warmup 先验中心（睡眠 RHR 前 7 夜、VO2 max 前 3 次、步速前 4 周）裁定为「宽先验 + 消费方门控等价」。
/// 规格窗口真正保护的是「窗口内别用这个水平」。冷启动期能读到这几个 DLM 水平的只有年龄引擎：急性层与确认层读滞后稳健基线，
/// 长期层第 27 周才启用，DLM 的呼吸率水平没有下游消费方。年龄引擎「校准中」期间年龄行只显示「校准中」，状态项年数也不显示
///（`AgeLineFormatter`），所以它的解除门必须至少和 warmup 窗口一样长。数值理由（窗口末先验中心的权重）与生产路径的滤波测试在
/// `ModelEngineTests/WarmupPriorRulingTests`。
///
/// Since AgeEngine 3.7.1 (25 December 2026) an early body age is shown before the gate opens. It keeps to the same ruling: until the
/// heart-rate trend has taken in `sleepRHRWarmupNights` nights, the body age reads the plain mean of the nights instead of the trend
/// (`AgeInputsBuilder.sleepRHRObservation`), and that mean needs a warm-up window of nights itself.
@Suite("年龄引擎校准门覆盖 warmup 窗口（阶段 4 Task 2）")
struct CalibrationGateCoversWarmupTests {

    private typealias Exit = AgeParameters.Display.CalibrationExit
    private typealias Warmup = EngineParameters.FeatureModel

    /// 步速门按「有样本的周」计，规格窗口按天计。
    private static let daysPerWeek = 7

    @Test("年龄引擎校准门计数不小于对应 warmup 窗口")
    func gateCountsCoverWarmupWindows() {
        // 睡眠 RHR：DLM 水平进年龄输入（Ingestion `AgeInputsBuilder.levelObservation`），偏离 d_t 进状态项。
        #expect(Exit.scoredNights >= Warmup.sleepRHRWarmupNights, "打分夜门 \(Exit.scoredNights) < RHR 窗口 \(Warmup.sleepRHRWarmupNights)")
        // 生产上 sleepRHR 前 `zScoreMinimumCount` 夜协变量缺失、不入滤波（R-5-2 / R-6-1），门过时滤波器已更新的次数约为
        // 打分夜门 − 14（两者都按夜计）。这个数也要不小于规格窗口：现为 21 − 14 = 7，正好相等；门再降一夜就红。
        let updatesAtGate = Exit.scoredNights - EngineParameters.Covariates.zScoreMinimumCount
        #expect(updatesAtGate >= Warmup.sleepRHRWarmupNights, "门过时 RHR 滤波器约更新 \(updatesAtGate) 次")

        // The first number, before the gate: at least one warm-up window of nights.
        #expect(Exit.firstNumberScoredNights >= Warmup.sleepRHRWarmupNights)

        // VO2 max：门 ≥3 次合格估计。年龄引擎的 VO2 max 读 60 日样本均值（`AgeInputsBuilder.vo2MaxObservation`），不读 DLM；
        // 门仍不小于窗口，将来改读 DLM 也成立。
        #expect(Exit.vo2MaxSamples >= Warmup.vo2MaxWarmupCount, "VO2 max 门 \(Exit.vo2MaxSamples) < 窗口 \(Warmup.vo2MaxWarmupCount)")

        // 步速：门 = 近 8 周内 ≥4 个有样本的日历周；规格窗口 = 前 4 周（28 个日值）。按日历周计，门最早约 15 天、4 个样本就能过
        //（第 1 周末一天 + 之后三周各一天）；生产滤波器上只有 4 个周样本时先验中心的系统权重实测 ≤ 0.3%（2026-09-24 扫描，
        // 与 `WarmupPriorRulingTests` 同法），不改变裁定。
        #expect(
            Exit.walkingSpeedWeeks * Self.daysPerWeek >= Warmup.walkingSpeedWarmupDays,
            "步速门 \(Exit.walkingSpeedWeeks) 周 < 窗口 \(Warmup.walkingSpeedWarmupDays) 天"
        )
    }
}
