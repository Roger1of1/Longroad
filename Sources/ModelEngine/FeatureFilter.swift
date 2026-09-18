import Foundation
import VitalsCore

/// 把 `DiscountDLM` 包成「一个特征一天一步」。
///
/// 职责（规格 5.2、5.6、5.7）：
/// 1. 从 `FeatureRow` 取该特征的观测（标签与打分状态可把它置 nil）；
/// 2. 按键、标签与 CUSUM 冻结信号决定更新掩码（R-6-1），协变量缺失时对有回归块的特征降为不入滤波；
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
    /// 观测缺失、TRAVEL、未打分、协变量缺失都返回非 nil 的 `DLMStep`（缺失时 `innovation == nil`），
    /// 因为 DLM 仍要按日历推进（后验 = 折扣后的先验，规格 5.1「缺失日跳过更新、后验等于先验、保留日历索引」）。
    ///
    /// `regressors` 为 nil 等同于 `Regressors(values: nil, indicator: 0, phase: nil)`：
    /// Task 14 总是传 `CovariateBuilder.regressors(rows:at:profile:)` 的返回值（R-5-1 后不再是 Optional），
    /// nil 只给没有协变量构建器的调用方（测试）用。
    public static func step(
        _ state: inout FeatureFilterState,
        key: FeatureKey,
        spec: DLMSpec,
        row: FeatureRow,
        regressors: Regressors?,
        cusumFrozen: Bool
    ) -> DLMStep? {
        let dimension = spec.stateDimension
        guard state.dlm.mean.count == dimension,
              state.dlm.covariance.count == dimension * dimension else { return nil }

        // 局部变量不与同名静态方法同名（`var mask = mask(...)` 是「变量在自身初值中使用」的编译错误）。
        var updateMask = mask(key: key, labels: row.labels, cusumFrozen: cusumFrozen)
        let regressionColumns = regressionCount(in: spec)
        let regressorValues: [Double]
        if regressionColumns == 0 {
            // 该特征没有回归块（呼吸率、皮温、SpO2、行为特征等），协变量与它无关，传空向量。
            // 即使 `regressors.values` 非 nil 也走这一分支：Task 14 把同一份 Regressors「原样」传给全部
            // 11 个键（契约修订第 5 条），values 是否可用只对有回归块的特征有意义（审查发现 1）。
            regressorValues = []
        } else if let values = regressors?.values {
            guard values.count == regressionColumns else { return nil }
            regressorValues = values
        } else {
            // R-6-1 第四条：协变量缺失（前一日 strain、当夜 TST 或 bedtimeShift 任一缺失，R-5-1 让 values 整体为 nil）
            // 且特征有回归块 → 该夜不入滤波（.none），后验 = 折扣后的先验。零向量只为满足 DLM 对回归项长度的要求，
            // 让一步预测 f = 水平 + 其它块、Q 不含 β 的不确定性。
            // 与规格 5.6「前 14 个 SCORED 夜只累积；第 15 夜起用前 14 夜经验均值替换先验均值」一致：
            // 60 日 z 化与 28 日中位入睡都要 ≥14 个值（R-5-2），前 14 夜协变量天然缺失。
            regressorValues = Array(repeating: 0, count: regressionColumns)
            updateMask = UpdateMask.none
        }

        let value = observationValue(key: key, row: row)
        let observation = DLMObservation(
            value: value,
            regressors: regressorValues,
            indicator: regressors?.indicator ?? 0,
            phase: regressors?.phase,
            noiseMultiplier: noiseMultiplier(key: key, row: row)
        )
        // 规格 5.7：硬件更换后水平项过程噪声临时 ×10 持续 14 天。倍数由 DiscountDLM 施加到第一块（R-3-1）。
        let processNoiseMultiplier = state.hardwareChangeDaysRemaining > 0
            ? EngineParameters.hardwareChangeProcessNoiseMultiplier
            : 1.0

        let result = DiscountDLM.step(
            &state.dlm,
            spec: spec,
            observation: observation,
            mask: updateMask,
            processNoiseMultiplier: processNoiseMultiplier
        )

        // 倒计时按日历天走：缺失日也算一天。规格说的是「持续 14 天」，不是「14 个观测」。
        if state.hardwareChangeDaysRemaining > 0 {
            state.hardwareChangeDaysRemaining -= 1
        }
        // 连续缺失以「该特征本行有没有可用观测」计：EXOGENOUS 把 HRV 置 nil、未打分、占位行都算缺失；
        // TRAVEL 与协变量缺失的夜观测在、只是不入滤波，不算缺失。供 ColdStartGate.resetKind(consecutiveMissingDays:)。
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
    /// - 协变量缺失 → `.none` 的规则在 `step` 里（本方法没有 `regressors` 参数）。
    public static func mask(key: FeatureKey, labels: Set<ContextLabel>, cusumFrozen: Bool) -> UpdateMask {
        if labels.contains(.travel) { return UpdateMask.none }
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
        }
    }

    // MARK: - 私有

    /// 规格 5.2：EXOGENOUS（R1 单夜外源扰动）让 HRV/RHR 观测视为缺失；TRANSIENT_IMMUNE（R3 事后改标）本任务
    /// 同等处理，理由见 `observationValue` 文档。
    private static func hidesAutonomicChannels(_ labels: Set<ContextLabel>) -> Bool {
        labels.contains(.exogenous) || labels.contains(.transientImmune)
    }

    /// 观测噪声方差倍数只作用于 HRV 与 RHR。规格 5.6（慢波 <30 min 的 HRV ×4）与 5.7（校准期 HRV/RHR ×4）
    /// 的判定已由 `FeatureRow` 算好（HRV 可叠加为 ×16），这里只按特征选取。
    private static func noiseMultiplier(key: FeatureKey, row: FeatureRow) -> Double {
        switch key {
        case .lnRMSSD: row.hrvNoiseMultiplier
        case .sleepRHR: row.rhrNoiseMultiplier
        default: 1
        }
    }

    /// regression 块的总列数；没有回归块返回 0。
    private static func regressionCount(in spec: DLMSpec) -> Int {
        spec.blocks.reduce(0) { total, block in
            if case .regression(let count, _) = block { return total + count }
            return total
        }
    }

    /// 入睡钟点（小时），以周期时区的**正午**为零点：23:00 → 11.0，00:30 → 12.5，03:00 → 15.0（R-4-7）。
    ///
    /// 规格 5.1 把「入睡时刻」当行为特征建局部水平 + 工作日项；DLM 的水平就是个人典型入睡钟点，
    /// `d_t` 就是当夜带符号的入睡偏移（小时），与 `CovariateBuilder.bedtimeShiftHours` 同单位。
    /// 用 `Calendar.deterministic(offset:)` 取钟点（全局约束：引擎内不用 `Calendar.current`）；忽略亚秒部分。
    private static func sleepOnsetHoursFromNoon(row: FeatureRow) -> Double? {
        guard let onset = row.sleepOnset else { return nil }
        let calendar = Calendar.deterministic(offset: row.timezoneOffset)
        let parts = calendar.dateComponents([.hour, .minute, .second], from: onset)
        // 分三步写：三个 `?? 0` 叠在一个表达式里会让类型检查器超时（Task 5 实测 Swift 6.2.4）。
        let hours: Int = parts.hour ?? 0
        let minutes: Int = parts.minute ?? 0
        let seconds: Int = parts.second ?? 0
        let secondsOfDay = TimeInterval(hours * 3600 + minutes * 60 + seconds)
        let day = EngineParameters.Covariates.secondsPerDay
        // 先加一整天再取余，保证钟点早于锚点（凌晨到正午）时结果仍落在 [0, 86400)
        let sinceNoon = (secondsOfDay - EngineParameters.FeatureModel.sleepOnsetDayAnchor + day)
            .truncatingRemainder(dividingBy: day)
        return sinceNoon / EngineParameters.Covariates.secondsPerHour
    }
}
