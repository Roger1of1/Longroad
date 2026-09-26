import Foundation
import ModelEngine
import Testing
import TestSupport
@testable import EngineReplayLab

/// AA 表的检验部分（阶段 7 Task 25，裁定 R-P7-31）：生产的 `BehaviorAssociationRunner` 在实验室的行为真值上——零效应的掷币报出率、
/// 登记饮酒 → 次夜 HRV 的检出与偏差。完整规模（120 人、调参与留出种子）在 `docs/replay-results.md` 第 28 节；这里是缩小版与结构性质。
@Suite("AA 表：行为关联的检验（阶段 7 Task 25）")
struct AssociationTallyTests {

    /// 缩小版人群（`smoke` 的种子与人数，完整模式再加一个留出种子）、约 2.5 年、只跑空跑：每人七次 120 天的运行，其中有用 journal、
    /// 登记饮酒够 10 天的运行。
    private static let configuration = ReplayConfiguration(
        populationSeeds: SlowTests.scale(quick: [20_260_923], full: [20_260_923, 20_260_926]), usersPerSeed: 8, dayRange: 900...930,
        calibrationSimulations: 100, scenarios: [.null]
    )

    private static let results = ReplayLab.runSequentially(configuration)

    @Test("AA 表：零效应的掷币被报出的运行 ≤ 10%（生产的 q ≤ 0.05，BH 在每次运行的全部可评估对上；缩小版）；计划原设定的 0.10 报出的只多不少")
    func coinFlipReportRate() throws {
        let tally = Self.results.associations
        #expect(tally.users == Self.results.outcomes.count && tally.runs >= tally.users * 5)
        #expect(tally.coinRuns == tally.runs, "掷币每天都「登记」，每次运行都可评估")
        let rate = Double(tally.coinReported) / Double(max(tally.coinRuns, 1))
        #expect(rate <= 0.10, "预注册：掷币报出 ≤ 10% 的运行（完整版见第 28 节）；缩小版 \(tally.coinReported)/\(tally.coinRuns)")
        #expect(tally.coinReported <= tally.coinReportedPlanned && tally.reported <= tally.reportedPlanned)
        #expect(tally.evaluatedPairs >= tally.runs * 10, "每次运行可评估的对不少（7 个行为 × 3–4 个结局）")
    }

    @Test("AA 表：登记饮酒 → 次夜 HRV——用 journal、登记 ≥ 10 天的运行里方向为低；估计对真值的相对偏差有记录（缩小版只查口径与方向）")
    func alcoholDetection() throws {
        let tally = Self.results.associations
        #expect(tally.alcoholRuns > 0 && tally.alcoholRelativeErrors.count == tally.alcoholRuns)
        #expect(tally.alcoholDetected <= tally.alcoholDetectedPlanned && tally.alcoholDetectedPlanned <= tally.alcoholRuns)
        // 真值是负的（饮酒压低 ln rMSSD）：估计的中位落在真值的同一侧，偏差在 ±100% 以内。
        let median = ReplayReport.quantile(tally.alcoholRelativeErrors.sorted(), 0.5) ?? 99
        #expect(abs(median) < 1, "中位相对偏差 \(median)")
    }

    @Test("第 28 节（`--associations`）的排版：运行信息 + AA 真值 + AA2 检验，小标题带节前缀；检验表的每一行都是三列")
    func markdownLayout() {
        let report = ReplayReport.associationsMarkdown(Self.results, command: "test", section: .p7AssociationsHoldout)
        #expect(report.contains("### 28h.A. 运行信息") && report.contains("### 28h.AA. 行为关联的真值") && report.contains("### 28h.AA2. 行为关联的检验"))
        let table = report.components(separatedBy: "### 28h.AA2.").last ?? ""
        let rows = table.split(separator: "\n").filter { $0.hasPrefix("|") }
        #expect(rows.count == 9)
        #expect(rows.allSatisfy { $0.filter { $0 == "|" }.count == 4 })
    }

    @Test("阶段 6 人群没有行为真值：AA 检验为空（`--preset rf3` 不受影响）")
    func phase6Empty() {
        let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 0, dayRange: 200...210, population: .phase6)
        var memo = CalibrationMemo()
        let trace = UserReplay.run(user: user, scenario: .null, effects: [], calibrationSimulations: 50, memo: &memo)
        #expect(AssociationTally(user: user, nullTrace: trace) == AssociationTally())
    }

    @Test("完整版：掷币报出 ≤ 10%（预注册），饮酒检出与偏差照实报告", .slowGate)
    func fullScale() {
        let tally = ReplayLab.runSequentially(ReplayConfiguration(
            populationSeeds: ReplayConfiguration.tuningSeeds, usersPerSeed: 20, dayRange: 730...1_095, calibrationSimulations: 500,
            scenarios: [.null]
        )).associations
        #expect(Double(tally.coinReported) / Double(max(tally.coinRuns, 1)) <= 0.10)
        #expect(tally.alcoholRuns > 0)
    }
}
