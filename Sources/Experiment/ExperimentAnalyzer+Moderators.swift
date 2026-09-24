import Foundation

extension ExperimentAnalyzer {

    /// 调节（异质性）分析（阶段 4 计划 Task 9「调节」；规格 9.2 的调节变量与 journal 事后分层）：只对主结局，只对全程拟合里
    /// n ≥ 150 的因子。每个调节变量 m 单独拟合一次：单元模型的列 + m 本身（为精度）+ 两个因子各自的 t_j × m；报告 t_j × m 的
    /// 系数（m = 1 与 m = 0 时效应之差）与固定 n 的 95% 区间，标「探索」、永不驱动回写。
    /// 顺序：WEEKEND、TRAINING、LATE、lowTier、alcohol（只在导入过 journal 时），每个里走动在前。
    ///
    /// 取值不可知的行（`AnalysisRow.unknownModerators`：导入过 journal、但单元的分析周期没有饮酒答案——没戴 WHOOP 的占位日、导入时段
    /// 之外的日）不进该调节变量的拟合：m = 0 的参照组只收答了「否」的单元，不把「不知道」当「没喝」（阶段 4 收口遗留项）。行里的
    /// ȳprev 等协变量沿用全程建行的值（与「近 4 周」重拟同一做法）。因子门槛 n ≥ 150 按这次拟合实际用的行判；行全部可知时
    /// 就是全程拟合里的 n，与原先逐位相同。主效应拟合不受影响（它不看调节变量）。
    static func moderatorEstimates(rows: [AnalysisRow], mainFit: CenteredRegression.Fit, alcoholAvailable: Bool) -> [ModeratorEstimate] {
        let factors = ExperimentFactor.allCases.filter { mainFit.nonzeroCount(.treatment($0)) >= moderatorThreshold }
        guard !factors.isEmpty else { return [] }
        var estimates: [ModeratorEstimate] = []
        for moderator in AnalysisModerator.allCases where moderator != .alcohol || alcoholAvailable {
            let known = rows.filter { !$0.unknownModerators.contains(moderator) }
            let columns = unitColumns + [.moderator(moderator)] + ExperimentFactor.allCases.map { .treatmentByModerator($0, moderator) }
            let fit = CenteredRegression.fit(rows: known[...], columns: columns, lag: hacLagDays)
            for factor in factors where fit.nonzeroCount(.treatment(factor)) >= moderatorThreshold {
                guard let coefficient = fit.coefficient(.treatmentByModerator(factor, moderator)), coefficient.variance >= 0 else { continue }
                let halfWidth = ExperimentConstants.Analysis.fixedNQuantile * coefficient.variance.squareRoot()
                let lower = coefficient.estimate - halfWidth
                let upper = coefficient.estimate + halfWidth
                guard coefficient.estimate.isFinite, lower.isFinite, upper.isFinite else { continue }
                estimates.append(ModeratorEstimate(
                    moderator: moderator.rawValue, factor: factor, estimate: coefficient.estimate, lower: lower, upper: upper, n: coefficient.nonzero
                ))
            }
        }
        return estimates
    }
}
