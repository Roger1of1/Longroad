import Foundation
import VitalsCore

/// 每日流水线（骨架「每日流水线顺序」，10 步固定）。纯函数：同一 `rows[0...t]` 与同一快照得到逐位相同的输出与新快照。
/// `advance` 只读 `rows[0...t]`，从不读 `rows.count` / `rows.indices` / t 之后的行——这是「增量 = 全量」的构造性保证；
/// 上游的 `RobustBaseline` / `SWCBand` / `CovariateBuilder` / `BehaviorTrendTest` 也只看 ≤ t 的行。
///
/// 确定性来源（全局约束）：没有 `Date()`、没有系统随机数、没有并发；`[FeatureKey: …]` 一律按 `FeatureKey.allCases`
/// 的顺序遍历，`[Int: ContextLabel]` 遍历前按键排序；唯一的随机性是 AR(1) 校准，种子取 `snapshot.seed`（R-10-2）。
/// 用户画像与校准预算也在快照里（R-14-2）：`advance` 没有 `profile` 参数，状态布局只能来自建快照时的档案。
public enum EngineRunner {

    private typealias Runner = EngineParameters.Runner

    // MARK: - 公开入口

    /// 从头重放。rows 必须下标连续（缺失周期已占位）。`calibrationSimulations` 只给测试用小预算（线上取默认 10⁴，R-2-4）。
    /// `anchor`：月经锚点（阶段 3 Task 2），存进快照，全程用同一个；nil 时相位走 dayIndex 占位。
    /// `levelFreezeCapDays`：确认层统计量连续 > 0 期间冻结 DLM 水平的上限天数（规格 7.1，控制者裁定 R4-5-1；语义见
    /// `UnivariateCUSUM.step`）。生产调用方不传，取 `EngineParameters.CUSUM.levelFreezeCapDays`（28 天，ModelEngine 2.7.0）；
    /// 别的值只给回放实验室的变体与测试。nil = 不设上限（2.6.0 的规则，逐位相同）。
    /// `longTermTrend`：长期层专用趋势滤波器所评估的键（ln rMSSD）的四个旋钮（规格 7.2，裁定 R-F3，`LongTermTrendSettings`）。
    /// 生产调用方不传，取 `.production`；别的值只给回放实验室的网格与测试。`.rulingF2` 与 2.11.0 逐位相同。
    /// `tuning`：急性层 A3 的变体（阶段 7 Task 10，`AcuteTuning`）。生产调用方不传，取 `.production`；别的值只给回放实验室的预注册网格与测试。
    /// `cycle`：月经周期模型（阶段 7 Task 12），存进快照；锚定相位规则下的相位来源（旧规则读 `anchor`，见 `MenstrualTuning.PhaseRule`）。
    /// `menstrual`：月经处理（相位规则、Fourier 形式、黄体期扣法）；生产调用方不传，取 `.production`；别的值只给回放实验室的 V 表网格与测试。
    /// `longTermInference`：长期层推断（阶段 7 Task 17，`LongTermInferenceSettings`）；生产调用方不传，取 `.production`（现行 DLM 后验、
    /// 不做同比，与 2.16.0 逐位相同）；别的值只给回放实验室的 AC 表与测试。
    public static func replay(
        rows: [FeatureRow],
        profile: UserProfile,
        seed: UInt64,
        calibrationSimulations: Int = EngineParameters.CUSUM.calibrationSimulations,
        anchor: MenstrualAnchor? = nil,
        cycle: CycleModel? = nil,
        levelFreezeCapDays: Int? = EngineParameters.CUSUM.levelFreezeCapDays,
        longTermTrend: LongTermTrendSettings = .production,
        tuning: AcuteTuning = .production,
        menstrual: MenstrualTuning = .production,
        longTermInference: LongTermInferenceSettings = .production
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        var memo = CalibrationMemo()
        return replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: calibrationSimulations, anchor: anchor, cycle: cycle,
            memo: &memo, levelFreezeCapDays: levelFreezeCapDays, longTermTrend: longTermTrend, tuning: tuning, menstrual: menstrual,
            longTermInference: longTermInference
        )
    }

    /// 同上，AR(1) 校准经 `memo` 记忆化（`CalibrationMemo`）：历史不变的重放里，每次旧校准的 φ 与上次逐位相同，直接取回结果，
    /// 不再生成约 481 万个正态数。结果（快照与逐日输出）与不带备忘的重放逐位相同；`memo` 不进快照，由调用方另存。
    public static func replay(
        rows: [FeatureRow],
        profile: UserProfile,
        seed: UInt64,
        calibrationSimulations: Int = EngineParameters.CUSUM.calibrationSimulations,
        anchor: MenstrualAnchor? = nil,
        cycle: CycleModel? = nil,
        memo: inout CalibrationMemo,
        levelFreezeCapDays: Int? = EngineParameters.CUSUM.levelFreezeCapDays,
        longTermTrend: LongTermTrendSettings = .production,
        tuning: AcuteTuning = .production,
        menstrual: MenstrualTuning = .production,
        longTermInference: LongTermInferenceSettings = .production
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        let result = replay(
            rows: rows, profile: profile, seed: seed, calibrationSimulations: calibrationSimulations, anchor: anchor, cycle: cycle,
            memo: &memo, capturingAt: [], levelFreezeCapDays: levelFreezeCapDays, longTermTrend: longTermTrend, tuning: tuning,
            menstrual: menstrual, longTermInference: longTermInference
        )
        return (snapshot: result.snapshot, outputs: result.outputs)
    }

    /// The same replay, also handing out the snapshot after each index in `indices` with `0 ≤ i < rows.count − 1` (the
    /// checkpoints `EngineService` keeps, Ingestion's `EngineCheckpointPolicy`). One run context serves the whole loop
    /// (31 October 2026): the replay used to stop at the first such index and advance each later day with a context of its own
    /// (`EngineRunnerDriver`), recomputing the run's caches there. The snapshots and outputs are those of the plain replay, bit for
    /// bit: the context only memoizes pure functions of the rows and the profile (`EngineRunContext`).
    public static func replay(
        rows: [FeatureRow],
        profile: UserProfile,
        seed: UInt64,
        calibrationSimulations: Int = EngineParameters.CUSUM.calibrationSimulations,
        anchor: MenstrualAnchor? = nil,
        cycle: CycleModel? = nil,
        memo: inout CalibrationMemo,
        capturingAt indices: Set<Int>,
        levelFreezeCapDays: Int? = EngineParameters.CUSUM.levelFreezeCapDays,
        longTermTrend: LongTermTrendSettings = .production,
        tuning: AcuteTuning = .production,
        menstrual: MenstrualTuning = .production,
        longTermInference: LongTermInferenceSettings = .production
    ) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput], checkpoints: [Int: EngineSnapshot]) {
        var snapshot = EngineSnapshot.initial(
            profile: profile, seed: seed, calibrationSimulations: calibrationSimulations, anchor: anchor, cycleModel: cycle
        )
        // 运行内复用的派生量与缓存（不进快照）：整段重放只建一次；δ_level 选定或冷启动重置后由第 6 步就地重建模型。
        var context = EngineRunContext(
            profile: snapshot.profile, discountSelection: snapshot.discountSelection,
            longTermTrendDiscount: longTermTrend.trendDiscount, baselineReach: tuning.baselineReach, fourier: menstrual.fourierForm
        )
        var outputs: [DailyEngineOutput] = []
        outputs.reserveCapacity(rows.count)
        var checkpoints: [Int: EngineSnapshot] = [:]
        for t in rows.indices {
            outputs.append(advance(
                &snapshot, rows: rows, at: t, context: &context, memo: &memo, levelFreezeCapDays: levelFreezeCapDays,
                longTermTrend: longTermTrend, tuning: tuning, menstrual: menstrual, longTermInference: longTermInference
            ))
            if t < rows.count - 1, indices.contains(t) {
                checkpoints[t] = snapshot
            }
        }
        return (snapshot: snapshot, outputs: outputs, checkpoints: checkpoints)
    }

    /// 增量：在快照上推进一天。与 replay 的对应天逐位相同。档案取 `snapshot.profile`（R-14-2）。
    /// `rows[t]` 越界是编程错误（数组下标 trap，R-3-7 同一处理）。
    /// `levelFreezeCapDays`、`longTermTrend`、`tuning`、`menstrual` 与 `longTermInference` 同 `replay`：同一条快照逐日推进时必须始终传同一个值
    ///（增量 = 全量只在同一设置下成立）。
    public static func advance(
        _ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int,
        levelFreezeCapDays: Int? = EngineParameters.CUSUM.levelFreezeCapDays,
        longTermTrend: LongTermTrendSettings = .production,
        tuning: AcuteTuning = .production,
        menstrual: MenstrualTuning = .production,
        longTermInference: LongTermInferenceSettings = .production
    ) -> DailyEngineOutput {
        var memo = CalibrationMemo()
        return advance(
            &snapshot, rows: rows, at: t, memo: &memo, levelFreezeCapDays: levelFreezeCapDays, longTermTrend: longTermTrend,
            tuning: tuning, menstrual: menstrual, longTermInference: longTermInference
        )
    }

    /// 同上，AR(1) 校准经 `memo` 记忆化（见带 `memo` 的 `replay`）。结果与不带备忘的 `advance` 逐位相同。
    public static func advance(
        _ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int, memo: inout CalibrationMemo,
        levelFreezeCapDays: Int? = EngineParameters.CUSUM.levelFreezeCapDays,
        longTermTrend: LongTermTrendSettings = .production,
        tuning: AcuteTuning = .production,
        menstrual: MenstrualTuning = .production,
        longTermInference: LongTermInferenceSettings = .production
    ) -> DailyEngineOutput {
        var context = EngineRunContext(
            profile: snapshot.profile, discountSelection: snapshot.discountSelection,
            longTermTrendDiscount: longTermTrend.trendDiscount, baselineReach: tuning.baselineReach, fourier: menstrual.fourierForm
        )
        return advance(
            &snapshot, rows: rows, at: t, context: &context, memo: &memo, levelFreezeCapDays: levelFreezeCapDays,
            longTermTrend: longTermTrend, tuning: tuning, menstrual: menstrual, longTermInference: longTermInference
        )
    }

    // MARK: - 流水线本体

    /// 一天的流水线。`context` 是运行内复用、不进快照的派生量与缓存（`EngineRunContext`），必须按 `snapshot.profile`
    /// 与同一份 `rows` 建（专用趋势滤波器的折扣取 `longTermTrend.trendDiscount`）；`memo` 是跨运行的校准备忘；
    /// `levelFreezeCapDays`、`longTermTrend` 见 `replay`。
    static func advance(
        _ snapshot: inout EngineSnapshot,
        rows: [FeatureRow],
        at t: Int,
        context: inout EngineRunContext,
        memo: inout CalibrationMemo,
        levelFreezeCapDays: Int?,
        longTermTrend: LongTermTrendSettings = .production,
        tuning: AcuteTuning = .production,
        menstrual: MenstrualTuning = .production,
        longTermInference: LongTermInferenceSettings = .production
    ) -> DailyEngineOutput {
        let row = rows[t]
        let profile = snapshot.profile
        // The Apple acute-gap candidates' parts (Stage A, lab only): on a WHOOP-format profile, or in production, every part is off.
        let apple = tuning.apple.applying(to: profile)
        // 月经处理（阶段 7 Task 12）：扣偏移的处理按当夜估的偏移（`PhaseOffsets.estimate`，只读 rows[0...t−7] 与不晚于那一夜的起点）。
        let offsetCycle = cycleForOffsets(snapshot, menstrual: menstrual)
        let baselineOptions = Self.baselineOptions(profile: profile, menstrual: menstrual, cycle: offsetCycle, rows: rows, at: t)
        var degradations: [Degradation] = []

        // 第 0 步：连续性、连续缺失重置、硬件更换、首个打分日。
        // 重置看主通道滤波器**到 t−1 为止**的连续缺失；缺失期间每天命中，重置是幂等的，照做不误。
        // 降级只在跨过阈值的那一天记一次（15 天 → detectors、61 天 → coldStart）：门控键的连续缺失每次 advance 恰好 +1，
        // 所以转换日唯一；缺失 90 天回来是两条 reset 事件，不是 76 条。
        if t != snapshot.lastDayIndex + 1 {
            degradations.append(.dayIndexGap(expected: snapshot.lastDayIndex + 1, actual: t))
        }
        let missingBefore = snapshot.filters[Runner.gateFeatureKey]?.consecutiveMissing ?? 0
        switch ColdStartGate.resetKind(consecutiveMissingDays: missingBefore) {
        case .none:
            break
        case .detectors:
            snapshot.resetDetectors()
            if missingBefore == EngineParameters.ColdStart.detectorResetMissingDays + 1 {
                degradations.append(.reset(.detectors, consecutiveMissingDays: missingBefore))
            }
        case .coldStart:
            snapshot.resetColdStart()
            if missingBefore == EngineParameters.ColdStart.coldStartResetMissingDays + 1 {
                degradations.append(.reset(.coldStart, consecutiveMissingDays: missingBefore))
            }
        }
        // WHOOP 硬件更换（规格 5.7，阶段 4 Task 4）：设置里登记的更换日期之后的第一行。五个 WHOOP 生理特征水平过程噪声 ×10
        // 持续 14 天、急性检测器与 SWC 带重置（`EngineSnapshot.applyHardwareChange`）；滞后基线与 SWC 带的下界不在这里，
        // 它们每天从 rows 自己找（`HardwareChangeFloor`）。放在连续缺失重置之后：两者同日发生时都照做，互不抵消。
        if row.hardwareChanged {
            snapshot.applyHardwareChange(at: t)
            degradations.append(.hardwareChange)
        }
        if snapshot.firstScoredDay == nil, row.isScored {
            snapshot.firstScoredDay = t
        }

        // 第 1 步：冷启动门控（规格 7.5 / 14；R-1-10）。计数是到 t−1 为止的：今天是否打分在第 6 步才入模。
        let scoredNightsBefore = snapshot.filters[Runner.gateFeatureKey]?.scoredNightCount ?? 0
        let daysSinceFirstScored = snapshot.firstScoredDay.map { t - $0 } ?? 0
        let active = ColdStartGate.activeLayers(
            scoredNights: scoredNightsBefore, daysSinceFirstScored: daysSinceFirstScored
        )

        // 第 2 步：协变量（规格 5.3）。统计量未建立由 FeatureFilter 自己降为 .none（R-6-1）；已建立而当夜缺列由 FeatureFilter
        // 对缺列做高斯边缘化（阶段 7 Task 14，裁定 R-P7-23）。这里只记降级。
        // 相位：旧规则下快照里有月经锚点就用锚点，否则 dayIndex 占位（阶段 3 Task 2；旋转 Fourier 不读它）；锚定规则下取周期模型的
        // 相位角，未知 / 门控 / 没有模型为 nil（阶段 7 Task 12，R-P7-20）。
        let regressors: Regressors
        switch menstrual.phaseRule {
        case .legacyModulo:
            regressors = CovariateBuilder.regressors(rows: rows, at: t, profile: profile, anchor: snapshot.anchor)
        case .anchoredCycle:
            regressors = CovariateBuilder.regressors(rows: rows, at: t, profile: profile, cycle: snapshot.cycleModel)
            degradations += cycleDegradations(snapshot, row: row)
        }
        if !regressors.isEstablished {
            degradations.append(.regressorsMissing)
        } else if regressors.isMarginalized {
            degradations.append(.regressorsMarginalized)
        }

        // 第 3 步：滞后稳健基线（规格 7.1）。事后改标以 labelOverrides 叠加（R-8-4）。基线不是层，冷启动期也算。
        // 档案选项（阶段 3 Task 2）：女性皮温 z 分母下限 0.3 °C、女性且有经期记录时黄体期分层窗；男性等于 2.0.0。
        // 校准夜（!isDetectorEligible）不进窗，当夜也不给 z（规格 5.7）。
        // 阶段 7 Task 10：刻度来源、逐通道下限与辅助通道取 `tuning`（`.production` = 2.11.0 的 15 夜 MAD，走原路径）。
        let baseline = RobustBaseline.assess(
            rows: rows, at: t, labelOverrides: snapshot.relabels, options: baselineOptions,
            scale: baselineScale(snapshot, tuning: tuning)
        )
        if baseline == nil {
            degradations.append(.baselineInsufficient)
        }

        // 第 4–5 步：急性规则与确认层（`stepAcute`; engines review E9, 8 November 2026: moved out of this function unchanged).
        let acute = stepAcute(
            &snapshot, rows: rows, at: t, baseline: baseline, active: active, apple: apple, context: &context,
            degradations: &degradations, levelFreezeCapDays: levelFreezeCapDays, tuning: tuning, menstrual: menstrual
        )
        let acuteStep = acute.step
        let todayRow = acute.todayRow
        let labels = todayRow.labels
        let cusumStatistic = acute.cusumStatistic
        let cusumIsRed = acute.cusumIsRed
        let cusumGateWithheld = acute.cusumGateWithheld
        let cusumThreshold = acute.cusumThreshold
        let cusumFrozen = acute.cusumFrozen

        // 第 6 步：各特征 DLM（规格 5.1 / 5.2）。冻结信号先于 DLM 生效；对 11 个键传同一个 cusumFrozen，
        // 键的区分在 FeatureFilter.mask 里（R-6-1）。遍历按 FeatureKey.allCases 固定顺序，结果只写字典值。
        // 主滤波器按各键当前的 δ_level 建模型（2.6.0）：选定日的次日、冷启动重置当天在这里就地重建。
        context.synchronize(with: snapshot.discountSelection)
        var features: [FeatureKey: FeatureDailyOutput] = [:]
        // 同一天里 df 相同的特征共用一次 t 分位数（二分反解约 0.2 ms；天天有观测的特征 n_t 序列完全相同）。
        // 只按精确 df 查表、不遍历，结果与逐个计算逐位相同。
        // Since 31 October 2026 the table lives for the whole run (`EngineRunContext.takeLevelQuantiles()`): every filter with
        // the same variance discount walks the same n_t sequence, only shifted in time, so a two-year replay asked for about
        // 6,000 quantiles of about 600 distinct df (docs/research/2026-10-31-two-year-performance.md). Same lookup, same values.
        var quantileByDF = context.takeLevelQuantiles()
        // 缺观测降级（策略只在引擎一处）：未打分或占位行记一条 night.unscored；打分夜只对夜间五键
        //（`Runner.missingDegradationKeys`）记 <key>.missing。白天字段与 vo2Max 的缺失是数据，不是降级。
        if !row.isScored {
            degradations.append(.unscoredNight)
        }
        for key in FeatureKey.allCases {
            if row.isScored, Runner.missingDegradationKeys.contains(key),
               FeatureFilter.observationValue(key: key, row: todayRow) == nil {
                degradations.append(.missing(key))
            }
            guard var state = snapshot.filters[key] else {
                degradations.append(.layoutMismatch(key))
                continue
            }
            if key == .lnRMSSD {
                replaceLnRMSSDPriorMeanIfDue(
                    &state, rows: rows, at: t, todayRow: todayRow, relabels: snapshot.relabels, profile: profile
                )
            }
            guard let step = FeatureFilter.step(
                &state, key: key, model: context.model(for: key), row: todayRow, regressors: regressors,
                cusumFrozen: cusumFrozen, nightSource: profile.nightSource
            ) else {
                degradations.append(.layoutMismatch(key))
                continue
            }
            // R-2-2：非有限不写回状态（回退到步前）、本日无该特征输出、绝不传播。2.9.0 起协方差不正定同样处理（规格 12）；
            // 连续被拒到兜底天数，回退到至少一周前的健康状态或重新初始化（`recoverIfCorrupted`，规格 12「模型状态损坏」）。
            let finite = finiteOutput(step: step, state: state, quantileByDF: &quantileByDF)
            guard let output = finite, isAdmissible(state) else {
                degradations.append(finite == nil ? .nonFinite(key) : .notPositiveDefinite(key))
                if let recovery = recoverIfCorrupted(&snapshot, key: key, at: t, model: context.model(for: key)) {
                    degradations.append(recovery)
                }
                continue
            }
            snapshot.filters[key] = state
            features[key] = output
            snapshot.discountSelection.recordMain(step.logPredictiveDensity, for: key)
            recordAcceptedStep(&snapshot, key: key, at: t)
        }
        // 第 6a 步：长期层专用趋势滤波器（裁定 R-F2，ModelEngine 2.11.0）。与主滤波器同一行、同一协变量、同一冻结信号、
        // 同一 `FeatureFilter.step`；不产生日常输出，只供第 8 步。放在主滤波器之后：主滤波器的输出与状态不读它，逐位不变。
        stepLongTermTrends(
            &snapshot, rows: rows, at: t, todayRow: todayRow, regressors: regressors, cusumFrozen: cusumFrozen,
            context: context, quantileByDF: &quantileByDF, degradations: &degradations
        )
        // 规格 12：重新初始化为先验、还在「校准中」的特征（输出照出、带上名单；第 8 步长期层跳过它们）。
        let recalibrating = recalibratingFeatures(&snapshot, at: t)
        // 第 6b 步：δ_level 重选（规格 5.1 / 14，ModelEngine 2.6.0）。收集期里影子与主滤波器同输入步进；首个打分日 + 84 天那天判定，
        // 选中的影子整体换入主滤波器（当天输出仍是 0.97 的，次日起按选定 δ）。
        stepShadows(
            &snapshot, rows: rows, at: t, todayRow: todayRow, regressors: regressors, cusumFrozen: cusumFrozen,
            context: context, quantileByDF: &quantileByDF
        )
        context.keepLevelQuantiles(quantileByDF)
        let discountReselection = reselectIfDue(&snapshot, at: t)

        // 第 7 步：SWC 带（规格 5.5）。7 日均值含当夜，所以判定夜的临时 EXOGENOUS 也要进 overrides[t]；未激活不调 step。
        // 校准夜由 SWCBand 自己按 isDetectorEligible 剔除（建立窗、重算窗、7 日均值、Kiviniemi 都不看它）。
        // 7 日均值与 Kiviniemi 日级触发原样进输出（规格 5.5 的日级触发第一次有出口）；未激活为 nil / false。
        // 持续带位置（坡度档滞回，阶段 7 Task 16，ModelEngine 2.13.0）在同一步里用同一组中心、半宽与 7 日均值推进，状态在
        // `snapshot.swc.sustained`；未激活不推进、输出 `.unavailable`。它只进输出（档位读它），别的层都不读。
        var band = BandPosition.unavailable
        var sustainedBand = BandPosition.unavailable
        var swcRolling7Mean: Double?
        var kiviniemiTrigger = false
        if active.swcBand {
            let overrides = swcOverrides(relabels: snapshot.relabels, at: t, verdict: acuteStep.verdict)
            let swcStep = SWCBand.step(&snapshot.swc, rows: rows, at: t, labelOverrides: overrides)
            band = swcStep.position
            sustainedBand = swcStep.sustainedPosition
            swcRolling7Mean = swcStep.rolling7Mean
            kiviniemiTrigger = swcStep.kiviniemiDailyTrigger
        }

        // 第 8 步：长期层（规格 7.2，每 28 天；R-12-1；2.11.0 起含 ln rMSSD，裁定 R-F2；ln rMSSD 的节拍、可信水平与幅度门取
        // `LongTermTrendSettings`，生产保留 R-F2 的值，裁定 R-F3）。
        // sampleCount56Days = 56 天窗内按有效标签 observationValue 非 nil 的行数（`longTermSampleCount`）。
        var longTermFindings: [LongTermFinding] = []
        let longTermDue = snapshot.lastLongTermEvalDay
            .map { t - $0 >= EngineParameters.LongTerm.evaluationIntervalDays } ?? true
        // 专用趋势滤波器的键（ln rMSSD）在整体评估日之外，距上次整体评估的天数是它节拍的整数倍时加评（`LongTermTrendSettings`）；
        // 相位跟着整体评估走，不另存状态。节拍 28（2.11.0）时只在整体评估日评，与 2.11.0 逐位相同。
        let interimDue = !longTermDue
            && (snapshot.lastLongTermEvalDay.map { longTermTrend.isEvaluationDay(daysSinceLayerEvaluation: t - $0) } ?? false)
        if active.longTerm, longTermDue || interimDue {
            // WHOOP 硬件更换后不另设静默期（2.6.0 撤掉 Task 4 的 70 天补丁）：×10 只加在水平那一格（R4-4-1），趋势斜率不吸收设备阶跃，
            // +8 / +12 / −8 bpm 的阶跃在更换后 120 天内不被报成 8 周累计变化（−12 bpm 在真实量级噪声下处于 MCID 边缘，见 2.6.0 版本说明与
            // `HardwareChangeEngineTests`）。重新初始化后「校准中」的键不评估（2.9.0，规格 12）：8 周窗要整个落在重新初始化之后，
            // 窗内样本数（MDC 的依据）才是这份状态真正见过的。
            // ln rMSSD（裁定 R-F2）从长期层专用趋势滤波器评估：它的日常 DLM 是局部水平，没有斜率；专用滤波器重新初始化后的「校准中」
            // 按它自己的记录判（与主滤波器互不牵连）。
            // 妊娠 / 哺乳 / 产后门控（R-P7-18）：睡眠 RHR 与 ln rMSSD 的长期层不评估（孕期 RHR 渐进升高不是「变差」）。
            let pregnancyGated = menstrual.phaseRule == .anchoredCycle
                && (snapshot.cycleModel?.isPregnancyRelatedGate(at: CycleModel.nightDate(of: row)) ?? false)
            // 阶段 7 Task 17：C1 / C2 与同比要逐行的协变量（与第 2 步同一个构建器、同一条相位规则；当夜直接用第 2 步的）。
            func regressorsAt(_ s: Int) -> Regressors {
                if s == t { return regressors }
                switch menstrual.phaseRule {
                case .legacyModulo:
                    return CovariateBuilder.regressors(rows: rows, at: s, profile: profile, anchor: snapshot.anchor)
                case .anchoredCycle:
                    return CovariateBuilder.regressors(rows: rows, at: s, profile: profile, cycle: snapshot.cycleModel)
                }
            }
            let yearOverYearDue = longTermInference.yearOverYear && longTermDue
                && daysSinceFirstScored >= EngineParameters.LongTermInference.yearOverYearStartDays
                && !yearOverYearBlocked(rows: rows, at: t, snapshot: snapshot, menstrual: menstrual)
            for key in Runner.longTermKeys {
                if pregnancyGated, key == .sleepRHR || key == .lnRMSSD { continue }
                let state: DLMState
                let spec: DLMSpec
                let credibleLevel: Double
                let magnitudeGate: LongTermTrendSettings.MagnitudeGate
                if EngineParameters.LongTerm.trendFilterKeys.contains(key) {
                    guard let trend = snapshot.longTermTrends[key], !trend.stateGuard.isRecalibrating(at: t) else { continue }
                    state = trend.filter.dlm
                    spec = context.longTermTrendModel(for: key).spec
                    credibleLevel = longTermTrend.credibleLevel
                    magnitudeGate = longTermTrend.magnitudeGate
                } else {
                    // 加评日只评专用滤波器的键；另三个特征照规格 7.2：每 28 天、90% 可信区间、|Δ̂| > max(MDC95_week, MCID)。
                    guard longTermDue else { continue }
                    guard !(recalibrating?.contains(key) ?? false), let filter = snapshot.filters[key] else { continue }
                    state = filter.dlm
                    spec = context.model(for: key).spec
                    credibleLevel = EngineParameters.LongTerm.credibleLevel
                    magnitudeGate = .mdcAndMCID
                }
                func adjusted(_ days: ClosedRange<Int>) -> [AdjustedResidualSeries.Point] {
                    AdjustedResidualSeries.points(
                        key: key, rows: rows, days: days, evaluationDay: t, todayRow: todayRow, relabels: snapshot.relabels,
                        state: state, spec: spec, regressorsAt: regressorsAt
                    )
                }
                let window = (t - (EngineParameters.LongTerm.cumulativeWindowDays - 1))...t
                let finding: LongTermFinding?
                switch longTermInference.method {
                case .dlmPosterior:
                    finding = LongTermChangeTest.evaluate(
                        key: key,
                        state: state,
                        spec: spec,
                        sampleCount56Days: longTermSampleCount(
                            key: key, rows: rows, at: t, todayRow: todayRow, relabels: snapshot.relabels
                        ),
                        dayIndex: t,
                        credibleLevel: credibleLevel,
                        magnitudeGate: magnitudeGate
                    )
                case .hacOLS, .ar1GLS:
                    // 阶段 7 Task 17：56 天调整后序列的 HAC OLS / AR(1) GLS 斜率；样本门按入滤波的夜数（计划 T17「56 天内 ≥ 32 个」）。
                    let points = adjusted(window)
                    let estimate: (slope: Double, variance: Double, df: Double)?
                    if longTermInference.method == .hacOLS {
                        estimate = HACSlope.estimate(points).map { ($0.slope, $0.variance, $0.degreesOfFreedom) }
                    } else {
                        estimate = AR1GLSSlope.estimate(points).map { ($0.slope, $0.variance, $0.degreesOfFreedom) }
                    }
                    finding = estimate.flatMap { estimate in
                        LongTermChangeTest.evaluate(
                            key: key, slope: estimate.slope, slopeVariance: estimate.variance, degreesOfFreedom: estimate.df,
                            sampleCount56Days: points.count, dayIndex: t, credibleLevel: credibleLevel, magnitudeGate: magnitudeGate,
                            method: longTermInference.method
                        )
                    }
                }
                if let finding {
                    longTermFindings.append(finding)
                }
                // 同比（阶段 7 Task 17）：整体评估日、首个打分日 + 365 + 56 天起；两段用同一个评估日状态调整。
                if yearOverYearDue {
                    let lag = EngineParameters.LongTermInference.yearOverYearLagDays
                    let recent = adjusted(window)
                    let past = adjusted((window.lowerBound - lag)...(window.upperBound - lag))
                    if let estimate = YearOverYear.estimate(recent: recent, past: past),
                       let yearOverYear = LongTermChangeTest.evaluateChange(
                           key: key, change: estimate.difference, changeSD: estimate.variance.squareRoot(),
                           degreesOfFreedom: estimate.degreesOfFreedom, sampleCount56Days: recent.count, dayIndex: t,
                           credibleLevel: credibleLevel, magnitudeGate: magnitudeGate, method: longTermInference.method,
                           kind: .yearOverYear
                       ) {
                        longTermFindings.append(yearOverYear)
                    }
                }
            }
            if longTermDue {
                snapshot.lastLongTermEvalDay = t
            }
        }

        // 第 9 步：行为层（规格 7.3，每周；R-13-1）。周序号按起床日（R-1-1 规则 4，白天特征的日历锚点）的 ISO 周；
        // 新周第一天评估 rows[0..<t]（已经收整的周；第 t 行自己那个白天尚未发生）。红色后 14 天内屏蔽，但屏蔽周也推进周序号。
        var behaviorFindings: [BehaviorFinding] = []
        let calendar = Calendar.deterministic(offset: row.timezoneOffset)
        if active.behavior,
           let weekIndex = BehaviorTrendTest.isoWeekIndex(
               of: BehaviorTrendTest.calendarAnchor(for: .steps, row: row, calendar: calendar), calendar: calendar
           ),
           weekIndex != snapshot.lastBehaviorEvalWeek {
            snapshot.lastBehaviorEvalWeek = weekIndex
            let suppressed = snapshot.acute.lastRedDay
                .map { t - $0 <= EngineParameters.Behavior.suppressionAfterRedDays } ?? false
            if !suppressed {
                // steps 与睡眠中点都不受标签影响（observationValue 只对 lnRMSSD / sleepRHR 看标签），直接传原始行。
                // 只分组 evaluate 用得到的最近 windowWeeks 个合格周（与分组整段 rows[0..<t] 后取最近几周逐位相同）。
                if let stepsFinding = BehaviorTrendTest.evaluate(
                    key: .steps,
                    weekly: BehaviorTrendTest.latestWeeklyStatistics(
                        rows: rows, before: t, channel: .mean(.steps), calendar: calendar, anchors: &context.stepsAnchors
                    ),
                    practicalThreshold: EngineParameters.Behavior.stepsPracticalThreshold
                ) {
                    behaviorFindings.append(stepsFinding)
                }
                // 睡眠中点 SD 通道以 .sleepOnsetShift 作 key（R-13-1）。
                if let midpointFinding = BehaviorTrendTest.evaluate(
                    key: .sleepOnsetShift,
                    weekly: BehaviorTrendTest.latestWeeklyStatistics(
                        rows: rows, before: t, channel: .sleepMidpointSD, calendar: calendar, anchors: &context.sleepMidpointAnchors
                    ),
                    practicalThreshold: EngineParameters.Behavior.sleepMidpointSDPracticalThreshold
                ) {
                    behaviorFindings.append(midpointFinding)
                }
            }
        }

        // 第 10 步：校准（今天已计入 scoredNightCount 后）与汇总。校准残差只算 RHR 通道（BaselineOptions.channels）。
        calibrateIfDue(
            &snapshot, rows: rows, at: t, todayLabels: labels,
            options: { s in
                (s == t ? baselineOptions : Self.baselineOptions(profile: profile, menstrual: menstrual, cycle: offsetCycle, rows: rows, at: s))
                    .restricted(to: [.sleepRHR])
            },
            excludedLabels: menstrual.handling.calibrationExcludedLabels,
            context: &context, memo: &memo, tuning: tuning
        )
        snapshot.lastDayIndex = t
        snapshot.lastCycleID = row.cycleID

        return DailyEngineOutput(
            cycleID: row.cycleID,
            dayIndex: t,
            activeLayers: active,
            labels: labels,
            features: features,
            baselineZ: baseline?.z ?? [:],
            acute: acuteStep.verdict,
            acuteIsYellow: acuteStep.isYellow,
            cusumStatistic: cusumStatistic,
            cusumIsRed: cusumIsRed,
            cusumGateWithheld: cusumGateWithheld,
            cusumThreshold: cusumThreshold,
            band: band,
            sustainedBand: sustainedBand,
            swcRolling7Mean: swcRolling7Mean,
            kiviniemiTrigger: kiviniemiTrigger,
            longTermFindings: longTermFindings,
            behaviorFindings: behaviorFindings,
            degradations: degradations,
            discountReselection: discountReselection,
            recalibratingFeatures: recalibrating,
            baselineAuxiliaryZ: baseline?.auxiliaryZ[.daytimeRestingHeartRate].map { [.daytimeRestingHeartRate: $0] }
        )
    }

    // MARK: - 第 4–5 步：急性层

    /// What steps 4 and 5 hand the rest of the day.
    private struct AcuteDayResult {
        /// The acute rules' output (or the inactive default).
        let step: AcuteStepOutput
        /// The night's row with its effective labels: row labels ∪ t's provisional EXOGENOUS (an R1 night) ∪ `relabels[t]`.
        let todayRow: FeatureRow
        let cusumStatistic: Double
        let cusumIsRed: Bool
        let cusumGateWithheld: Bool
        let cusumThreshold: Double?
        let cusumFrozen: Bool
    }

    /// Steps 4 and 5 of `advance`: the acute rules R0–R4 and the gate memories, the relabels and the night's effective labels, the
    /// confirmation layer's CUSUM and its gate, with the lab's hooks (the Apple acute-gap parts, the R1 feed, the gate variants) and
    /// the Qn clean window's activity record. Moved out of `advance` as it was, the same statements in the same order (engines
    /// review E9, 8 November 2026), so every output and fingerprint is unchanged. `degradations` gets the secondary gate's
    /// "unassessable" entry where `advance` used to append it.
    private static func stepAcute(
        _ snapshot: inout EngineSnapshot,
        rows: [FeatureRow],
        at t: Int,
        baseline: BaselineAssessment?,
        active: ActiveLayers,
        apple: AppleAcuteParts,
        context: inout EngineRunContext,
        degradations: inout [Degradation],
        levelFreezeCapDays: Int?,
        tuning: AcuteTuning,
        menstrual: MenstrualTuning
    ) -> AcuteDayResult {
        let row = rows[t]
        // 第 4 步：急性规则 R0–R4（规格 7.1）。未激活不调 step（R-9-5 同理），输出默认值、状态不推进。
        // 校准夜给状态机看四个清晨字段置 nil 的副本（`detectorRow`，规格 5.7：状态机看到「缺观测」，R2 的连续夜计数断开、
        // R1b 无法确认前夜）；前一夜同样处理，R1 的睡眠结构比较不拿校准夜的 SpO2 当证据。基线的 z 已在第 3 步为空。
        // 阶段 7 Task 10：R1 的待定夜在这一步被确认或作废，补喂要知道步前待定的是不是昨夜。
        let pendingExogenousBefore = snapshot.acute.pendingExogenous
        let acuteStep: AcuteStepOutput
        if active.acuteRules {
            acuteStep = AcuteRuleEngine.step(
                &snapshot.acute, dayIndex: t, baseline: baseline,
                row: row.detectorRow, previousRow: t > 0 ? rows[t - 1].detectorRow : nil,
                sleepWorsened: tuning.sleepWorsened,
                r0Labels: menstrual.handling.r0Labels
            )
        } else {
            acuteStep = inactiveAcuteOutput
        }
        // 确认层次要通道门的记忆（2.2.0）：每天都记，不看确认层是否激活——门回看的是日历上的当夜与前 2 夜。
        // 2.3.0：急性层判为 R4 热夜的那一夜，皮温 z 不算门证据（`rememberSecondaryChannels`），所以记在第 4 步之后。
        rememberSecondaryChannels(&snapshot, z: baseline?.z ?? [:], isHotNight: acuteStep.verdict == .hotNight, at: t)
        // The Apple acute-gap candidates' gate parts (C4a, C4b): their own memory, kept like the production gate's every day.
        if apple.changesGate {
            var memory = snapshot.appleGateMemory ?? AppleGateMemory()
            memory.record(
                respiratoryZ: baseline?.z[.respiratoryRate], skinTempZ: baseline?.z[.skinTemp],
                isHotNight: acuteStep.verdict == .hotNight, at: t, parts: apple
            )
            snapshot.appleGateMemory = memory
        }
        if case .skinNightsNeedRespiratory(let supportZ) = tuning.gate {
            rememberGateVariantChannels(
                &snapshot, z: baseline?.z ?? [:], isHotNight: acuteStep.verdict == .hotNight, supportZ: supportZ, at: t
            )
        }
        // 阶段 7 Task 13：门的白天零步心率一路（变体下才记，生产快照不变）。
        if case .withDaytimeHeartRate(let gateZ) = tuning.gate,
           let daytime = baseline?.auxiliaryZ[.daytimeRestingHeartRate], daytime >= gateZ {
            var memory = snapshot.gateMemory ?? SecondaryGateMemory()
            memory.lastDaytimeHeartElevatedDay = t
            snapshot.gateMemory = memory
        }
        // 事后改标按键升序并入（后写覆盖先写，Task 8 4.5：同键 TRANSIENT_IMMUNE 覆盖 EXOGENOUS）。只进 relabels，
        // 不回溯重跑 DLM（R-8-4）。改标值有变时，依赖它的校准残差备忘作废（`EngineRunContext`）。
        for day in acuteStep.relabelDays.keys.sorted() {
            let label = acuteStep.relabelDays[day]
            if snapshot.relabels[day] != label {
                context.invalidateCalibrationZ(affectedBy: day)
            }
            snapshot.relabels[day] = label
        }
        // R3 撤销簇 → 确认层清零（R-9-3；Task 8 4.1：以 relabelDays 里出现 TRANSIENT_IMMUNE 识别）。
        if acuteStep.relabelDays.values.contains(.transientImmune) {
            snapshot.cusum.resetDetector()
        }
        // 当夜有效标签 = row.labels ∪ {EXOGENOUS | R1 判定夜（R-8-4）} ∪ {relabels[t]}（R-1-7 并集语义）。
        // 临时 EXOGENOUS 只进 todayRow，不写 snapshot.relabels（次夜 R1 确认才写）。
        var temporaryLabels: Set<ContextLabel> = []
        if acuteStep.verdict == .exogenousSingleNight {
            temporaryLabels.insert(.exogenous)
        }
        if let relabel = snapshot.relabels[t] {
            temporaryLabels.insert(relabel)
        }
        let todayRow = row.adding(labels: temporaryLabels)
        let labels = todayRow.labels

        // 第 5 步：确认层 CUSUM（规格 7.1）。残差 = RHR 的基线 z；R1 判定夜（临时 EXOGENOUS）、已改标 EXOGENOUS /
        // TRANSIENT_IMMUNE 夜传 nil（R-9-1）；R0 标签夜照常喂真实残差，当夜阈值乘 acuteStep.thresholdMultiplier（R-14-3：
        // 规格 7.1 R0 原文；「剔除 R0 夜」只针对校准，见 calibrationResiduals）. The multiplier is per label since Task 15: the
        // largest of the night's R0 labels (`EngineParameters.Labels`: 1.5, CLOCK_SHIFT alone 1.25), or the lab's C6 below.校准夜传 nil（规格 5.7，阶段 3 Task 2；
        // 第 3 步已不给 z，这里再显式写一遍让规则成文）。未激活不调 step（R-9-5）。
        // 确认成立（连续两夜越阈）还要过次要通道门（2.2.0；2.3.0 起 R4 热夜的皮温不算，`secondaryGateOpen`）才是红：写 lastRedDay、清零（一次事件报一次）；
        // 输出与冻结信号都按归零前的统计量（Task 9 语义澄清第 3 条）。门没开：不报、不清零——`alarmDay` 留在当夜，统计量照常
        // 累积，次夜仍越阈就再确认一次、再看一次门（与回放实验室 `CUSUMVariant` 的连续计数 ≥ 2 同一语义）。
        // 冻结上限（R4-5-1）：本段统计量连续 > 0 超过 `levelFreezeCapDays` 天后冻结信号为假、DLM 水平恢复更新；统计量、越阈、
        // 确认与门都不看它（`UnivariateCUSUM.step`）。清零（红色、R3 撤销、两种重置、硬件更换）连同本段天数一起清。
        var cusumStatistic = 0.0
        var cusumIsRed = false
        var cusumGateWithheld = false
        var cusumThreshold: Double?
        var cusumFrozen = false
        // The Apple acute-gap candidates' C6: one R0 multiplier for every R0 night (the per-label multipliers otherwise).
        let thresholdMultiplier = apple.r0Multiplier.flatMap { acuteStep.allowsStandaloneTrigger ? nil : $0 }
            ?? acuteStep.thresholdMultiplier
        if active.acuteCUSUM {
            // 当夜生效阈值只作输出（阶段 4 Task 12，推送层的收紧比较用）：与 `UnivariateCUSUM.step` 里的 effectiveThreshold 同一乘积，
            // step 不改 `threshold`，所以在它之前取与之后取相同。
            cusumThreshold = snapshot.cusum.threshold * thresholdMultiplier
            let residual: Double? = row.isDetectorEligible && labels.isDisjoint(with: Runner.cusumExcludedLabels)
                ? baseline?.z[.sleepRHR]
                : nil
            // 阶段 7 Task 10（`tuning.feedUnconfirmedR1`，裁定 R-P7-15）：昨夜 R1 判定、今夜 R1b 不成立 → 先补喂昨夜的残差。
            if tuning.feedUnconfirmedR1 {
                feedUnconfirmedR1IfDue(
                    &snapshot, rows: rows, at: t, pendingExogenousBefore: pendingExogenousBefore,
                    todayHasRHRResidual: row.isDetectorEligible && baseline?.z[.sleepRHR] != nil
                )
            }
            let step = UnivariateCUSUM.step(
                &snapshot.cusum, residual: residual, thresholdMultiplier: thresholdMultiplier, dayIndex: t,
                levelFreezeCapDays: levelFreezeCapDays
            )
            if tuning.feedUnconfirmedR1 {
                snapshot.pendingR1Residual = unconfirmedR1Residual(
                    row: row, relabel: snapshot.relabels[t], verdict: acuteStep.verdict, baseline: baseline
                )
            }
            cusumStatistic = step.statistic
            cusumFrozen = step.freezesLevel
            if step.isConfirmedRed {
                // The Apple acute-gap candidates (Stage A): their gate (C4) replaces the current gate, the co-gate (C3) opens beside
                // it, and with the route replacing the confirmation's red (C1) a confirmation is never red (an open gate then leaves
                // it neither red nor withheld; a shut one still marks it withheld). Production: the current gate alone.
                let gateOpen = apple.changesGate
                    ? (snapshot.appleGateMemory?.isOpen(at: t) ?? false)
                    : secondaryGateOpen(snapshot, at: t, gate: tuning.gate)
                let confirmationCanBeRed = apple.route?.mode != .replace
                if confirmationCanBeRed, gateOpen || coGateOpen(rows: rows, at: t, relabels: snapshot.relabels, apple: apple) {
                    cusumIsRed = true
                    snapshot.acute.lastRedDay = t
                    snapshot.cusum.resetDetector()
                } else if !gateOpen {
                    cusumGateWithheld = true
                    if !secondaryGateAssessable(snapshot, at: t) {
                        degradations.append(.secondaryGateUnassessable)
                    }
                }
            }
            // The Apple acute-gap candidates' route (C1, C2): its red is a red like the confirmation's.
            if !cusumIsRed, let route = apple.route,
               AppleAcuteRoute.isRed(rows: rows, at: t, relabels: snapshot.relabels, route: route) {
                cusumIsRed = true
                cusumGateWithheld = false
                snapshot.acute.lastRedDay = t
                snapshot.cusum.resetDetector()
            }
        }
        // 阶段 7 Task 10：Qn 干净窗要排除的急性激活夜（当天的黄与红；窗止于 t−7，当天的基线看不到它们）。
        if tuning.recordsAcuteActivity {
            var activity = snapshot.acuteActivity ?? AcuteActivityRecord()
            activity.record(day: t, isYellow: acuteStep.isYellow, isRed: cusumIsRed)
            snapshot.acuteActivity = activity
        }
        return AcuteDayResult(
            step: acuteStep, todayRow: todayRow, cusumStatistic: cusumStatistic, cusumIsRed: cusumIsRed,
            cusumGateWithheld: cusumGateWithheld, cusumThreshold: cusumThreshold, cusumFrozen: cusumFrozen
        )
    }

    // MARK: - 私有：标签

    /// 急性层未激活时的默认输出：无判定、无标签、阈值倍数 1、允许单独触发。
    private static let inactiveAcuteOutput = AcuteStepOutput(
        verdict: .none, relabelDays: [:], thresholdMultiplier: 1, allowsStandaloneTrigger: true, isYellow: false
    )

    /// The label overrides step 7 gives `SWCBand.step` at t: `relabels` (the snapshot's, after the day merged its relabels) plus t's
    /// provisional EXOGENOUS on an R1 night (the 7-night mean includes the night itself). Public for RD-1's record of the same
    /// decision (`Ingestion.EngineService.bandShadow`), which used to repeat these lines (engines review E10, 8 November 2026).
    public static func swcOverrides(relabels: [Int: ContextLabel], at t: Int, verdict: AcuteVerdict) -> [Int: ContextLabel] {
        var overrides = relabels
        if verdict == .exogenousSingleNight {
            overrides[t] = .exogenous
        }
        return overrides
    }

    /// 第 s 行叠加事后改标（`relabels[s]`）后的有效标签（任务书要求的 effectiveLabels）。
    /// 当天 t 的临时标签（R1 判定夜的 EXOGENOUS）由 `advance` 另加，调用方对 s == t 用 `todayRow.labels`。
    private static func effectiveLabels(rows: [FeatureRow], at s: Int, relabels: [Int: ContextLabel]) -> Set<ContextLabel> {
        rows[s].effectiveLabels(relabel: relabels[s])
    }

    /// 第 s 行叠加事后改标后的行副本（喂给 `FeatureFilter.observationValue`）。无改标时直接返回原行，不复制。
    private static func relabelledRow(rows: [FeatureRow], at s: Int, relabels: [Int: ContextLabel]) -> FeatureRow {
        guard let relabel = relabels[s] else { return rows[s] }
        return rows[s].adding(labels: [relabel])
    }

    /// 长期层的样本数（规格 7.2 / R-12-1）：第 t 天往回 56 天窗（`cumulativeWindowDays`，含 t）内该特征按有效标签
    /// `FeatureFilter.observationValue` 非 nil 的行数。之前的行按当前改标（`relabels`）加标签，第 t 行取当夜的 `todayRow`
    ///（行标签 ∪ 急性层当夜追加）。
    private static func longTermSampleCount(
        key: FeatureKey, rows: [FeatureRow], at t: Int, todayRow: FeatureRow, relabels: [Int: ContextLabel]
    ) -> Int {
        let windowStart = max(0, t - (EngineParameters.LongTerm.cumulativeWindowDays - 1))
        var sampleCount = 0
        for s in windowStart...t {
            let candidate = s == t ? todayRow : relabelledRow(rows: rows, at: s, relabels: relabels)
            if FeatureFilter.observationValue(key: key, row: candidate) != nil {
                sampleCount += 1
            }
        }
        return sampleCount
    }

    /// 同上，给回放实验室离线重评长期层（裁定 R-F3 的网格）：`advance` 之后以快照的 `relabels` 与当天输出的 `labels`
    ///（= 第 8 步的 `todayRow.labels`）调用，与第 8 步看到的逐位相同。
    public static func longTermSampleCount(
        key: FeatureKey, rows: [FeatureRow], at t: Int, todayLabels: Set<ContextLabel>, relabels: [Int: ContextLabel]
    ) -> Int {
        longTermSampleCount(key: key, rows: rows, at: t, todayRow: rows[t].adding(labels: todayLabels), relabels: relabels)
    }

    /// 同比这次不评估（阶段 7 Task 17，计划 T17「同比」）：两段之间（去年同期那段的起点到今天）有硬件更换登记，或两段里有一夜落在
    /// 妊娠 / 哺乳 / 产后门控里（锚定规则下；旧规则没有门控）。
    private static func yearOverYearBlocked(
        rows: [FeatureRow], at t: Int, snapshot: EngineSnapshot, menstrual: MenstrualTuning
    ) -> Bool {
        let span = EngineParameters.LongTermInference.yearOverYearLagDays + EngineParameters.LongTerm.cumulativeWindowDays - 1
        let start = max(0, t - span)
        guard start < t else { return true }
        if rows[(start + 1)...t].contains(where: \.hardwareChanged) { return true }
        guard menstrual.phaseRule == .anchoredCycle, let cycle = snapshot.cycleModel else { return false }
        let window = EngineParameters.LongTerm.cumulativeWindowDays
        let lag = EngineParameters.LongTermInference.yearOverYearLagDays
        let days = Array((t - window + 1)...t) + Array((t - lag - window + 1)...(t - lag))
        return days.contains { s in
            rows.indices.contains(s) && cycle.isPregnancyRelatedGate(at: CycleModel.nightDate(of: rows[s]))
        }
    }

    // MARK: - 私有：确认层次要通道门（规格 7.1，ModelEngine 2.2.0；2.3.0 起 R4 热夜的皮温不算）

    /// 记下当天呼吸率、皮温的基线 z：有 z 就更新「最近有 z 的日子」，门证据 ≥ 门阈再更新「最近升高的日子」。
    /// 缺基线或缺观测的通道没有 z，跳过（R-8-8）；非有限的 z 比较为假，不算升高。
    ///
    /// 2.3.0（控制者 2026-09-24 按 `docs/replay-results.md` 第 9.4 节裁定）：`isHotNight`（急性层当夜判为 R4 热夜，
    /// `AcuteVerdict.hotNight`，判据只在 `AcuteRuleEngine` 一处）时皮温 z 不算门证据——规格 7.1 R4「皮温↑ 而 RR_z < 1
    /// 不视为发热」，与 R2 的次要通道同一口径（热夜不进 R2）。呼吸率照常计入：它在热夜必有 z（R4 的「RR_z < 1」要正向证据），
    /// 所以热夜总算「有 z」，不会让门变成无从判定；它 < 1 也就开不了门。急性规则未激活的日子没有判定，皮温照算
    ///（确认层激活时，门回看的 3 夜急性规则必已激活：56 个打分夜晚于第 5 周）。热夜判定当夜定稿、事后不改标，
    /// 记忆只需要「最近一夜门证据」，快照布局不变。
    private static func rememberSecondaryChannels(
        _ snapshot: inout EngineSnapshot, z: [AcuteChannel: Double], isHotNight: Bool, at t: Int
    ) {
        let respiratory = z[.respiratoryRate]
        let skinTemp = z[.skinTemp]
        guard respiratory != nil || skinTemp != nil else { return }
        snapshot.lastSecondaryAssessedDay = t
        let evidence = [respiratory, isHotNight ? nil : skinTemp].compactMap { $0 }
        if evidence.contains(where: { $0 >= EngineParameters.CUSUM.secondaryGateZ }) {
            snapshot.lastSecondaryElevatedDay = t
        }
    }

    /// 门开 ⇔ 当夜或前 `secondaryGateNights − 1` 夜有一夜门证据（呼吸率升高，或非热夜的皮温升高）。两个通道在窗里都没有 z 时门关着
    ///（规格 7.1 R2 的次要通道同样要正向证据；R-8-8 的「跳过」只让缺席的那个通道不参与，不把门打开）。
    private static func secondaryGateOpen(_ snapshot: EngineSnapshot, at t: Int) -> Bool {
        snapshot.lastSecondaryElevatedDay.map { t - $0 < EngineParameters.CUSUM.secondaryGateNights } ?? false
    }

    /// 窗里至少有一夜、至少一个次要通道有 z。门关而这里为假 → 记 `cusum.secondaryGateUnassessable`。
    private static func secondaryGateAssessable(_ snapshot: EngineSnapshot, at t: Int) -> Bool {
        snapshot.lastSecondaryAssessedDay.map { t - $0 < EngineParameters.CUSUM.secondaryGateNights } ?? false
    }

    /// 门变体（阶段 7 Task 10）：`.current` 走上面的现行门；`.skinNightsNeedRespiratory` 读逐通道记忆（`SecondaryGateMemory`）。
    private static func secondaryGateOpen(_ snapshot: EngineSnapshot, at t: Int, gate: AcuteTuning.GateVariant) -> Bool {
        switch gate {
        case .current:
            return secondaryGateOpen(snapshot, at: t)
        case .skinNightsNeedRespiratory:
            return snapshot.gateMemory?.isOpen(at: t, nights: EngineParameters.CUSUM.secondaryGateNights) ?? false
        case .withDaytimeHeartRate:
            return secondaryGateOpen(snapshot, at: t)
                || (snapshot.gateMemory?.daytimeHeartOpen(at: t, rows: EngineParameters.AcuteScale.daytimeHeartRateGateRows) ?? false)
        }
    }

    /// The Apple acute-gap candidates' co-gate (C3; off unless `apple.coGateDelta` is set): the confirming row and the two before are
    /// route-elevated (`AppleAcuteRoute.coGateOpen`).
    private static func coGateOpen(rows: [FeatureRow], at t: Int, relabels: [Int: ContextLabel], apple: AppleAcuteParts) -> Bool {
        guard let delta = apple.coGateDelta else { return false }
        return AppleAcuteRoute.coGateOpen(rows: rows, at: t, relabels: relabels, delta: delta)
    }

    /// 门变体的逐通道记忆：呼吸率 z ≥ 门阈、呼吸率 z ≥ 支持阈、非热夜皮温 z ≥ 门阈各记最近一夜（与现行记忆同一时点、同一热夜口径）。
    private static func rememberGateVariantChannels(
        _ snapshot: inout EngineSnapshot, z: [AcuteChannel: Double], isHotNight: Bool, supportZ: Double, at t: Int
    ) {
        var memory = snapshot.gateMemory ?? SecondaryGateMemory()
        let gateZ = EngineParameters.CUSUM.secondaryGateZ
        if let respiratory = z[.respiratoryRate] {
            if respiratory >= gateZ { memory.lastRespiratoryElevatedDay = t }
            if respiratory >= supportZ { memory.lastRespiratorySupportDay = t }
        }
        if !isHotNight, let skinTemp = z[.skinTemp], skinTemp >= gateZ {
            memory.lastSkinElevatedDay = t
        }
        snapshot.gateMemory = memory
    }

    // MARK: - 私有：急性层变体（阶段 7 Task 10）

    /// 当天 `RobustBaseline.assess` 的刻度参数：`.production`（Task 10 = `.legacy`）是 `.mad15`，走原路径。
    /// Qn 刻度时急性激活夜由快照的记录与当前改标算出（`AcuteActivityRecord.activeDays`）。
    private static func baselineScale(_ snapshot: EngineSnapshot, tuning: AcuteTuning) -> BaselineScale {
        let active = tuning.recordsAcuteActivity
            ? snapshot.acuteActivity?.activeDays(relabels: snapshot.relabels) ?? []
            : []
        return tuning.baselineScale(profile: snapshot.profile, acuteActiveDays: active)
    }

    /// 校准重算用的刻度参数：与第 3 步同一来源与下限，不算辅助通道（校准只要 RHR 的 z）。
    private static func calibrationScale(_ snapshot: EngineSnapshot, tuning: AcuteTuning) -> BaselineScale {
        let scale = baselineScale(snapshot, tuning: tuning)
        return BaselineScale(
            source: scale.source, floors: scale.floors, acuteActiveDays: scale.acuteActiveDays,
            fallbackWindowStart: scale.fallbackWindowStart
        )
    }

    /// 昨夜 R1 判定（`pendingR1Residual`）、今夜 R1b 不成立时，在今夜的 CUSUM 步之前补喂昨夜的残差（裁定 R-P7-15）。
    /// 补喂的条件：步前待定的正是昨夜（`AcuteRuleState.pendingExogenous == t − 1`），昨夜没被确认为 EXOGENOUS（也没被 R3 改标
    /// TRANSIENT_IMMUNE），今夜不是缺失夜（检测器可用且有 RHR 基线 z——「不跨缺失补」）。今夜自己又是 R1 夜时照样补昨夜
    ///（昨夜 RHR 没回落，R1b 不成立），今夜的残差另行暂存（裁定 R-P7-C3）。不论补不补，待补残差都在这里清空。
    private static func feedUnconfirmedR1IfDue(
        _ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int, pendingExogenousBefore: Int?, todayHasRHRResidual: Bool
    ) {
        guard let pending = snapshot.pendingR1Residual else { return }
        snapshot.pendingR1Residual = nil
        guard t > 0, pendingExogenousBefore == t - 1, todayHasRHRResidual,
              snapshot.relabels[t - 1].map({ !Runner.cusumExcludedLabels.contains($0) }) ?? true
        else { return }
        let multiplier = rows[t - 1].labels.isDisjoint(with: EngineParameters.AcuteRules.contextLabels)
            ? 1.0
            : EngineParameters.AcuteRules.contextThresholdMultiplier
        UnivariateCUSUM.feedLate(&snapshot.cusum, residual: pending, thresholdMultiplier: multiplier, dayIndex: t - 1)
    }

    /// R1 判定夜本该喂给确认层的残差（去掉临时 EXOGENOUS 后照常喂的那个 z）；不是 R1 夜、校准夜、或有效标签里另有剔除标签时 nil。
    private static func unconfirmedR1Residual(
        row: FeatureRow, relabel: ContextLabel?, verdict: AcuteVerdict, baseline: BaselineAssessment?
    ) -> Double? {
        guard verdict == .exogenousSingleNight, row.isDetectorEligible,
              row.effectiveLabels(relabel: relabel).isDisjoint(with: Runner.cusumExcludedLabels) else { return nil }
        return baseline?.z[.sleepRHR]
    }

    // MARK: - 私有：长期层专用趋势滤波器（裁定 R-F2，ModelEngine 2.11.0）

    /// 第 6a 步：`EngineParameters.LongTerm.trendFilterKeys` 的专用滤波器各推进一天。规则与主滤波器逐条相同：
    /// - R-4-6：第 15 个打分夜用前 14 夜均值替换水平先验（`replaceLnRMSSDPriorMeanIfDue`，只换 `mean[0]`）；
    /// - `FeatureFilter.step`：同一行（含当夜临时标签）、同一协变量、同一冻结信号，所以 TRAVEL 不入滤波、EXOGENOUS / TRANSIENT_IMMUNE
    ///   视为缺失、TRAINING 与冻结期只更新 β、硬件更换期水平 ×10；
    /// - 采纳条件（R-2-2 有限 + 规格 12 正定）不过则整份回退到步前（连同计数与当天的 R-4-6 替换，与主滤波器一样），记
    ///   `<key>.longTermTrend.<nonFinite | notPositiveDefinite>`，连续 3 天走规格 12 的兜底（`recoverLongTermTrendIfCorrupted`）；
    /// - 重新初始化之后的「校准中」过期即清掉记录（与 `recalibratingFeatures` 对主滤波器的处理相同）。
    private static func stepLongTermTrends(
        _ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int, todayRow: FeatureRow, regressors: Regressors,
        cusumFrozen: Bool, context: EngineRunContext, quantileByDF: inout [Double: Double], degradations: inout [Degradation]
    ) {
        let profile = snapshot.profile
        for key in EngineParameters.LongTerm.trendFilterKeys {
            guard var trend = snapshot.longTermTrends[key] else {
                degradations.append(.longTermTrend(.layoutMismatch(key), key: key))
                continue
            }
            let model = context.longTermTrendModel(for: key)
            var candidate = trend.filter
            if key == .lnRMSSD {
                replaceLnRMSSDPriorMeanIfDue(
                    &candidate, rows: rows, at: t, todayRow: todayRow, relabels: snapshot.relabels, profile: profile
                )
            }
            guard let step = FeatureFilter.step(
                &candidate, key: key, model: model, row: todayRow, regressors: regressors, cusumFrozen: cusumFrozen,
                nightSource: profile.nightSource
            ) else {
                degradations.append(.longTermTrend(.layoutMismatch(key), key: key))
                continue
            }
            let finite = finiteOutput(step: step, state: candidate, quantileByDF: &quantileByDF)
            if finite != nil, isAdmissible(candidate) {
                trend.filter = candidate
                trend.stateGuard.recordAccepted(candidate.dlm, at: t)
            } else {
                degradations.append(.longTermTrend(finite == nil ? .nonFinite(key) : .notPositiveDefinite(key), key: key))
                if let recovery = recoverLongTermTrendIfCorrupted(&trend, key: key, at: t, model: model, profile: profile) {
                    degradations.append(recovery)
                }
            }
            if trend.stateGuard.reinitializedAtDay != nil, !trend.stateGuard.isRecalibrating(at: t) {
                trend.stateGuard.reinitializedAtDay = nil
            }
            snapshot.longTermTrends[key] = trend
        }
    }

    // MARK: - 私有：R-4-6 与 R-2-2

    /// 规格 5.6 / R-4-6：第 15 个 SCORED 夜（滤波器计数已到 14 且今夜将计入）用前 14 个计数夜的均值替换 lnRMSSD 先验均值，
    /// 只换 `dlm.mean[0]`，协方差与 n、S 保留。前 14 夜从 t−1 往前按有效标签收集「打分且观测非 nil」的夜；
    /// 凑不满 14 个（只在改标把已计数夜事后隐藏时发生）不替换：`prior(warmup:)` 对 <14 个值会退回表值，反而倒退。
    static func replaceLnRMSSDPriorMeanIfDue(
        _ state: inout FeatureFilterState,
        rows: [FeatureRow],
        at t: Int,
        todayRow: FeatureRow,
        relabels: [Int: ContextLabel],
        profile: UserProfile
    ) {
        let replaceCount = EngineParameters.FeatureModel.lnRMSSDEmpiricalReplaceCount
        guard state.scoredNightCount == replaceCount,
              todayRow.isScored,
              FeatureFilter.observationValue(key: .lnRMSSD, row: todayRow) != nil,
              !state.dlm.mean.isEmpty
        else { return }
        var collected: [Double] = []
        var s = t - 1
        while s >= 0, collected.count < replaceCount {
            let historyRow = relabelledRow(rows: rows, at: s, relabels: relabels)
            if historyRow.isScored, let value = FeatureFilter.observationValue(key: .lnRMSSD, row: historyRow) {
                collected.append(value)
            }
            s -= 1
        }
        guard collected.count == replaceCount else { return }
        let warmup = Array(collected.reversed())   // 时间顺序
        state.dlm.mean[0] = FeatureModelSpecs.prior(for: .lnRMSSD, profile: profile, warmup: warmup).mean[0]
    }

    /// R-2-2：`DLMStep` 的每个数、更新后状态的每个数、以及区间半宽都必须有限，否则返回 nil（调用方回退状态、记 nonFinite）。
    /// 半宽 = t_{(1+0.90)/2, n_t} · √levelVariance；df ≤ 0 时 `studentTQuantile` 返回 NaN，同样被挡下。
    /// `ClosedRange` 对 NaN 端点会 trap，所以有限性必须先判。`quantileByDF` 是按 df 去重的分位数缓存（since 31 October 2026 kept for the whole run, `EngineRunContext`）。
    static func finiteOutput(
        step: DLMStep, state: FeatureFilterState, quantileByDF: inout [Double: Double]
    ) -> FeatureDailyOutput? {
        let optionals: [Double?] = [
            step.innovation, step.standardizedInnovation, step.logPredictiveDensity, step.deviationFromLevel,
        ]
        guard step.level.isFinite,
              step.levelVariance.isFinite, step.levelVariance >= 0,
              optionals.allSatisfy({ $0.map(\.isFinite) ?? true }),
              state.dlm.mean.allSatisfy(\.isFinite),
              state.dlm.covariance.allSatisfy(\.isFinite),
              state.dlm.degreesOfFreedom.isFinite, state.dlm.degreesOfFreedom > 0,
              state.dlm.scale.isFinite, state.dlm.scale > 0
        else { return nil }
        let df = state.dlm.degreesOfFreedom
        let quantile: Double
        if let cached = quantileByDF[df] {
            quantile = cached
        } else {
            quantile = DeterministicStats.studentTQuantile((1 + Runner.levelIntervalCredibleLevel) / 2, df: df)
            quantileByDF[df] = quantile
        }
        let halfWidth = quantile * step.levelVariance.squareRoot()
        guard halfWidth.isFinite, halfWidth >= 0 else { return nil }
        return FeatureDailyOutput(
            level: step.level,
            levelInterval: (step.level - halfWidth)...(step.level + halfWidth),
            deviationFromLevel: step.deviationFromLevel,
            standardizedInnovation: step.standardizedInnovation,
            logPredictiveDensity: step.logPredictiveDensity
        )
    }

    // MARK: - 私有：校准（规格 7.1；R-2-4；R-10-2；R-10-3）

    /// scoredNights 首次 ≥56 当日校准；此后 t − lastCalibrationDay ≥ 28 且下标 > lastCalibrationDay 的有效残差夜 ≥ 30 时重做。
    /// 残差 = 第 0…t 天按天序拼接的确认层残差（缺失夜与剔除夜直接跳过）；φ 估不出用 0；种子固定用快照里的 seed。
    /// `.detectors` 重置保留校准（lastCalibrationDay 不动），`.coldStart` 丢弃（两者都在 EngineSnapshot 的重置方法里）。
    /// 每天的 RHR z 经 `context` 的残差备忘取（运行内只算一次，改标时按依赖足迹作废）；φ 相同的校准经 `memo` 取回上次结果。
    /// 两者都是纯函数的记忆化，结果与每次从 0 重算、每次重新模拟逐位相同。
    ///
    /// 阶段 7 Task 10（`tuning`）：φ 的估计（拼接 Yule–Walker / 相邻对收缩）与 h 的校准方法（单位方差 / 经验方差 AR(1) / 块自助法）
    /// 可换；重校准的节拍与「新增 ≥ 30」的门槛不变。基线 z 用与第 3 步同一刻度来源（`baselineScale`，只算 RHR 通道）。
    private static func calibrateIfDue(
        _ snapshot: inout EngineSnapshot, rows: [FeatureRow], at t: Int, todayLabels: Set<ContextLabel>,
        options: (Int) -> BaselineOptions, excludedLabels: Set<ContextLabel>,
        context: inout EngineRunContext, memo: inout CalibrationMemo,
        tuning: AcuteTuning = .production
    ) {
        let scoredNights = snapshot.filters[Runner.gateFeatureKey]?.scoredNightCount ?? 0
        guard scoredNights >= EngineParameters.ColdStart.acuteCUSUMMinimumScoredNights else { return }
        let relabels = snapshot.relabels
        let scale = calibrationScale(snapshot, tuning: tuning)
        let residuals: [(day: Int, value: Double)]
        if let last = snapshot.lastCalibrationDay {
            guard t - last >= EngineParameters.LongTerm.evaluationIntervalDays else { return }
            let fresh = calibrationResiduals(
                rows: rows, in: (last + 1)...t, relabels: relabels, today: t, todayLabels: todayLabels, options: options,
                excludedLabels: excludedLabels, scale: scale, context: &context
            )
            guard fresh.count >= EngineParameters.Calibration.minimumResidualCount else { return }
            // 全序列 = 0…last 的残差 + 刚数过的新增部分（同一函数、同一 relabels，拼接与整段重算逐位相同）
            residuals = calibrationResiduals(
                rows: rows, in: 0...last, relabels: relabels, today: t, todayLabels: todayLabels, options: options,
                excludedLabels: excludedLabels, scale: scale, context: &context
            ) + fresh
        } else {
            residuals = calibrationResiduals(
                rows: rows, in: 0...t, relabels: relabels, today: t, todayLabels: todayLabels, options: options,
                excludedLabels: excludedLabels, scale: scale, context: &context
            )
        }
        // R-14-4：φ 估计用裁到 ±residualClip（3，与 DLM 同一常量）的残差——Yule-Walker 不稳健，一个 z ≈ 20 的夜会主导滞后 1
        // 自协方差把 φ̂ 拉到 ≈ 0，校准出的 h 偏低、真实自相关下误报变多。只影响 φ 估计：第 5 步喂 CUSUM 的残差不裁
        //（z = 20 应该立刻越阈，那是它的本职）；裁剪放在这里而不是 ARCalibrator 内部，校准器保持通用。
        // 阶段 7 Task 10：经验方差与块自助法用同一份裁过的残差（稳健量，裁剪只动 |z| > 3 的尾巴）。
        let clipped = residuals.map { (day: $0.day, value: clippedForPhiEstimate($0.value)) }
        let phi: Double
        switch tuning.phi {
        case .splicedYuleWalkerZeroFallback:
            phi = ARCalibrator.estimatePhi(residuals: clipped.map(\.value)) ?? 0
        case .adjacentPairs(let target, let priorPairs, let minimumPairs, let bounds):
            phi = AdjacentPairPhi.estimate(
                z: clipped, shrinkTarget: target, priorPairs: priorPairs, minimumPairs: minimumPairs, bounds: bounds
            )
        }
        let result: ARCalibrationResult
        switch tuning.calibration {
        case .unitVarianceAR1:
            result = ARCalibrator.calibrate(
                phi: phi,
                targetARL0: EngineParameters.CUSUM.targetARL0Days,
                k: EngineParameters.CUSUM.k,
                simulations: snapshot.calibrationSimulations,
                maxLength: EngineParameters.Calibration.productionSimulationLength,
                seed: snapshot.seed,
                memo: &memo
            )
        case .empiricalVarianceAR1:
            result = empiricalVarianceCalibration(phi: phi, residuals: clipped.map(\.value), snapshot: snapshot, memo: &memo)
        case .blockBootstrap(let meanBlockLength, let r0Scale):
            let pool = bootstrapPool(
                rows: rows, through: t, relabels: relabels, todayLabels: todayLabels, options: options, scale: scale,
                r0Scale: r0Scale, context: &context
            )
            if pool.count >= EngineParameters.AcuteScale.bootstrapMinimumResiduals {
                result = BlockBootstrap.calibrate(
                    residuals: pool,
                    meanBlockLength: meanBlockLength,
                    targetARL0: EngineParameters.CUSUM.targetARL0Days,
                    k: EngineParameters.CUSUM.k,
                    simulations: snapshot.calibrationSimulations,
                    maxLength: EngineParameters.Calibration.productionSimulationLength,
                    seed: snapshot.seed,
                    phi: phi
                )
            } else {
                result = empiricalVarianceCalibration(phi: phi, residuals: clipped.map(\.value), snapshot: snapshot, memo: &memo)
            }
        }
        snapshot.calibration = result
        // 阈值倍数（T11 第四轮，裁定 R-P7-C12）：生产与 m = 1 时乘 1.0，逐位不变。
        snapshot.cusum.threshold = result.threshold * tuning.thresholdScale
        // The Apple acute-gap candidates' Apple-only threshold scale m (Stage A; 1 in production, where nothing is multiplied).
        let appleScale = tuning.apple.applying(to: snapshot.profile).thresholdScale
        if appleScale != 1 {
            snapshot.cusum.threshold *= appleScale
        }
        snapshot.lastCalibrationDay = t
    }

    /// 经验方差 AR(1) 校准（裁定 R-P7-14 主方案）：边际 SD = 校准残差的 Qn（≥ 30 个；不足或无定义取 1）。
    private static func empiricalVarianceCalibration(
        phi: Double, residuals: [Double], snapshot: EngineSnapshot, memo: inout CalibrationMemo
    ) -> ARCalibrationResult {
        let sd = residuals.count >= EngineParameters.AcuteScale.empiricalVarianceMinimumResiduals
            ? QnScale.qn(residuals) ?? 1
            : 1
        return ARCalibrator.calibrate(
            phi: phi,
            marginalSD: sd,
            targetARL0: EngineParameters.CUSUM.targetARL0Days,
            k: EngineParameters.CUSUM.k,
            simulations: snapshot.calibrationSimulations,
            maxLength: EngineParameters.Calibration.productionSimulationLength,
            seed: snapshot.seed,
            memo: &memo
        )
    }

    /// 块自助法的残差池（裁定 R-P7-14 变体）：第 0…t 天里确认层照常喂残差的夜（检测器可用、有效标签不含 EXOGENOUS /
    /// TRANSIENT_IMMUNE、有 RHR 基线 z），按天序；z 裁到 ±3，带 R0 标签的夜再除以 `r0Scale`（运行时它们的阈值 ×1.5）。
    /// z 经同一份运行内备忘取（与校准残差同一个 z）。
    private static func bootstrapPool(
        rows: [FeatureRow], through t: Int, relabels: [Int: ContextLabel], todayLabels: Set<ContextLabel>,
        options: (Int) -> BaselineOptions, scale: BaselineScale, r0Scale: Double, context: inout EngineRunContext
    ) -> [Double] {
        var pool: [Double] = []
        for s in 0...t {
            guard s >= EngineParameters.Baseline.lagStartDays, rows[s].isDetectorEligible, rows[s].sleepRHR != nil else { continue }
            let labels = s == t ? todayLabels : effectiveLabels(rows: rows, at: s, relabels: relabels)
            guard labels.isDisjoint(with: Runner.cusumExcludedLabels),
                  let z = context.calibrationZ(at: s, compute: {
                      RobustBaseline.assess(rows: rows, at: s, labelOverrides: relabels, options: options(s), scale: scale)?.z[.sleepRHR]
                  })
            else { continue }
            let clipped = clippedForPhiEstimate(z)
            // R0 夜按当夜的倍数缩放（阶段 7 Task 15：CLOCK_SHIFT 只 ×1.25）；倍数 1.5 的夜恰好除以 `r0Scale`，与 2.15.0 逐位相同。
            guard let multiplier = EngineParameters.Labels.thresholdMultiplier(
                labels: labels, r0Labels: EngineParameters.AcuteRules.contextLabels
            ) else {
                pool.append(clipped)
                continue
            }
            pool.append(clipped / (multiplier / EngineParameters.AcuteRules.contextThresholdMultiplier * r0Scale))
        }
        return pool
    }

    /// `range` 内按天序拼接的**校准**残差：有效标签与 `calibrationExcludedLabels`（R0 标签 ∪ EXOGENOUS ∪ TRANSIENT_IMMUNE ∪ FEELING_UNWELL）
    /// 无交集、检测器可用（非校准夜，规格 5.7）、且基线给出 RHR z 的夜（规格 7.1「校准在剔除 R0/R1 标记夜后的残差上做」）。
    /// 比运行时的喂入规则（`cusumExcludedLabels`，R-14-3）多剔除 R0 夜：校准描述的是无上下文扰动的夜间残差分布，
    /// R0 夜在运行时靠 ×1.5 阈值吸收。第 `today` 天用当夜有效标签 `todayLabels`（含临时 EXOGENOUS，尚未进 relabels）；
    /// 其余天按 `rows[s].labels ∪ relabels[s]`。
    ///
    /// 先按**必要条件**筛（窗起点 t−21 ≥ 0、当夜 RHR 非 nil、检测器可用、有效标签与剔除集无交集），只对可能有残差的夜调
    /// `assess`，且 `options.channels` 只含 RHR（阶段 3 Task 2：省掉皮温 60 日逐值去趋势，那是 `assess` 里最贵的一段）；
    /// R-10-2 的「新增 ≥30」检查在上次校准 28 天后**每天**都要数一遍，长缺失期里不筛会退化成二次方。
    /// 筛掉的夜在 `assess` 下必然没有 RHR z，只算 RHR 通道的 z 与四通道全算时逐位相同（通道之间独立），结果不变。
    /// 过了筛的夜，z 经 `context.calibrationZ(at:)` 取：同一次运行里每天至多算一次（重放全程由 O(t²/56) 次 `assess` 降为 O(t)）。
    /// 阶段 7 Task 10：带上行下标（相邻对 φ 要日历相邻），z 按 `scale`（与第 3 步同一刻度来源）算。
    private static func calibrationResiduals(
        rows: [FeatureRow],
        in range: ClosedRange<Int>,
        relabels: [Int: ContextLabel],
        today: Int,
        todayLabels: Set<ContextLabel>,
        options: (Int) -> BaselineOptions,
        excludedLabels: Set<ContextLabel>,
        scale: BaselineScale,
        context: inout EngineRunContext
    ) -> [(day: Int, value: Double)] {
        var residuals: [(day: Int, value: Double)] = []
        for s in range {
            guard s >= EngineParameters.Baseline.lagStartDays, rows[s].isDetectorEligible, rows[s].sleepRHR != nil else { continue }
            let labels = s == today ? todayLabels : effectiveLabels(rows: rows, at: s, relabels: relabels)
            guard labels.isDisjoint(with: excludedLabels),
                  let z = context.calibrationZ(at: s, compute: {
                      RobustBaseline.assess(rows: rows, at: s, labelOverrides: relabels, options: options(s), scale: scale)?.z[.sleepRHR]
                  })
            else { continue }
            residuals.append((day: s, value: z))
        }
        return residuals
    }

    // MARK: - 私有：月经处理（阶段 7 Task 12）

    /// 估相位偏移用的周期模型：锚定规则取快照的 `cycleModel`；旧规则（只有测试会把扣偏移的处理配旧规则）按旧锚点的输入建一份。
    /// 不扣偏移的处理不需要，返回 nil。
    private static func cycleForOffsets(_ snapshot: EngineSnapshot, menstrual: MenstrualTuning) -> CycleModel? {
        guard menstrual.handling.subtractsOffsets else { return nil }
        switch menstrual.phaseRule {
        case .anchoredCycle: return snapshot.cycleModel
        case .legacyModulo: return snapshot.anchor.map(CycleModel.init(legacy:))
        }
    }

    /// 第 s 夜的基线选项：档案（皮温下限、分层）与月经处理；扣偏移的处理带上第 s 夜估的偏移（没有模型时用先验）。
    /// 旧规则 + `stratifiedR0` 与 `BaselineOptions.forProfile(profile)` 相等（2.12.0）。
    static func baselineOptions(
        profile: UserProfile, menstrual: MenstrualTuning, cycle: CycleModel?, rows: [FeatureRow], at s: Int
    ) -> BaselineOptions {
        let offsets: PhaseOffsets? = menstrual.handling.subtractsOffsets
            ? cycle.map { PhaseOffsets.estimate(rows: rows, cycle: $0, through: s) } ?? .prior
            : nil
        return BaselineOptions.forProfile(profile, handling: menstrual.handling, offsets: offsets)
    }

    /// 锚定规则下周期模型的降级（`menstrual.anchorStale`、`menstrual.gatedByStatus`，计划第 2 节）：只对女性且档案有经期记录的行。
    private static func cycleDegradations(_ snapshot: EngineSnapshot, row: FeatureRow) -> [Degradation] {
        guard snapshot.profile.sex == .female, snapshot.profile.menstrualCycleLengthDays != nil, let cycle = snapshot.cycleModel else {
            return []
        }
        switch cycle.phase(atNight: row) {
        case .unknown(.stale): return [.menstrualAnchorStale]
        case .suppressed: return [.menstrualGatedByStatus]
        case .follicular, .luteal, .unknown: return []
        }
    }

    /// R-14-4：裁到 ±`EngineParameters.FeatureModel.residualClip`。非有限值原样返回（`estimatePhi` 对含 NaN 的序列返回 nil → φ = 0）。
    private static func clippedForPhiEstimate(_ z: Double) -> Double {
        guard z.isFinite else { return z }
        let clip = EngineParameters.FeatureModel.residualClip
        return min(max(z, -clip), clip)
    }
}
