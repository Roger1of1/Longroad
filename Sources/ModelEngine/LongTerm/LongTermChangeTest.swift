import Foundation
import VitalsCore

/// 规格 7.2 长期层：每 4 周一次，用趋势块斜率的后验推 8 周（56 天）累计变化，做三道门判定。
/// 纯函数、无状态、不看日历；节奏（每 28 天，`EngineParameters.LongTerm.evaluationIntervalDays`）
/// 与「第 27 周起启用」由 EngineRunner / ColdStartGate 控制。
///
/// 数学：趋势块状态 [level, slope]，G = [[1,1],[0,1]]，h 天后的累计变化是 h·slope 的线性函数；
/// 后验 slope ~ T_n(β̂, Var(β̂))（观测方差未知、逆伽马在线估计，West & Harrison 4.6），于是
/// Δ̂ = h·β̂，SD_Δ = h·√Var(β̂)，90% CrI = Δ̂ ± t₀.₉₅(n)·SD_Δ。
/// R-3-8：`DLMState.covariance` 已是观测尺度（含 S），`Var(β̂) = covariance[1·dim + 1]` 直接可用，`scale` 不参与。
public enum LongTermChangeTest {
    private typealias P = EngineParameters.LongTerm

    /// 每 28 天调用一次（`EngineParameters.LongTerm.trendFilterKeys` 按 `LongTermTrendSettings` 的节拍，裁定 R-F3）。
    /// 用 trend block 的 slope 后验估计 56 天累计变化：Δ̂ = 56·β̂，Var = 56²·Var(β̂)。
    ///
    /// - Parameters:
    ///   - key: 特征。只有长期层对象（`EngineParameters.LongTerm.higherIsBetter` 非 nil 的六个：vo2Max、walkingSpeed、sleepRHR、
    ///     lnRMSSD（2.11.0，R-F2）、walkingHeartRate、heartRateRecovery（2.18.0，Task 18））会被评估。
    ///   - state: 该特征 DLM 的当前后验。趋势块在首位时 `mean[1]` 是 β̂，`covariance[1·dim + 1]` 是 Var(β̂)。
    ///   - spec: 该特征的 DLM 规格。`blocks.first` 必须是 `.trend`，否则返回 nil。
    ///   - sampleCount56Days: 过去 56 天窗内该特征的有效观测数（由 Task 14 计算：`FeatureFilter.observationValue` 非 nil 的行数）。
    ///     R-12-1：vo2Max 与 heartRateRecovery 要求总数 ≥ 4，n_week = max(1, n/8)；其余四个要求 n/8 ≥ 4，n_week = n/8。实数除。
    ///   - dayIndex: 当前周期序号，原样写进 `LongTermFinding.evaluatedAtDay`。
    ///   - credibleLevel: 可信区间水平。缺省为规格 7.2 的 0.90；引擎给 `trendFilterKeys` 传 `LongTermTrendSettings.credibleLevel`（R-F3）。
    ///   - magnitudeGate: 幅度门。缺省为规格 7.2 的 |Δ̂| > max(MDC95_week, MCID)；引擎给 `trendFilterKeys` 传设置里的门（R-F3）。
    /// - Returns: 三道门全过时的发现；否则 nil。返回 nil 的全部情形按检查顺序：
    ///   首块非 trend；维度不符或 df ≤ 0（状态损坏，不 precondition）；key 不在三张表里；样本门槛不过；斜率或方差非有限、方差 < 0；
    ///   CrI 含 0（闭区间）；幅度不过门（严格大于才过）。
    public static func evaluate(
        key: FeatureKey,
        state: DLMState,
        spec: DLMSpec,
        sampleCount56Days: Int,
        dayIndex: Int,
        credibleLevel: Double = EngineParameters.LongTerm.credibleLevel,
        magnitudeGate: LongTermTrendSettings.MagnitudeGate = .mdcAndMCID
    ) -> LongTermFinding? {
        // 1. 只评估趋势块在首位的特征（规格 7.2「第 5 节 DLM 加局部线性趋势状态」的慢指标）。
        guard case .trend? = spec.blocks.first else { return nil }

        // 2. 取斜率后验。趋势块布局固定 [level, slope]，slope 是状态向量第 2 个分量（下标 1）；
        //    协方差行优先扁平，(1,1) 元的下标是 1·dim + 1。维度不符即状态损坏，返回 nil。
        let dimension = spec.stateDimension
        guard dimension >= 2,
              state.mean.count == dimension,
              state.covariance.count == dimension * dimension
        else { return nil }
        return evaluate(
            key: key,
            slope: state.mean[1],
            slopeVariance: state.covariance[1 * dimension + 1],
            degreesOfFreedom: state.degreesOfFreedom,
            sampleCount56Days: sampleCount56Days,
            dayIndex: dayIndex,
            credibleLevel: credibleLevel,
            magnitudeGate: magnitudeGate
        )
    }

    /// 同上，直接给斜率后验（β̂、Var(β̂)、自由度）。回放实验室按逐日记下的专用滤波器斜率离线重评网格上的设置（裁定 R-F3）时用它，
    /// 与引擎第 8 步经 `evaluate(key:state:spec:…)` 走的是同一段判定。
    public static func evaluate(
        key: FeatureKey,
        slope: Double,
        slopeVariance: Double,
        degreesOfFreedom: Double,
        sampleCount56Days: Int,
        dayIndex: Int,
        credibleLevel: Double = EngineParameters.LongTerm.credibleLevel,
        magnitudeGate: LongTermTrendSettings.MagnitudeGate = .mdcAndMCID,
        method: LongTermInferenceMethod? = nil
    ) -> LongTermFinding? {
        guard degreesOfFreedom > 0 else { return nil }
        guard slope.isFinite, slopeVariance.isFinite, slopeVariance >= 0 else { return nil }

        // 5. 56 天累计变化及其后验 SD（线性变换：Var(h·β) = h²·Var(β)）。
        //    56 = `LongTerm.cumulativeWindowDays`（规格 7.2），Task 4 的斜率先验 SD = 水平 SD / 56 用的是同一个常量。
        let horizon = Double(P.cumulativeWindowDays)
        return evaluateChange(
            key: key, change: horizon * slope, changeSD: horizon * slopeVariance.squareRoot(), degreesOfFreedom: degreesOfFreedom,
            sampleCount56Days: sampleCount56Days, dayIndex: dayIndex, credibleLevel: credibleLevel, magnitudeGate: magnitudeGate,
            method: method, kind: nil
        )
    }

    /// 三道门的判定本体（阶段 7 Task 17 从上面拆出，数值逐位不变）：给定变化量 Δ̂ 与它的 SD、自由度。8 周变化由斜率 × 56 来；
    /// 同比（`YearOverYear`）直接给两段均值之差（`kind = .yearOverYear`）。`method` / `kind` 为 nil 时发现与 2.16.0 逐字节相同。
    public static func evaluateChange(
        key: FeatureKey,
        change cumulativeChange: Double,
        changeSD cumulativeSD: Double,
        degreesOfFreedom: Double,
        sampleCount56Days: Int,
        dayIndex: Int,
        credibleLevel: Double = EngineParameters.LongTerm.credibleLevel,
        magnitudeGate: LongTermTrendSettings.MagnitudeGate = .mdcAndMCID,
        method: LongTermInferenceMethod? = nil,
        kind: LongTermFindingKind? = nil
    ) -> LongTermFinding? {
        guard degreesOfFreedom > 0 else { return nil }

        // 3. 三张表齐全才是长期层对象：MDC95 单次（规格 15）、MCID（规格 7.2）、方向（本任务裁定）。
        guard let mdc95Single = P.mdc95Single[key],
              let mcid = P.mcid[key],
              let higherIsBetter = P.higherIsBetter(for: key)
        else { return nil }

        // 4. 样本门槛与周折算（R-12-1，按特征）。不过门就不评估，不钳制。
        guard let weeklySamples = effectiveWeeklySampleCount(key: key, sampleCount56Days: sampleCount56Days)
        else { return nil }
        guard cumulativeChange.isFinite, cumulativeSD.isFinite, cumulativeSD >= 0 else { return nil }

        // 6. 可信区间：斜率边缘后验是自由度 n_t 的 Student-t，取 0.5 + 水平 / 2 分位（规格 7.2「90% 可信区间不含 0」，90% → 0.95）。
        //    df 很小时（冷启动末期 n_t ≈ 4–10）比正态宽得多，这是刻意的。
        let quantile = DeterministicStats.studentTQuantile(0.5 + credibleLevel / 2, df: degreesOfFreedom)
        let halfWidth = quantile * cumulativeSD
        // ClosedRange 要求 lower ≤ upper；NaN 会触发前置条件崩溃，所以先保证有限且半宽非负。
        guard cumulativeChange.isFinite, halfWidth.isFinite, halfWidth >= 0 else { return nil }
        let credibleInterval = (cumulativeChange - halfWidth)...(cumulativeChange + halfWidth)
        guard !credibleInterval.contains(0) else { return nil }

        // 7. 幅度门。规格 7.2「|Δ| > max(MDC95_week, MCID)」，两个都要严格超过：
        //    SEM_single = MDC95_single / 2.77；MDC95_week = 2.77 × SEM_single / √n_week。
        //    `.mcidOnly`（R-F3 的候选）只要 |Δ̂| > MCID；`exceedsMDC` 照实记比较结果（可以为 false）。
        let semSingle = mdc95Single / P.mdcMultiplier
        let mdcWeek = P.mdcMultiplier * semSingle / weeklySamples.squareRoot()
        let magnitude = abs(cumulativeChange)
        let exceedsMDC = magnitude > mdcWeek
        let exceedsMCID = magnitude > mcid
        switch magnitudeGate {
        case .mdcAndMCID:
            guard exceedsMDC, exceedsMCID else { return nil }
        case .mcidOnly:
            guard exceedsMCID else { return nil }
        }

        // 8. 方向按 `EngineParameters.LongTerm.higherIsBetter`（规格 7.2「双向」）。
        //    CrI 不含 0 且 |Δ̂| > MCID > 0，所以 Δ̂ ≠ 0，不会有方向未定义的情形。
        let isImprovement = higherIsBetter ? cumulativeChange > 0 : cumulativeChange < 0

        return LongTermFinding(
            key: key,
            cumulativeChange: cumulativeChange,
            credibleInterval: credibleInterval,
            isImprovement: isImprovement,
            exceedsMDC: exceedsMDC,
            exceedsMCID: exceedsMCID,
            evaluatedAtDay: dayIndex,
            method: method,
            kind: kind)
    }

    /// R-12-1：按特征的样本门槛与 n_week 折算。返回 nil = 门槛不过，不评估。
    /// - vo2Max：总样本 ≥ `vo2MaxMinimumSampleCount56Days`（4），n_week = max(1, n / 8)——下限 1 保证
    ///   MDC95_week 不会高于 MDC95_single（少于一周一个样本时按「单次测量」的 MDC 判）。
    /// - heartRateRecovery（阶段 7 Task 18）：同 vo2Max，总样本 ≥ 4、n_week = max(1, n / 8)。
    /// - walkingSpeed / sleepRHR / lnRMSSD / walkingHeartRate（Task 18，同步速）：n / 8 ≥ `minimumWeeklySamples`（4，规格 7.2 原门槛），n_week = n / 8。
    ///   lnRMSSD（裁定 R-F2）与睡眠 RHR 同为 WHOOP 夜间测量、同一套标签剔除，门槛同。
    /// - 其它特征不是长期层对象，返回 nil。
    /// n / 8 按实数除（契约修订 2）。internal 是为了让测试直接钉折算值；不进公开契约。
    static func effectiveWeeklySampleCount(key: FeatureKey, sampleCount56Days: Int) -> Double? {
        let perWeek = Double(sampleCount56Days) / P.weeksInCumulativeWindow
        switch key {
        case .vo2Max:
            guard sampleCount56Days >= P.vo2MaxMinimumSampleCount56Days else { return nil }
            return max(1, perWeek)
        case .heartRateRecovery:
            // 阶段 7 Task 18：同 VO2 max 的稀疏口径（只在有锻炼的日子有值）
            guard sampleCount56Days >= EngineParameters.Cardio.heartRateRecoveryMinimumSampleCount56Days else { return nil }
            return max(1, perWeek)
        case .walkingSpeed, .sleepRHR, .lnRMSSD, .walkingHeartRate:
            guard perWeek >= Double(P.minimumWeeklySamples) else { return nil }
            return perWeek
        case .respiratoryRate, .skinTemp, .spo2,
             .steps, .standHours, .sleepOnsetShift, .totalSleepTime:
            return nil
        }
    }
}
