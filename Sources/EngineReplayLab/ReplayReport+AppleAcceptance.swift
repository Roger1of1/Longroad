import Foundation
import ModelEngine

/// 第 24 节的 AJ 表（阶段 7 车道 I T33a）：按车道 I 计划 T33 的预注册逐条判定。
///
/// - (ii) 模型：Apple 口径协变量已建立的天 ≥ 90%、睡眠 RHR 入滤波的天 ≥ 70%、Series 12 组 ln rMSSD 入滤波的天 ≥ 70%（分母 = 引擎运行的天）。
///   (ii′)（裁定 R-P7-I21，看过调参种子之后、跑留出之前的修订）：两条入滤波改按戴表的夜归一——入滤波的夜 ÷ 戴表的夜 ≥ 85%。
///   原 (ii) 的两行照样出、照样判，不删。
/// - (iii) 硬预算按性别：红色 ≤ 3.00（留出 ≤ 3.15）、无意义推送 ≤ 6.0、长期层 ≤ 2 / 激活人年；同一性别的 WHOOP 口径（同一引擎）已超的
///   那一项，对 Apple 的约束改为「不高于同性别 WHOOP 值」（裁定 R-P7-I20）。
/// - (i)「WHOOP 口径逐字节不变」要与第 23 节逐行比对，不在生成段里判；(iv) 留出种子由 `apple-holdout` 的同一张表判。
extension ReplayReport {

    static func appleAcceptanceTable(_ results: ReplayResults, isHoldout: Bool) -> String {
        func covariates(_ outcomes: [UserOutcome]) -> CovariateTally {
            outcomes.compactMap { $0.covariates[.appleNull] }.reduce(CovariateTally(), +)
        }
        func verdict(_ passed: Bool?) -> String {
            switch passed {
            case true?: "过"
            case false?: "**不过**"
            case nil: "—"
            }
        }
        var rows: [[String]] = []

        // (ii) 模型
        let all = covariates(results.outcomes)
        let established = share(all.engineDays - all.unestablishedDays, of: all.engineDays)
        let rhrEntered = share(all.rhrUpdates, of: all.engineDays)
        let series12 = covariates(results.outcomes.filter { $0.appleDevice == .series12 })
        let hrvEntered = share(series12.hrvUpdates, of: series12.engineDays)
        let wornAll = results.appleCoverage.total.worn
        let wornSeries12 = results.appleCoverage.byDevice[.series12]?.worn ?? 0
        for (title, value, floor) in [
            ("(ii) 协变量已建立的天（全体）", established, 0.90),
            ("(ii) 睡眠 RHR 入滤波的天（全体）", rhrEntered, 0.70),
            ("(ii) ln rMSSD 入滤波的天（\(AppleDeviceClass.series12.title)）", hrvEntered, 0.70),
            ("(ii′) 睡眠 RHR 入滤波的夜 ÷ 戴表的夜（全体；R-P7-I21）", share(all.rhrUpdates, of: wornAll), 0.85),
            ("(ii′) ln rMSSD 入滤波的夜 ÷ 戴表的夜（\(AppleDeviceClass.series12.title)；R-P7-I21）", share(series12.hrvUpdates, of: wornSeries12), 0.85),
        ] {
            rows.append([title, "≥ " + percent(floor), percent(value), verdict(value.map { $0 >= floor })])
        }

        // (iii) 硬预算，按性别
        for check in appleBudgetChecks(results, isHoldout: isHoldout) {
            rows.append([check.title, check.constraint, fixed(check.value), verdict(check.passed)])
        }
        return table(["条目", "约束", "Apple 口径", "判定"], rows) + "\n"
            + "(i)「WHOOP 口径逐字节不变」与第 23 节的 W 列逐行比对，(iv) 留出种子看 `apple-holdout` 的同一张表（红色预算放宽到 3.15）。"
            + "(ii′) 是看过调参种子之后的修订（R-P7-I21：原 (ii) 的分母含没戴表的夜，Series 12 戴表的夜只有约 77%），原 (ii) 照判、不删；"
            + "合入要 (i)、(ii) 或 (ii′)、(iii)、(iv) 都过；(iii) 或 (iv) 不过转应急网格（CUSUM 阈值倍数 × 校准夜，预注册见计划 T33）。\n\n"
    }

    /// (iii) 的一行：按性别的一项硬预算。
    struct AppleBudgetCheck {
        let title: String
        let constraint: String
        let value: Double?
        let passed: Bool?
    }

    /// (iii) 硬预算，按性别：红色 ≤ 3.00（留出 ≤ 3.15）、无意义推送 ≤ 6.0、长期层 ≤ 2 / 激活人年；同一性别的 WHOOP 口径已超的那一项改为
    ///「不高于同性别 WHOOP」（R-P7-I20）。第 24、27 节的 AJ 表、第 35 节的 (a) 与第 36 节的三行共用；`appleScenario` 是 Apple 口径的空跑
    ///（缺省 `.appleNull`；第 36 节传 L∅ / L0 / L1 各自的空跑）。
    static func appleBudgetChecks(
        _ results: ReplayResults, isHoldout: Bool, appleScenario: ReplayScenario = .appleNull
    ) -> [AppleBudgetCheck] {
        func null(_ outcomes: [UserOutcome], _ scenario: ReplayScenario) -> NullTally {
            outcomes.compactMap { $0.nullTallies[scenario] }.reduce(NullTally(), +)
        }
        func pushes(_ tally: NullTally) -> Double? {
            let red = NullTally.rate(tally.redEvents, perDays: tally.cusumDays) ?? 0
            let weeks = NullTally.rate(tally.findingWeeks, perDays: tally.behaviorDays) ?? 0
            return tally.days > 0 ? red + weeks : nil
        }
        let redBudget = isHoldout ? 3.15 : 3.00
        let groups: [(title: String, outcomes: [UserOutcome])] = [
            (title: "男", outcomes: results.outcomes.filter { $0.cohort == .male }),
            (title: "女", outcomes: results.outcomes.filter { $0.cohort != .male }),
        ]
        var checks: [AppleBudgetCheck] = []
        for group in groups where !group.outcomes.isEmpty {
            let whoop = null(group.outcomes, .null)
            let apple = null(group.outcomes, appleScenario)
            let metrics: [(name: String, budget: Double, whoop: Double?, apple: Double?)] = [
                (name: "红色事件 / 激活人年", budget: redBudget,
                 whoop: NullTally.rate(whoop.redEvents, perDays: whoop.cusumDays),
                 apple: NullTally.rate(apple.redEvents, perDays: apple.cusumDays)),
                (name: "无意义推送 / 人年", budget: 6.0, whoop: pushes(whoop), apple: pushes(apple)),
                (name: "长期层发现 / 激活人年", budget: 2.0,
                 whoop: NullTally.rate(whoop.longTermTotal, perDays: whoop.longTermDays),
                 apple: NullTally.rate(apple.longTermTotal, perDays: apple.longTermDays)),
            ]
            for metric in metrics {
                // R-P7-I20：WHOOP 同性别已超预算的那一项，约束换成「不高于 WHOOP」。
                let whoopExceeds = (metric.whoop ?? 0) > metric.budget
                let limit = whoopExceeds ? (metric.whoop ?? metric.budget) : metric.budget
                let constraint = whoopExceeds
                    ? "≤ WHOOP 同性别 " + fixed(metric.whoop) + "（预算 " + fixed(metric.budget) + " 已被 WHOOP 超过）"
                    : "≤ " + fixed(metric.budget)
                checks.append(AppleBudgetCheck(
                    title: "(iii) \(group.title)：\(metric.name)", constraint: constraint, value: metric.apple,
                    passed: metric.apple.map { $0 <= limit }
                ))
            }
        }
        return checks
    }
}
