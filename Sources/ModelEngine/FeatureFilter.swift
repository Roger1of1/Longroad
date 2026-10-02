import Foundation
import VitalsCore

/// 把 `DiscountDLM` 包成「一个特征一天一步」。
///
/// 职责（规格 5.2、5.6、5.7）：
/// 1. 从 `FeatureRow` 取该特征的观测（标签与打分状态可把它置 nil）；
/// 2. 按键、标签与 CUSUM 冻结信号决定更新掩码（R-6-1）；协变量统计量未建立时对有回归块的特征降为不入滤波，已建立而当夜缺列时
///    对缺列做高斯边缘化（阶段 7 Task 14，裁定 R-P7-23）；
/// 3. 按行取观测噪声倍数（HRV / RHR 的 ×4）；
/// 4. 硬件更换期给过程噪声倍数并递减倒计时；
/// 5. 维护冷启动门控需要的两个计数。
///
/// 无状态、纯函数；全部状态在 `FeatureFilterState` 里。同一输入序列重放得到逐位相同的结果。
/// 急性层追加的标签（EXOGENOUS，含 R-8-4 的临时 EXOGENOUS）由 Task 14 并入 `row.labels` 后再传进来，
/// 本类型只看 `row.labels`。
public enum FeatureFilter {

    /// 推进一天。
    ///
    /// 返回 `nil` **只**发生在状态布局与 `spec` 不匹配时（状态维数 ≠ `spec.stateDimension`、协方差长度 ≠ 维数²、
    /// 或传入的回归项个数 ≠ regression 块的 count），此时状态不变。这是 `DiscountDLM.step` 的 `precondition`（R-3-7）
    /// 之前的防御层：旧快照与新档案布局不符（例如用户档案新增 Fourier 块）是数据问题，不能让引擎崩溃。
    /// 观测缺失、TRAVEL、未打分、协变量未建立都返回非 nil 的 `DLMStep`（缺失时 `innovation == nil`），
    /// 因为 DLM 仍要按日历推进（后验 = 折扣后的先验，规格 5.1「缺失日跳过更新、后验等于先验、保留日历索引」）。
    ///
    /// `regressors` 为 nil 等同于 `Regressors(values: nil, indicator: 0, phase: nil)`（未建立）：
    /// Task 14 总是传 `CovariateBuilder.regressors(rows:at:profile:)` 的返回值（R-5-1 后不再是 Optional），
    /// nil 只给没有协变量构建器的调用方（测试）用。
    /// 已建立时三列的个数、均值个数、方差个数都必须等于回归块的列数，否则按布局不符返回 nil。
    /// `nightSource`（阶段 7 车道 I T33a）：HRV 观测噪声倍数的慢波规则只对 WHOOP；缺省 `.whoop`。
    public static func step(
        _ state: inout FeatureFilterState,
        key: FeatureKey,
        spec: DLMSpec,
        row: FeatureRow,
        regressors: Regressors?,
        cusumFrozen: Bool,
        nightSource: NightSource = .whoop
    ) -> DLMStep? {
        step(
            &state, key: key, model: DLMModel(spec: spec), row: row, regressors: regressors, cusumFrozen: cusumFrozen,
            nightSource: nightSource
        )
    }

    /// 同上，DLM 的派生量（G、回归下标、折扣因子）取自预建的 `DLMModel`（`EngineRunner` 每次运行每个键建一次）。
    static func step(
        _ state: inout FeatureFilterState,
        key: FeatureKey,
        model: DLMModel,
        row: FeatureRow,
        regressors: Regressors?,
        cusumFrozen: Bool,
        nightSource: NightSource = .whoop
    ) -> DLMStep? {
        let dimension = model.dimension
        guard state.dlm.mean.count == dimension,
              state.dlm.covariance.count == dimension * dimension else { return nil }

        // 局部变量不与同名静态方法同名（`var mask = mask(...)` 是「变量在自身初值中使用」的编译错误）。
        var updateMask = mask(key: key, labels: row.labels, cusumFrozen: cusumFrozen)
        // regression 块的总列数 = 回归块下标个数。
        let regressionColumns = model.regressionIndices.count
        let regressorValues: [Double]
        var regressorVariances: [Double] = []
        if regressionColumns == 0 {
            // 该特征没有回归块（呼吸率、皮温、SpO2、行为特征等），协变量与它无关，传空向量。
            // 即使协变量已建立也走这一分支：Task 14 把同一份 Regressors「原样」传给全部
            // 11 个键（契约修订第 5 条），协变量是否可用只对有回归块的特征有意义（审查发现 1）。
            regressorValues = []
        } else if let regressors, regressors.isEstablished {
            guard regressors.values.count == regressionColumns,
                  regressors.columnMeans.count == regressionColumns,
                  regressors.columnVariances.count == regressionColumns else { return nil }
            if let complete = regressors.completeValues {
                regressorValues = complete
            } else {
                // 阶段 7 Task 14（裁定 R-P7-23，缺陷 9）：统计量已建立、当夜缺了某几列 → 高斯边缘化，不再整条不入滤波。
                // 缺列 j 的回归量看作与状态独立的随机量 x_j ~ (μ_j, σ_j²)：y = F̄ᵀθ + Σ_缺 (x_j − μ_j)β_j + v，F̄_j = μ_j。
                // 矩匹配（West & Harrison 第 17 章缺失回归量的标准做法）：一步预测均值用 F̄，观测方差加
                // Σ_缺 σ_j²·E[β_j²] = Σ_缺 σ_j²·(a_j² + R_jj)（a、R 为折扣后的先验，由 `DiscountDLM.step` 按 `regressorVariances` 加）。
                // Cov(θ, y) = R F̄ 恰好成立（x_j 与 θ 独立），所以按 F̄ 与加大后的 V′ 做一次普通的更新就是线性最小均方误差更新：
                // 水平与已知列的 β 照常更新，缺列的 β 只经它与其它分量的协方差（z 化的列 μ_j = 0）联动。掩码照标签与冻结信号定。
                regressorValues = zip(regressors.values, regressors.columnMeans).map { value, mean in value ?? mean }
                regressorVariances = zip(regressors.values, regressors.columnVariances).map { value, variance in
                    value == nil ? variance : 0
                }
            }
        } else {
            // R-6-1 第四条：协变量的历史统计量未建立（冷启动前约 14 夜：60 日 z 化与 28 日中位入睡都要 ≥ 14 个值，R-5-2）
            // 且特征有回归块 → 该夜不入滤波（.none），后验 = 折扣后的先验。零向量只为满足 DLM 对回归项长度的要求，
            // 让一步预测 f = 水平 + 其它块、Q 不含 β 的不确定性。
            // 与规格 5.6「前 14 个 SCORED 夜只累积；第 15 夜起用前 14 夜经验均值替换先验均值」一致。
            // 2.11.0 以前「已建立但缺一列」也走这里、整条丢掉 HRV / RHR 观测（缺陷 9）；阶段 7 Task 14 起改为上面的边缘化。
            regressorValues = Array(repeating: 0, count: regressionColumns)
            updateMask = UpdateMask.none
        }

        let value = observationValue(key: key, row: row)
        let observation = DLMObservation(
            value: value,
            regressors: regressorValues,
            indicator: regressors?.indicator ?? 0,
            phase: regressors?.phase,
            noiseMultiplier: noiseMultiplier(key: key, row: row, nightSource: nightSource),
            regressorVariances: regressorVariances,
            // 车道 I T33b：Apple L1 的负荷列未建立时它的 β 当夜不折扣（WHOOP 与其余情形恒为空，与之前逐位相同）。
            undiscountedRegressors: regressionColumns == 0 ? [] : regressors?.frozenColumns ?? []
        )
        // 规格 5.7：硬件更换后水平项过程噪声临时 ×10 持续 14 天。倍数由 DiscountDLM 只加在先验的水平那一格上（R4-4-1）。
        let processNoiseMultiplier = state.hardwareChangeDaysRemaining > 0
            ? EngineParameters.hardwareChangeProcessNoiseMultiplier
            : 1.0

        let result = DiscountDLM.step(
            &state.dlm,
            model: model,
            observation: observation,
            mask: updateMask,
            processNoiseMultiplier: processNoiseMultiplier
        )

        // 倒计时按日历天走：缺失日也算一天。规格说的是「持续 14 天」，不是「14 个观测」。
        if state.hardwareChangeDaysRemaining > 0 {
            state.hardwareChangeDaysRemaining -= 1
        }
        // 连续缺失以「该特征本行有没有可用观测」计：EXOGENOUS 把 HRV 置 nil、未打分、占位行都算缺失；
        // TRAVEL 与协变量未建立的夜观测在、只是不入滤波，不算缺失。供 ColdStartGate.resetKind(consecutiveMissingDays:)。
        if value == nil {
            state.consecutiveMissing += 1
        } else {
            state.consecutiveMissing = 0
            // 规格 5.6 / 5.7 的「SCORED 夜」计数：打分且观测非 nil 才算，与掩码无关；校准期夜仍是 SCORED，计入。
            if row.isScored {
                state.scoredNightCount += 1
            }
        }
        return result
    }

    /// 规格 5.2 标签 → 更新掩码，按键区分（R-6-1）。
    ///
    /// - TRAVEL：「不更新水平与 β；该夜观测保留但不入滤波」→ 所有特征 `.none`，优先级最高。
    /// - TRAINING：规格原文（第 117 行）「只允许更新 **β1**，不更新水平」；R-6-1 与 `UpdateMask` 没有 β1-only
    ///   的形式（Task 3 只区分 `.all` / `.regressionOnly` / `.none`），所以本任务把它扩为「更新全部回归块 β」
    ///   （`.regressionOnly`），只对有协变量的 `lnRMSSD`、`sleepRHR` 生效，其余键 `.all`。这是对规格的放宽，
    ///   若控制者要严格 β1-only，需要 Task 3 加一种掩码，不在本任务改。
    /// - CUSUM 统计量 > 0 期间「冻结第 5 节 DLM 的水平更新」（规格 7.1 确认层）→ 五个生理特征 `.regressionOnly`
    ///   （没有回归块的退化为不更新），行为特征与 `vo2Max` / `walkingSpeed` 不受影响。TRAINING 与 CUSUM 冻结
    ///   互不吞并：两个 if 各自独立判断，同一个无协变量的生理特征在 TRAINING 夜可能仍因 CUSUM 冻结而 `.regressionOnly`。
    /// - LATE / WEEKEND：「正常更新」→ `.all`。
    /// - EXOGENOUS / TRANSIENT_IMMUNE 不改掩码：它们通过 `observationValue` 把 HRV/RHR 置 nil 起作用，
    ///   缺失观测自然不更新 β（规格 5.2「HRV/RHR 观测视为缺失，不更新 β」）。
    /// - 协变量统计量未建立 → `.none` 的规则在 `step` 里（本方法没有 `regressors` 参数）；已建立而缺列时掩码不变、在 `step` 里边缘化。
    public static func mask(key: FeatureKey, labels: Set<ContextLabel>, cusumFrozen: Bool) -> UpdateMask {
        // 阶段 7 Task 15：ALTITUDE 同 TRAVEL（排出水平更新，R-P7-24）。
        if labels.contains(.travel) || labels.contains(.altitude) { return UpdateMask.none }
        var result: UpdateMask = .all
        if labels.contains(.training), EngineParameters.FeatureModel.covariateFeatureKeys.contains(key) {
            result = .regressionOnly
        }
        if cusumFrozen, EngineParameters.FeatureModel.cusumFrozenFeatureKeys.contains(key) {
            result = .regressionOnly
        }
        return result
    }

    /// 从 `FeatureRow` 取该特征的观测值。
    ///
    /// - recovery 四字段（lnRMSSD、sleepRHR、spo2、skinTemp）：`!isScored` 一律 nil（规格 5.7「SCORED 才入模」）。
    /// - lnRMSSD、sleepRHR：另在 EXOGENOUS / TRANSIENT_IMMUNE 标签下返回 nil。规格 5.2 原文只对 EXOGENOUS
    ///   写「HRV/RHR 观测视为缺失」；TRANSIENT_IMMUNE（规格 5.2 第 121 行）原文只说「不进长期层、不更新 β」，
    ///   没有明说观测本身缺失。本任务把两者同等处理（视为缺失），是对契约的扩大，理由：
    ///   (a) 长期层（Task 12）读的就是 `FeatureFilterState.dlm`，「不进长期层」在滤波器层面只能落实为
    ///   「该夜不更新 DLM 的任何块」，置 nil 与 `.none` 掩码的 DLM 结果逐位相同（R-3-6：`.none` 与缺失同形）；
    ///   两者只差计数——置 nil 让该夜不计 `scoredNightCount`、`consecutiveMissing` 加一，这对规格 5.6 的
    ///   前 14 夜经验均值与 ≥30/≥90 夜的重估/准入门槛是保守的一侧（免疫反应夜的 HRV/RHR 不是基线生理）。
    ///   (b) R-8-4 让 R3 的回溯改标只进 `snapshot.relabels`、不回溯重跑 DLM，正向推进时 `relabels[t]` 在
    ///   第 t 天恒为 nil，所以 TRANSIENT_IMMUNE 只在非正向路径（带着旧 `relabels` 重跑某一天）才会到达
    ///   这里，线上几乎不触发，差异主要是理论上的。
    /// - 睡眠字段（呼吸率、TST、入睡钟点）与 Apple 日聚合字段不受打分状态与标签影响（规格 5.2「睡眠字段照常记录」）。
    /// - 单位（R-4-7）：totalSleepTime 为**分钟**；sleepOnsetShift 为周期时区下**距正午的小时数**。
    ///   Task 13 的周均值与 Task 4 的先验、噪声都按这两个单位。
    public static func observationValue(key: FeatureKey, row: FeatureRow) -> Double? {
        switch key {
        case .lnRMSSD:
            guard row.isScored, !hidesAutonomicChannels(row.labels) else { return nil }
            return row.lnRMSSD
        case .sleepRHR:
            guard row.isScored, !hidesAutonomicChannels(row.labels) else { return nil }
            return row.sleepRHR
        case .spo2:
            return row.isScored ? row.spo2 : nil
        case .skinTemp:
            return row.isScored ? row.skinTemp : nil
        case .respiratoryRate:
            return row.respiratoryRate
        case .totalSleepTime:
            // 秒 → 分钟（规格 5.6 观测噪声初值「TST 33 min」）
            return row.totalSleepTime.map { $0 / EngineParameters.FeatureModel.secondsPerMinute }
        case .sleepOnsetShift:
            return sleepOnsetHoursFromNoon(row: row)
        case .steps:
            return row.steps
        case .walkingSpeed:
            return row.walkingSpeed
        case .vo2Max:
            // 仅当日有新估计时非 nil（稀疏观测，规格 4.2）
            return row.vo2Max
        case .standHours:
            return row.standHours
        case .walkingHeartRate:
            // 阶段 7 Task 18：高温日已由 `FeatureRowBuilder` 置 nil；不看打分与标签（白天的 Apple 量）
            return row.walkingHeartRate
        case .heartRateRecovery:
            return row.heartRateRecovery
        }
    }

    // MARK: - 私有

    /// 规格 5.2：EXOGENOUS（R1 单夜外源扰动）让 HRV/RHR 观测视为缺失；TRANSIENT_IMMUNE（R3 事后改标）本任务
    /// 同等处理，理由见 `observationValue` 文档。
    /// 阶段 7 Task 15：FEELING_UNWELL 同 TRANSIENT_IMMUNE（R-P7-25：长期层与 β 按缺失）。
    private static func hidesAutonomicChannels(_ labels: Set<ContextLabel>) -> Bool {
        labels.contains(.exogenous) || labels.contains(.transientImmune) || labels.contains(.feelingUnwell)
    }

    /// 观测噪声方差倍数只作用于 HRV 与 RHR。规格 5.6（慢波 <30 min 的 HRV ×4）与 5.7（校准期 HRV/RHR ×4）
    /// 的判定已由 `FeatureRow` 算好（HRV 可叠加为 ×16），这里只按特征选取。
    private static func noiseMultiplier(key: FeatureKey, row: FeatureRow, nightSource: NightSource) -> Double {
        switch key {
        case .lnRMSSD: row.hrvNoiseMultiplier(nightSource: nightSource)
        case .sleepRHR: row.rhrNoiseMultiplier
        default: 1
        }
    }

    /// 入睡钟点（小时），以周期时区的**正午**为零点：23:00 → 11.0，00:30 → 12.5，03:00 → 15.0（R-4-7）。
    ///
    /// 规格 5.1 把「入睡时刻」当行为特征建局部水平 + 工作日项；DLM 的水平就是个人典型入睡钟点，
    /// `d_t` 就是当夜带符号的入睡偏移（小时），与 `CovariateBuilder.bedtimeShiftHours` 同单位。
    /// 钟点取周期时区的本地日内秒数（`Calendar.localSecondsOfDay`，与 `Calendar.deterministic(offset:)` 的
    /// 时/分/秒换算逐位相同、不构造日历；全局约束：引擎内不用 `Calendar.current`）；忽略亚秒部分。
    private static func sleepOnsetHoursFromNoon(row: FeatureRow) -> Double? {
        guard let onset = row.sleepOnset else { return nil }
        let secondsOfDay = Calendar.localSecondsOfDay(onset, offset: row.timezoneOffset)
        let day = EngineParameters.Covariates.secondsPerDay
        // 先加一整天再取余，保证钟点早于锚点（凌晨到正午）时结果仍落在 [0, 86400)
        let sinceNoon = (secondsOfDay - EngineParameters.FeatureModel.sleepOnsetDayAnchor + day)
            .truncatingRemainder(dividingBy: day)
        return sinceNoon / EngineParameters.Covariates.secondsPerHour
    }
}
