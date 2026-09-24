import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 4 Task 2：规格 5.6「其他特征」表的四个起步先验中心——睡眠 RHR 前 7 夜中位数、呼吸率前 14 夜中位数、
/// VO2 max 前 3 次合格估计均值、步速前 4 周均值——**裁定不实现**。引擎冷启动一律用 R-4-5 的宽先验
///（`EngineParameters.FeatureModel.fallbackPrior(for:)`；`EngineSnapshot.initial` 以 `warmup: []` 调 `FeatureModelSpecs.prior`）。
/// 理由写成会红的测试，而不是一句注释：
///
/// 1. 局部水平、δ = 1、观测方差已知的线性滤波，N 个观测后先验中心在后验水平里的权重 w_N = r / (N + r)，r = σ² / s₀²。
///    宽先验 s₀ 与观测噪声初值 σ 代入：睡眠 RHR 15 / 2.0 bpm、7 夜 → 0.25%；呼吸率 3 / 1.0 rpm、14 夜 → 0.79%；
///    VO2 max 12 / 1.2、3 次 → 0.33%；步速 0.5 / 0.08 m/s、28 天 → 0.09%。到规格窗口结束时，宽先验下的后验水平
///    已经是窗口内观测的加权平均，也就是规格想要的中心；再用窗口统计量替换中心，等于把同一批观测用两次。
/// 2. 生产滤波器不是线性的：观测方差在线学习（先验自由度 n = 1，第一条残差几乎决定早期的 S）与 Student-t 稳健权重都读
///    标准化残差，而第一条残差的大小取决于先验中心。两条只差中心的滤波器因此学到不同的 S、用不同的增益处理**同一串噪声**，
///    窗口末的水平差多出一个随噪声起伏、平均接近 0 的随机分量。所以这里不拿单条序列对闭式 w_N，而是对每个特征跑
///    `seedCount` 个种子 × 正负平移（400 条序列）的整条生产路径（`FeatureModelSpecs.spec/prior` + `FeatureFilter.step`），
///    钉两件事：
///    - **系统权重**：水平差 ÷ 中心差的噪声平均（线性滤波里就是 w_N），|均值| + 3 × 标准误 < `priorWeightCeiling`（3%，
///      规格 5.6 给 lnRMSSD 的同一把尺子「先验权重 <3%」）。实测（2026-09-24）约 0.2%（RHR 第 7 夜）、0.8%（RHR 生产路径
///      第 21 夜）、1.5%（呼吸率）、0.5%（VO2 max 连续三天）、0.3%（步速）；标准误 ≤ 0.06%，最紧的呼吸率 3 倍标准误上界
///      1.7%，离 3% 还有近一倍余量。
///    - **单条序列**：水平差不超过该序列自己的后验水平 SD（`posteriorSDCeiling` = 1）。实测最坏 0.17–0.48 个后验 SD
///     （2000 条序列的扫描里最坏 0.6）：换中心引起的差别落在滤波器自己报的不确定性之内。单条序列若按「平移量 × 3%」计，
///      2000 条序列里呼吸率 p90 3.2%、最坏 7%，VO2 max 连续三天 p99 4.3%、最坏 7.5%，RHR 第 7 夜最坏 3.7%——
///      单条序列上用 3% 这把尺子只看种子运气，所以不用。
///    把宽先验改窄（变异验证：`fallbackPrior(.sleepRHR).sd` 改成 1）时第 7 夜的系统权重升到约 44%、单条最坏约 16 个
///    后验 SD，两条都红。
/// 3. 残余差别只剩趋势块的斜率先验 SD（= 水平 SD / 56，宽先验下是规格 SD 的 2–3 倍）。长期层第 27 周（第 182 天）才启用，
///    那时斜率后验已由数据主导（`trendSlopePriorWashesOut`）。
/// 4. 规格窗口真正保护的是「窗口内别用这个水平」，由消费方门控做到；年龄引擎校准门与 warmup 窗口的常量交叉核对在
///    `AgeEngineTests/CalibrationGateCoversWarmupTests`。急性层与确认层读滞后稳健基线（`RobustBaseline`），不读 DLM；
///    DLM 的呼吸率水平没有下游消费方。
///
/// lnRMSSD 第 15 夜的经验均值替换（R-4-6，`EngineRunner`）保留，不推广到这四个特征。
@Suite("warmup 先验裁定：接受宽先验（阶段 4 Task 2）")
struct WarmupPriorRulingTests {

    private typealias P = EngineParameters.FeatureModel

    /// 规格 5.6 给 lnRMSSD 的先验权重上限「3 夜后 <3%」，这里拿来当四个特征在各自窗口末系统权重的同一把尺子。
    private static let priorWeightCeiling = 0.03
    /// 单条序列的水平差上限，以该序列自己的后验水平 SD 计（取两条滤波器里较小的那个 SD，偏严）。
    private static let posteriorSDCeiling = 1.0
    /// 每个场景的噪声种子数；每个种子正负平移各一条序列，共 400 条。系统权重的标准误实测 0.02–0.06%。
    private static let seedCount = 200

    /// 男性、无月经记录：sleepRHR 布局 trend + regression(3)，不带 Fourier 块。
    private static let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    // MARK: - 四个特征：窗口末先验中心的权重

    @Test("睡眠 RHR：先验中心平移 10 bpm，第 7 夜水平差噪声平均 < 0.3 bpm、单条 < 1 个后验 SD")
    func sleepRHRCenterWashesOutBySeventhNight() {
        let shift = 10.0
        let nights = P.sleepRHRWarmupNights
        #expect(nights == 7)
        let summary = centerShiftSummary(key: .sleepRHR, shift: shift, seed: 0x5248_0007, days: nights) { day, truth, generator in
            Night(
                row: row(day: day, sleepRHR: truth + P.observationNoiseSD(for: .sleepRHR) * generator.nextGaussian()),
                regressors: covariates(&generator)
            )
        }
        #expect(summary.systematicBound < Self.priorWeightCeiling, "第 \(nights) 夜：\(summary.report(shift: shift, unit: "bpm"))")
        #expect(summary.worstGapInPosteriorSD < Self.posteriorSDCeiling, "第 \(nights) 夜：\(summary.report(shift: shift, unit: "bpm"))")
    }

    @Test("睡眠 RHR 生产路径：前 14 夜协变量缺失不入滤波，第 21 夜（年龄校准门）水平差噪声平均 < 0.3 bpm、单条 < 1 个后验 SD")
    func sleepRHRCenterWashesOutByAgeGateOnProductionPath() {
        // sleepRHR 有回归块：前 `zScoreMinimumCount` 夜协变量缺失（R-5-2），该夜不入滤波（R-6-1），水平停在先验中心——
        // 生产上第 7 夜的水平就是先验中心本身。规格窗口的 7 次更新实际落在第 15–21 夜；年龄引擎校准门（21 个打分夜）
        // 恰好卡在第 7 次更新之后（常量交叉核对在 `CalibrationGateCoversWarmupTests`）。
        // 趋势块上「δ < 1 只会让先验衰减得更快」不成立：停更期斜率方差随折扣放大，7 次更新后的系统权重从约 0.2% 升到约 0.8%，
        // 仍在 3% 以内。
        let shift = 10.0
        let accumulation = EngineParameters.Covariates.zScoreMinimumCount
        let nights = accumulation + P.sleepRHRWarmupNights
        #expect(nights == 21)
        let summary = centerShiftSummary(key: .sleepRHR, shift: shift, seed: 0x5248_0021, days: nights) { day, truth, generator in
            let value = truth + P.observationNoiseSD(for: .sleepRHR) * generator.nextGaussian()
            let regressors = day < accumulation
                ? Regressors(values: nil, indicator: 1, phase: nil)
                : covariates(&generator)
            return Night(row: row(day: day, sleepRHR: value), regressors: regressors)
        }
        #expect(summary.systematicBound < Self.priorWeightCeiling, "第 \(nights) 夜：\(summary.report(shift: shift, unit: "bpm"))")
        #expect(summary.worstGapInPosteriorSD < Self.posteriorSDCeiling, "第 \(nights) 夜：\(summary.report(shift: shift, unit: "bpm"))")
    }

    @Test("呼吸率：先验中心平移 3 rpm，第 14 夜水平差噪声平均 < 0.09 rpm、单条 < 1 个后验 SD")
    func respiratoryRateCenterWashesOutByFourteenthNight() {
        let shift = 3.0
        let nights = P.respiratoryRateWarmupNights
        #expect(nights == 14)
        let summary = centerShiftSummary(key: .respiratoryRate, shift: shift, seed: 0x5252_0014, days: nights) { day, truth, generator in
            Night(
                row: row(day: day, respiratoryRate: truth + P.observationNoiseSD(for: .respiratoryRate) * generator.nextGaussian()),
                regressors: nil
            )
        }
        #expect(summary.systematicBound < Self.priorWeightCeiling, "第 \(nights) 夜：\(summary.report(shift: shift, unit: "rpm"))")
        #expect(summary.worstGapInPosteriorSD < Self.posteriorSDCeiling, "第 \(nights) 夜：\(summary.report(shift: shift, unit: "rpm"))")
    }

    @Test("VO2 max：先验中心平移 10，第 3 次估计后水平差噪声平均 < 0.3、单条 < 1 个后验 SD")
    func vo2MaxCenterWashesOutByThirdEstimate() {
        let shift = 10.0
        let count = P.vo2MaxWarmupCount
        #expect(count == 3)
        // VO2 max 是稀疏观测（规格 4.2：户外步行 / 跑步后才有估计）。两种间隔都要过：连续三天（最难：估计之间没有折扣放大），
        // 以及间隔 5 天、7 天。
        for estimateDays in [[0, 1, 2], [0, 5, 12]] {
            #expect(estimateDays.count == count)
            let lastDay = estimateDays[estimateDays.count - 1]
            let summary = centerShiftSummary(key: .vo2Max, shift: shift, seed: 0x5632_0003, days: lastDay + 1) { day, truth, generator in
                let value = estimateDays.contains(day)
                    ? truth + P.observationNoiseSD(for: .vo2Max) * generator.nextGaussian()
                    : nil
                return Night(row: row(day: day, vo2Max: value), regressors: nil)
            }
            let report = "估计日 \(estimateDays)：\(summary.report(shift: shift, unit: "mL/kg/min"))"
            #expect(summary.systematicBound < Self.priorWeightCeiling, "\(report)")
            #expect(summary.worstGapInPosteriorSD < Self.posteriorSDCeiling, "\(report)")
        }
    }

    @Test("步速：先验中心平移 0.3 m/s，第 28 天水平差噪声平均 < 0.009 m/s、单条 < 1 个后验 SD")
    func walkingSpeedCenterWashesOutByTwentyEighthDay() {
        let shift = 0.3
        let days = P.walkingSpeedWarmupDays
        #expect(days == 28)
        let summary = centerShiftSummary(key: .walkingSpeed, shift: shift, seed: 0x5753_0028, days: days) { day, truth, generator in
            Night(
                row: row(day: day, walkingSpeed: truth + P.observationNoiseSD(for: .walkingSpeed) * generator.nextGaussian()),
                regressors: nil
            )
        }
        #expect(summary.systematicBound < Self.priorWeightCeiling, "第 \(days) 天：\(summary.report(shift: shift, unit: "m/s"))")
        #expect(summary.worstGapInPosteriorSD < Self.posteriorSDCeiling, "第 \(days) 天：\(summary.report(shift: shift, unit: "m/s"))")
    }

    // MARK: - 趋势斜率先验

    @Test("趋势斜率先验 SD 宽 3 倍，第 182 天后验斜率相对差 < 1%")
    func trendSlopePriorWashesOut() {
        // 生产的宽先验（warmup 空）对照规格 5.6 的「前 7 夜中位数 + SD 5 bpm」先验（`prior(warmup:)` 的窗口分支）：
        // 两者中心不同、水平 SD 差 3 倍、斜率先验 SD（= 水平 SD / 56）也差 3 倍。
        let key = FeatureKey.sleepRHR
        let lastDay = EngineParameters.ColdStart.firstDayIndex(ofWeek: EngineParameters.ColdStart.longTermStartWeek)
        // 长期层第 27 周起才启用（规格 7.2、7.5），第一天的行下标 = 182。
        #expect(lastDay == 182)
        // 单条序列逐个过：相对差是两条滤波器之间的，不随斜率估计本身的噪声放大（300 个种子的扫描里最大 0.52% 与 0.34%）。
        let slopeTolerance = 0.01
        let seedCount = 50

        var worstSlope = 0.0
        var worstSlopeSD = 0.0
        for index in 0..<seedCount {
            // 真实水平 55 bpm、每 8 周 +2 bpm 的线性上升（= 长期层 MCID `LongTerm.mcid[.sleepRHR]` 的慢变），观测噪声 2 bpm。
            // 前 `zScoreMinimumCount` 夜协变量缺失、sleepRHR 不入滤波（生产路径，R-5-2 / R-6-1），之后协变量齐全。
            let slopePerDay = 2.0 / P.slopeHorizonDays
            var generator = SeededGenerator(seed: 0x534C_4F50 &+ UInt64(index))
            var nights: [Night] = []
            for day in 0...lastDay {
                let truth = 55 + slopePerDay * Double(day)
                let value = truth + P.observationNoiseSD(for: key) * generator.nextGaussian()
                let regressors = day < EngineParameters.Covariates.zScoreMinimumCount
                    ? Regressors(values: nil, indicator: 1, phase: nil)
                    : covariates(&generator)
                nights.append(Night(row: row(day: day, sleepRHR: value), regressors: regressors))
            }
            let warmup = nights.prefix(P.sleepRHRWarmupNights).compactMap(\.row.sleepRHR)
            let widePrior = FeatureModelSpecs.prior(for: key, profile: Self.profile, warmup: [])
            let specifiedPrior = FeatureModelSpecs.prior(for: key, profile: Self.profile, warmup: warmup)
            let dimension = widePrior.mean.count
            let slopeIndex = 1 * dimension + 1   // 趋势块 [水平, 斜率] 在状态首位，斜率方差是 (1, 1) 元
            if index == 0 {
                let ratio = widePrior.covariance[slopeIndex].squareRoot() / specifiedPrior.covariance[slopeIndex].squareRoot()
                #expect(abs(ratio - 3) <= 1e-12, "斜率先验 SD 之比 \(ratio)")
            }

            let wide = run(key: key, from: widePrior, nights: nights).dlm
            let specified = run(key: key, from: specifiedPrior, nights: nights).dlm
            // 长期层读 β̂ = mean[1] 与 Var(β̂) = covariance[1·dim + 1]（`LongTermChangeTest`），两者都钉。
            let slopeGap = abs(wide.mean[1] - specified.mean[1]) / abs(specified.mean[1])
            let slopeSDGap = abs(
                wide.covariance[slopeIndex].squareRoot() / specified.covariance[slopeIndex].squareRoot() - 1
            )
            worstSlope = max(worstSlope, slopeGap)
            worstSlopeSD = max(worstSlopeSD, slopeSDGap)
        }
        #expect(worstSlope < slopeTolerance, "\(seedCount) 个种子里第 \(lastDay) 天后验斜率最大相对差 \(worstSlope)")
        #expect(worstSlopeSD < slopeTolerance, "\(seedCount) 个种子里第 \(lastDay) 天斜率后验 SD 最大相对差 \(worstSlopeSD)")
    }

    // MARK: - 夹具

    /// 一天的输入：行与协变量。
    private struct Night {
        let row: FeatureRow
        let regressors: Regressors?
    }

    /// 一个场景 400 条序列的汇总。
    private struct CenterShiftSummary {
        /// 水平差 ÷ 中心差（宽 − 平移）的噪声平均：线性滤波里就是先验中心的权重 w_N。
        let meanWeight: Double
        /// `meanWeight` 的标准误（样本 SD / √序列数）。
        let standardError: Double
        /// 单条序列 |水平差| ÷ 两条滤波器较小的后验水平 SD 的最大值。
        let worstGapInPosteriorSD: Double
        let sequenceCount: Int

        /// 系统权重的 3 倍标准误上界。
        var systematicBound: Double { abs(meanWeight) + 3 * standardError }

        func report(shift: Double, unit: String) -> String {
            "\(sequenceCount) 条序列，系统权重 \(meanWeight) ± \(standardError)（折合水平差 \(systematicBound * shift) \(unit)），"
                + "单条最坏 \(worstGapInPosteriorSD) 个后验 SD"
        }
    }

    /// 同协方差、水平中心各平移 +shift 与 −shift 的两组对照：平移后的中心取作真实水平（= 规格窗口统计量会给出的「对的中心」），
    /// 未平移的是生产的宽先验中心；两条滤波器喂同一串观测，推进 `days` 天后比水平。每个种子正负平移各一条序列，
    /// 同一种子的两条序列噪声相同。
    private func centerShiftSummary(
        key: FeatureKey,
        shift: Double,
        seed: UInt64,
        days: Int,
        night: (_ day: Int, _ truth: Double, _ generator: inout SeededGenerator) -> Night
    ) -> CenterShiftSummary {
        let wide = FeatureModelSpecs.prior(for: key, profile: Self.profile, warmup: [])
        var weights: [Double] = []
        var worst = 0.0
        for index in 0..<Self.seedCount {
            for signedShift in [shift, -shift] {
                var shifted = wide
                shifted.mean[0] += signedShift
                let truth = shifted.mean[0]
                var generator = SeededGenerator(seed: seed &+ UInt64(index))
                let nights = (0..<days).map { night($0, truth, &generator) }
                let fromWide = run(key: key, from: wide, nights: nights).dlm
                let fromShifted = run(key: key, from: shifted, nights: nights).dlm
                let gap = fromWide.mean[0] - fromShifted.mean[0]
                weights.append(gap / (wide.mean[0] - shifted.mean[0]))
                let posteriorSD = min(fromWide.covariance[0], fromShifted.covariance[0]).squareRoot()
                worst = max(worst, abs(gap) / posteriorSD)
            }
        }
        let count = weights.count
        let mean = DeterministicStats.mean(weights) ?? .infinity
        let standardError = (DeterministicStats.sampleSD(weights) ?? .infinity) / Double(count).squareRoot()
        return CenterShiftSummary(
            meanWeight: mean, standardError: standardError, worstGapInPosteriorSD: worst, sequenceCount: count
        )
    }

    /// 生产的逐日推进：`FeatureFilter.step`，spec 取 `FeatureModelSpecs.spec`，CUSUM 不冻结。
    /// 用 `EngineRunner` 同款的预建 `DLMModel` 入口（与按 spec 现建逐位相同），省掉每步重建 G 与折扣因子。
    /// 布局不符（`step` 返回 nil）只记一次，不在每步 `#expect`：一个场景要推进上万步。
    private func run(key: FeatureKey, from prior: DLMState, nights: [Night]) -> FeatureFilterState {
        let model = DLMModel(spec: FeatureModelSpecs.spec(for: key, profile: Self.profile))
        var state = FeatureFilterState(dlm: prior)
        var mismatches = 0
        for night in nights {
            let step = FeatureFilter.step(
                &state, key: key, model: model, row: night.row, regressors: night.regressors, cusumFrozen: false
            )
            if step == nil { mismatches += 1 }
        }
        #expect(mismatches == 0, "\(key.rawValue) 状态布局与 spec 不符")
        return state
    }

    /// 三个回归量齐全的一夜（R-5-1）：z(strain_{t−1})、z(TST_t) 取标准正态，bedtimeShift 取 N(0, 0.5²) 小时。
    /// 观测里不含协变量效应（真实 β = 0），回归块只分走先验允许的那一点残差。
    private func covariates(_ generator: inout SeededGenerator) -> Regressors {
        let strain = generator.nextGaussian()
        let totalSleep = generator.nextGaussian()
        let bedtimeShift = 0.5 * generator.nextGaussian()
        return Regressors(values: [strain, totalSleep, bedtimeShift], indicator: 1, phase: nil)
    }

    /// 打分、非校准、无标签的一行；只填被测特征。
    private func row(
        day: Int,
        sleepRHR: Double? = nil,
        respiratoryRate: Double? = nil,
        walkingSpeed: Double? = nil,
        vo2Max: Double? = nil
    ) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID("w\(day)"),
            cycleStart: Date(timeIntervalSince1970: TimeInterval(day) * 86_400 + 15 * 3_600),
            timezoneOffset: 8 * 3_600,
            labels: [],
            lnRMSSD: nil, sleepRHR: sleepRHR, spo2: nil, skinTemp: nil,
            isCalibrating: false, isScored: true,
            totalSleepTime: nil, remTime: nil, slowWaveTime: nil,
            respiratoryRate: respiratoryRate, sleepOnset: nil, sleepEnd: nil,
            strain: nil,
            steps: nil, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: nil
        )
    }
}
