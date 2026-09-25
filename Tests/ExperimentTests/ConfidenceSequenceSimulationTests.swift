import Foundation
import Testing
import TestSupport
@testable import Experiment

/// 置信序列在合成数据上的 α 控制与功效（规格 13「随机化日志测试：… 置信序列在零效应合成数据上 α 控制」）。
///
/// 数据：`ExperimentSimulator`（生产的 `ExperimentPlanner` 抽臂，p = 0.5；每日 85% 概率一场会话、每场读 2–4 段；
/// 日效应 AR(1) φ = 0.3、SD 0.5，单元噪声 SD 0.85 → 日内相关约 0.26；自评 = 潜变量四舍五入截到 1–5）。
/// 分析：生产的建行（`ExperimentAnalyzer.unitRows`）与拟合（`CenteredRegression.fit`，滞后 7 天的按日聚合 Newey–West）；
/// 看的时刻是合格单元数 60, 80, …, 600（ȳprev 只用严格更早的日，所以前缀的行与全量建行的前缀逐位相同）。
///
/// **误报的口径**：产品只在因子 n ≥ 60 且回归里有单元的日 ≥ 56 时让置信序列说话（三态离开「还在观察」、次要结局给方向），
/// 所以数的是「某个看点上 `ExperimentAnalyzer.state` 给出 helps / noDifferenceOrHarm」。
///
/// 这第二道门槛（`ExperimentConstants.Analysis.minimumClaimDays`）是本测试逼出来的：1,000 条序列、只有 n ≥ 60 一道门槛时，
/// 误报率间隔因子 11.1%、走动因子 7.5%（名义 5%）；不设任何门槛时原始 CS 的「任一时刻排除 0」约 13%。误报几乎全在前几个看点：
/// 间隔因子在约 20 个日历日时 n 就到 60，日聚合后只有约 20 个簇，滞后 7 天的 Newey–West（带宽 8 天，b = 0.4）方差估计
/// 噪声极大，β̂/SE 的 SD 约 1.4–1.6（100 个单元起降到约 1.1）。加 ≥ 56 天后误报 3.3% / 4.3%，「误报有帮助」1.6% / 1.9%。
///（同一模拟把 HAC 滞后换成 0：3.2% / 1.6%——随机化下处理列的得分本就序列不相关；规格定的是滞后 7，未改。）
///
/// 规模（阶段 4 收口的慢测试门控，`TestSupport.SlowTests`）：默认套件跑缩小版（零效应 12 条、功效 20 条）；
/// `DV_SLOW_TESTS=1` 跑完整版（零效应 120 条、功效 100 条，debug 构建约半分钟）；再加 `DV_EXPERIMENT_MC_FULL=1` 跑简报的 1,000 条。
/// 判据按实际条数算：误报率 ≤ α + 3·√(α(1−α)/N)（N = 1,000 时 0.0707，即简报的 0.071；N = 120 时 0.110；N = 12 时 0.239）；
/// 「误报有帮助」单侧 ≤ α/2 + 3·√((α/2)(1−α/2)/N)。
/// 变异验证 2：把 m(n) 换成 1.96，同一口径的误报率到 25–27%，本测试转红（缩小版的 12 条只挡得住这类大错：期望 3 条、即 0.25 > 0.239，余量小）。
@Suite("置信序列的 α 控制与功效（蒙特卡洛）")
struct ConfidenceSequenceSimulationTests {
    static let alpha = ExperimentConstants.Analysis.alpha
    static var fullScale: Bool {
        ProcessInfo.processInfo.environment["DV_EXPERIMENT_MC_FULL"] == "1"
    }
    /// 缩小版的条数（默认套件）：判据同一公式，按 N 放宽。
    static let quickNullSequences = 12
    static let quickPowerSequences = 20

    static func rows(seed: UInt64, walkEffect: Double, intervalEffect: Double, outcomeUnits: Int) -> [AnalysisRow] {
        var config = ExperimentSimulator.Configuration(seed: seed)
        config.walkEffect = walkEffect
        config.intervalEffect = intervalEffect
        let simulation = ExperimentSimulator.run(config, outcomeUnits: outcomeUnits)
        return ExperimentAnalyzer.unitRows(ExperimentAnalyzer.prepare(simulation.inputs()), outcome: .rating)
    }

    static func fit(_ rows: ArraySlice<AnalysisRow>) -> CenteredRegression.Fit {
        CenteredRegression.fit(rows: rows, columns: ExperimentAnalyzer.unitColumns, lag: ExperimentAnalyzer.hacLagDays)
    }

    static func bound(_ level: Double, sequences: Int) -> Double {
        level + 3 * (level * (1 - level) / Double(sequences)).squareRoot()
    }

    @Test("零效应（缩小版 12 条）：60–600 单元每 20 个看一次，任一时刻误报的比例 ≤ α + 3 倍 MC 标准误（N = 12 → 0.239）")
    func nullCoverageQuick() throws {
        try Self.nullCoverage(sequences: Self.quickNullSequences)
    }

    @Test(
        "零效应：60–600 单元每 20 个看一次，任一时刻误报（因子 n ≥ 60 且 ≥ 56 个日时 CS 排除 0）的比例 ≤ α + 3 倍 MC 标准误（完整规模 1,000 条 → 0.071）",
        .slowGate
    )
    func nullCoverage() throws {
        try Self.nullCoverage(sequences: Self.fullScale ? 1_000 : 120)
    }

    static func nullCoverage(sequences: Int) throws {
        let looks = Array(stride(from: 60, through: 600, by: 20))
        var claimed: [ExperimentFactor: Int] = [:]
        var claimedHelps: [ExperimentFactor: Int] = [:]
        var displayedLooks = 0
        for sequence in 0..<sequences {
            let rows = Self.rows(seed: 0x0A1F_0000 &+ UInt64(sequence), walkEffect: 0, intervalEffect: 0, outcomeUnits: 600)
            try #require(rows.count >= 600)
            var crossed: Set<ExperimentFactor> = []
            var helped: Set<ExperimentFactor> = []
            for look in looks {
                let fit = Self.fit(rows.prefix(look))
                for factor in ExperimentFactor.allCases {
                    let n = fit.nonzeroCount(.treatment(factor))
                    let estimate = ExperimentAnalyzer.factorEstimate(fit, column: .treatment(factor), factor: factor)
                    if n >= ExperimentAnalyzer.displayThreshold && fit.dayCount >= ExperimentConstants.Analysis.minimumClaimDays && estimate != nil {
                        displayedLooks += 1
                    }
                    switch ExperimentAnalyzer.state(estimate: estimate, n: n, days: fit.dayCount) {
                    case .helps:
                        crossed.insert(factor)
                        helped.insert(factor)
                    case .noDifferenceOrHarm:
                        crossed.insert(factor)
                    case .observing, .probablyNoDifference:
                        // 大概没差别（阶段 7 Task 9）在零效应下是正确结论，不是误报。
                        break
                    }
                }
            }
            for factor in crossed { claimed[factor, default: 0] += 1 }
            for factor in helped { claimedHelps[factor, default: 0] += 1 }
        }
        // 28 个看点 × 2 个因子里，每条序列至少 30 个能说话（约 56 天、170 个单元起两个因子都能说话）。
        #expect(displayedLooks >= sequences * 30)
        let twoSided = Self.bound(Self.alpha, sequences: sequences)
        let oneSided = Self.bound(Self.alpha / 2, sequences: sequences)
        for factor in ExperimentFactor.allCases {
            let rate = Double(claimed[factor] ?? 0) / Double(sequences)
            let helpsRate = Double(claimedHelps[factor] ?? 0) / Double(sequences)
            #expect(rate <= twoSided, "\(factor)：\(sequences) 条里 \(claimed[factor] ?? 0) 条误报（\(rate) > \(twoSided)）")
            #expect(helpsRate <= oneSided, "\(factor)：误报「有帮助」\(helpsRate) > \(oneSided)")
        }
    }

    @Test("0.5 SD 效应（缩小版 20 条）：n = 365 时下界 > 0 的比例 ≥ 0.6")
    func powerAtThreeSixtyFiveQuick() throws {
        try Self.power(sequences: Self.quickPowerSequences)
    }

    @Test("0.5 SD 效应：n = 365 时下界 > 0 的比例 ≥ 0.6（功效健全性）", .slowGate)
    func powerAtThreeSixtyFive() throws {
        try Self.power(sequences: Self.fullScale ? 1_000 : 100)
    }

    /// 潜变量总 SD = √(0.5² + 0.85²) ≈ 0.99；两因子各 +0.5。各因子在自己的 n 首次 ≥ 365 的那一刻看。
    /// 预期（连续结局）Φ(0.5 / (2σ/√365) − m(365)) ≈ Φ(4.8 − 3.18) ≈ 0.95；取整与协变量略降，判据 0.6 留足余量。
    static func power(sequences: Int) throws {
        var detected: [ExperimentFactor: Int] = [:]
        for sequence in 0..<sequences {
            let rows = Self.rows(seed: 0x9043_0000 &+ UInt64(sequence), walkEffect: 0.5, intervalEffect: 0.5, outcomeUnits: 640)
            for factor in ExperimentFactor.allCases {
                var nonzero = 0
                var cut = rows.count
                for (index, row) in rows.enumerated() where row.treatment(factor) != 0 {
                    nonzero += 1
                    if nonzero == 365 {
                        cut = index + 1
                        break
                    }
                }
                try #require(nonzero == 365, "序列太短")
                let estimate = try #require(ExperimentAnalyzer.factorEstimate(fit(rows.prefix(cut)), column: .treatment(factor), factor: factor))
                #expect(estimate.n == 365)
                if estimate.csLower > 0 {
                    detected[factor, default: 0] += 1
                }
            }
        }
        for factor in ExperimentFactor.allCases {
            let rate = Double(detected[factor] ?? 0) / Double(sequences)
            #expect(rate >= 0.6, "\(factor)：功效 \(rate)")
        }
    }
}
