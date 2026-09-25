import Foundation

/// 实验分析（规格 9.3 推断；阶段 4 计划 Task 9）：单元表与引擎输出的纯函数，不读时钟、不用随机源，同一输入逐位同一结果，
/// 与单元的传入顺序无关（先按 (plannedStart, sessionID, readingIndex) 排序）。
///
/// **模型**（主结局 = 自评；次要 = 段心率抬升、远端当夜 d）。行 = 合格（`UnitEligibility`，分析时的最新标签与急性候选）且有该结局的单元：
/// - 处理列 t = [W − p_w, I − p_i, (W − p_w)(I − p_i)]；p 取单元自己的记录，p 为 nil / 0 / 1（不在实验里或已固定）或水平缺失时该列取 0；
///   k = 0 的走动列恒 0（它前面没有走动段）。
/// - 协变量 g = [1, isFirst, carry_w, carry_i, ȳprev, tier, rest]（见 `DesignColumn`）：carry = 上一单元的处理列值；
///   ȳprev = 前一个有结局的日的均值 − 当日之前全部结局的均值（只用严格更早的日：处理前变量）；tier Go 0 … Recover 3（缺失 1）；
///   rest = 会话当地日是否休息日，替代规格的「星期几」6 个哑变量（n = 60 时 6 列吃掉 10% 自由度；随机化下星期只影响精度）。
///   「曝光代理」不需要：读段是用户自己开始的，曝光恒为 1（规格 9.2）。
/// - 裁定（纠正规格 9.2 的一句推理）：坡度档与上下文标签**不会**混淆主效应——臂的分配与它们独立（p 固定、不看任何状态）。
///   它们进 g 是为了精度；「调节」是异质性问题，放次要分析、因子 n ≥ 150 才出、永不驱动回写。
/// - 估计与方差见 `CenteredRegression`（OLS + 按日聚合 Newey–West 滞后 7 天 + n/(n−q)）；区间见 `ConfidenceSequence`（n* = 60）。
///
/// **输出**：自评出四态（`FactorState`：有帮助、可能反效果、大概没差别、还在观察，阶段 7 Task 9），心率、远端与自评的敏感性分析只报方向
///（`EffectDirection`）；交互只报告。「近 4 周」重拟见 `recentWindow`；有效性门见 `AttritionDiagnostics`（阶段 7 Task 8）。
/// 远端（日级）：按周期聚合合格单元，暴露 = 当日各单元处理列的均值，结局 = 其后一个周期的 ln rMSSD `deviationFromLevel`，
/// g = [1, 当晨 d, tier, rest]，同一 HAC 与置信序列（n = 暴露非 0 的日数）。
public enum ExperimentAnalyzer {
    public static let displayThreshold = ExperimentConstants.Analysis.displayThreshold
    public static let moderatorThreshold = ExperimentConstants.Analysis.moderatorThreshold
    public static let hacLagDays = ExperimentConstants.Analysis.hacLagDays
    public static let recentWindowDays = ExperimentConstants.Analysis.recentWindowDays
    public static let recentMinimumUnits = ExperimentConstants.Analysis.recentMinimumUnits

    /// 单元级模型的列（自评、心率）。顺序即丢列顺序：截距、处理列、交互、协变量。
    static let unitColumns: [DesignColumn] = [
        .intercept, .treatment(.walkLength), .treatment(.readingInterval), .interaction,
        .isFirst, .carry(.walkLength), .carry(.readingInterval), .previousOutcome, .tier, .restDay,
    ]
    /// 远端日级模型的列。
    static let distalColumns: [DesignColumn] = [
        .intercept, .treatment(.walkLength), .treatment(.readingInterval), .morningDeviation, .tier, .restDay,
    ]

    public static func analyze(_ inputs: AnalysisInputs, asOf: Date) -> ExperimentAnalysis {
        let prepared = prepare(inputs)
        let ratingRows = unitRows(prepared, outcome: .rating)
        let attrition = attritionDiagnostics(prepared)
        let rating = outcomeAnalysis(.rating, rows: ratingRows, columns: unitColumns, attrition: attrition)
        let heartRate = outcomeAnalysis(.heartRate, rows: unitRows(prepared, outcome: .heartRate), columns: unitColumns)
        let distal = outcomeAnalysis(.distalHRV, rows: distalRows(prepared, inputs: inputs), columns: distalColumns)
        let sensitivity = outcomeAnalysis(
            .ratingSensitivity, rows: unitRows(prepared, outcome: .ratingSensitivity), columns: unitColumns
        )
        let moderators = rating.map {
            moderatorEstimates(rows: ratingRows, mainFit: $0.fit, alcoholAvailable: inputs.alcoholAnswers != nil)
        } ?? []
        return ExperimentAnalysis(
            asOf: asOf,
            totalUnits: inputs.units.count,
            eligibleUnits: prepared.reduce(0) { $0 + ($1.eligible ? 1 : 0) },
            rating: rating?.analysis,
            heartRate: heartRate?.analysis,
            distal: distal?.analysis,
            moderators: moderators,
            ratingSensitivity: sensitivity?.analysis,
            attrition: attrition,
            analysisTag: Experiment.analysisTag
        )
    }

    // MARK: - 一个结局

    /// 一个结局的分析与它的全程拟合（调节分析要复用全程拟合里的因子 n）。没有任何行时为 nil。
    /// `attrition`：有效性门（只有主结局自评用它出态；缺键 = 不挡）。
    static func outcomeAnalysis(
        _ kind: OutcomeKind, rows: [AnalysisRow], columns: [DesignColumn],
        attrition: [ExperimentFactor: AttritionDiagnostics] = [:]
    ) -> (analysis: OutcomeAnalysis, fit: CenteredRegression.Fit)? {
        guard !rows.isEmpty else { return nil }
        let fit = CenteredRegression.fit(rows: rows[...], columns: columns, lag: hacLagDays)
        var main: [ExperimentFactor: FactorEstimate] = [:]
        for factor in ExperimentFactor.allCases {
            main[factor] = factorEstimate(fit, column: .treatment(factor), factor: factor)
        }
        let interaction = columns.contains(.interaction) ? factorEstimate(fit, column: .interaction, factor: nil) : nil
        // 近 4 周先算：四态的方向性结论要看它（阶段 7 Task 9）。
        let window = recentWindow(rows: rows, columns: columns, main: main)
        var states: [ExperimentFactor: FactorState] = [:]
        var directions: [ExperimentFactor: EffectDirection] = [:]
        for factor in ExperimentFactor.allCases {
            let n = fit.nonzeroCount(.treatment(factor))
            switch kind {
            case .rating:
                states[factor] = state(
                    estimate: main[factor], n: n, days: fit.dayCount,
                    attrition: attrition[factor], decaying: window.decaying[factor] == true
                )
            case .heartRate, .distalHRV, .ratingSensitivity:
                directions[factor] = direction(estimate: main[factor], n: n, days: fit.dayCount)
            }
        }
        let analysis = OutcomeAnalysis(
            outcome: kind,
            n: rows.count,
            main: main,
            interaction: interaction,
            states: states,
            directions: directions,
            recent: window.recent,
            decaying: window.decaying,
            droppedColumns: fit.dropped.map(\.name),
            status: fit.status,
            latestUnitStart: latestUnitStart(rows)
        )
        return (analysis, fit)
    }

    /// 每个因子：该处理列非 0 的行里最晚的单元起点（`OutcomeAnalysis.latestUnitStart`；没有这样的行缺键）。
    /// 与处理列的 n 同一口径——处理列为 0 的行（k = 0 的走动、跳过或已固定的单元）对该因子的估计不带新信息。
    static func latestUnitStart(_ rows: [AnalysisRow]) -> [ExperimentFactor: Date] {
        var latest: [ExperimentFactor: Date] = [:]
        for factor in ExperimentFactor.allCases {
            latest[factor] = rows.filter { $0.treatment(factor) != 0 }.map(\.latestStart).max()
        }
        return latest
    }

    /// 一个处理系数的估计：β̂、SE = √V_jj、置信序列 β̂ ∓ m(n)·SE（n = 该列非 0 的行数）、固定 n 的 β̂ ∓ 1.96·SE。
    /// 列被丢弃、拟合非 `fitted`、V_jj 为负或任何值非有限时为 nil。
    static func factorEstimate(_ fit: CenteredRegression.Fit, column: DesignColumn, factor: ExperimentFactor?) -> FactorEstimate? {
        guard let coefficient = fit.coefficient(column), coefficient.nonzero >= 1, coefficient.variance >= 0 else { return nil }
        let se = coefficient.variance.squareRoot()
        let halfWidth = ConfidenceSequence.multiplier(n: coefficient.nonzero) * se
        let fixedHalfWidth = ExperimentConstants.Analysis.fixedNQuantile * se
        let estimate = FactorEstimate(
            factor: factor,
            n: coefficient.nonzero,
            estimate: coefficient.estimate,
            standardError: se,
            csLower: coefficient.estimate - halfWidth,
            csUpper: coefficient.estimate + halfWidth,
            fixedNLower: coefficient.estimate - fixedHalfWidth,
            fixedNUpper: coefficient.estimate + fixedHalfWidth
        )
        let values = [estimate.estimate, se, estimate.csLower, estimate.csUpper, estimate.fixedNLower, estimate.fixedNUpper]
        return values.allSatisfy(\.isFinite) ? estimate : nil
    }

    /// 四态（规格 9.3；阶段 7 Task 9，裁定 R-P7-11）。门：n < 60 或没有估计 → 还在观察（不带原因）；回归里有单元的日历日 < 56 →
    /// 还在观察（`.notEnoughDays`：簇太少时滞后 7 天的 Newey–West 严重低估方差，零假设模拟里误报到 11%，裁定 R4-9-1）；
    /// 有效性门挡下 → 还在观察（`.attrition`，裁定 R-P7-10）。之后：置信序列下界 > 0 → 有帮助；上界 < 0 → 可能反效果；近 4 周在衰减时
    /// 这两个方向性结论改为还在观察（`.decaying`）；整个落在 (−0.5, +0.5) 内 → 大概没差别（衰减不挡它：零效应下「近窗反号或不到一半」
    /// 本身就是常态，裁定 R-P7-B7）；否则还在观察。helps 与「在 (0, 0.5) 内」同时成立时取 helps（正向优先，规格 9.3 三态原意）。
    static func state(
        estimate: FactorEstimate?, n: Int, days: Int, attrition: AttritionDiagnostics? = nil, decaying: Bool = false
    ) -> FactorState {
        let needed = displayThreshold
        guard n >= needed, let estimate else { return .observing(n: n, needed: needed) }
        guard days >= ExperimentConstants.Analysis.minimumClaimDays else {
            return .observing(n: n, needed: needed, reason: .notEnoughDays)
        }
        if attrition?.blocksConclusion == true {
            return .observing(n: n, needed: needed, reason: .attrition)
        }
        if estimate.csLower > 0 || estimate.csUpper < 0 {
            if decaying { return .observing(n: n, needed: needed, reason: .decaying) }
            return estimate.csLower > 0 ? .helps : .noDifferenceOrHarm
        }
        let margin = ExperimentConstants.Equivalence.margin
        if estimate.csLower > -margin && estimate.csUpper < margin { return .probablyNoDifference }
        return .observing(n: n, needed: needed)
    }

    /// 次要结局的方向：与三态同两道门槛（n ≥ 60、有单元的日 ≥ 56）与同一置信序列定号。
    // 裁定值，规格未给：简报只说「CS 定号」；门槛与三态一致，避开渐近置信序列在簇少时的偏窄。
    static func direction(estimate: FactorEstimate?, n: Int, days: Int) -> EffectDirection {
        guard n >= displayThreshold, days >= ExperimentConstants.Analysis.minimumClaimDays, let estimate else { return .unclear }
        if estimate.csLower > 0 { return .higher }
        if estimate.csUpper < 0 { return .lower }
        return .unclear
    }

    // MARK: - 非平稳（规格 9.3「每 28 天做一次分窗检验」）

    /// 首末跨度（末日 − 首日）≥ 56 天且最后 28 个日历日（含末日）有 ≥ 15 行时，在这些行上重拟同一模型（ȳprev 等协变量沿用
    /// 全程建行的值）。不满足则两者都空（「不判」）。「近期」以最后一个有结局的日为锚，不读时钟。
    static func recentWindow(
        rows: [AnalysisRow], columns: [DesignColumn], main: [ExperimentFactor: FactorEstimate]
    ) -> (recent: [ExperimentFactor: FactorEstimate], decaying: [ExperimentFactor: Bool]) {
        guard let first = rows.map(\.dayIndex).min(), let last = rows.map(\.dayIndex).max(),
              last - first >= ExperimentConstants.Analysis.recentMinimumSpanDays else { return ([:], [:]) }
        let windowStart = last - (recentWindowDays - 1)
        let window = rows.filter { $0.dayIndex >= windowStart }
        guard window.count >= recentMinimumUnits else { return ([:], [:]) }
        let fit = CenteredRegression.fit(rows: window[...], columns: columns, lag: hacLagDays)
        var recent: [ExperimentFactor: FactorEstimate] = [:]
        var decaying: [ExperimentFactor: Bool] = [:]
        for factor in ExperimentFactor.allCases {
            guard let estimate = factorEstimate(fit, column: .treatment(factor), factor: factor) else { continue }
            recent[factor] = estimate
            if let full = main[factor] {
                decaying[factor] = isDecaying(full: full.estimate, recent: estimate.estimate)
            }
        }
        return (recent, decaying)
    }

    /// 衰减 ⇔ 近窗估计与全程反号，或绝对值不到全程的一半（`ExperimentConstants.Analysis.decayRatio`）。
    static func isDecaying(full: Double, recent: Double) -> Bool {
        sign(recent) != sign(full) || abs(recent) < ExperimentConstants.Analysis.decayRatio * abs(full)
    }

    private static func sign(_ x: Double) -> Int {
        x > 0 ? 1 : (x < 0 ? -1 : 0)
    }
}
