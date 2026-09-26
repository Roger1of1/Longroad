import Foundation
import Insights
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 Task 21 的 Y 表（执行口径见计划 T21、裁定 R-P7-E45）：实验室调生产的 `OffSignalGrader`，likely 与红事件期逐日一致，
/// 六格的计数随阈与连续规则单调，选格规则。
@Suite("有点不对劲的 Y 表（计划 Task 21）")
struct OffSignalTallyTests {

    private static let seed: UInt64 = 20_260_923

    @Test("缩小版回放：七行都有；likely 与红事件期逐日一致；生产设置没有 possible；最松的格 possible 与早期命中都不少于最严的；Y / Y2 都出")
    func smallRun() {
        let configuration = ReplayConfiguration(
            populationSeeds: [Self.seed], usersPerSeed: SlowTests.scale(quick: 2, full: 6), dayRange: 380...390,
            calibrationSimulations: 100, scenarios: [.null, .acute]
        )
        let results = ReplayLab.runSequentially(configuration)
        let tally = results.offSignals
        #expect(tally.points.count == OffSignalTally.settings.count)
        for (settings, counts) in tally.points {
            #expect(counts.likelyMismatchDays == 0, "\(settings.label)")
            #expect(counts.cusumDays > 0)
        }
        let production = tally.points[.production] ?? OffSignalCounts()
        #expect(production.possibleDays == 0)
        let loosest = tally.points[OffSignalSettings(threshold: 2.0, consecutive: .anyChannel)] ?? OffSignalCounts()
        let strictest = tally.points[OffSignalSettings(threshold: 2.5, consecutive: .sameChannel)] ?? OffSignalCounts()
        #expect(loosest.possibleDays >= strictest.possibleDays)
        #expect(loosest.infectionEarlyHits >= strictest.infectionEarlyHits)
        #expect(loosest.infectionClusters == strictest.infectionClusters)
        #expect(production.likelyDays == loosest.likelyDays, "likely 不随设置变")
        let report = ReplayReport.offSignalMarkdown(results, command: "test", section: .p7OffSignal)
        #expect(report.contains("### 30.Y. ") && report.contains("### 30.Y2. "))
    }

    /// 一组计数：确认层激活 365.25 天（possible 的天数就是每激活人年）。
    private func counts(possible: Int, early: Int, mismatch: Int = 0) -> OffSignalCounts {
        var counts = OffSignalCounts()
        counts.cusumDays = 36_525
        counts.possibleDays = possible * 100
        counts.infectionClusters = 1_000
        counts.infectionEarlyHits = early
        counts.likelyMismatchDays = mismatch
        return counts
    }

    @Test("判定与选格：possible 超 12 / 激活人年或 likely 不一致的不可行；可行格里早期命中差 < 1 个百分点算平局，取更严的；留出的上限是 13")
    func verdictsAndChoice() {
        let grid = OffSignalSettings.grid
        var tally = OffSignalTally()
        tally.points = [
            grid[0]: counts(possible: 15, early: 700),               // 超 12
            grid[1]: counts(possible: 11, early: 600),
            grid[2]: counts(possible: 10, early: 605, mismatch: 1),  // likely 不一致
            grid[3]: counts(possible: 9, early: 595),                // 与 0.60 差 0.5 点：并列，更严
            grid[4]: counts(possible: 8, early: 500),
            grid[5]: counts(possible: 12, early: 580),
        ]
        let verdicts = ReplayReport.offSignalVerdicts(tally, isHoldout: false)
        #expect(verdicts.map(\.feasible) == [false, true, false, true, true, true])
        #expect(ReplayReport.offSignalChoice(verdicts) == grid[3])
        tally.points[grid[0]] = counts(possible: 13, early: 700)
        #expect(ReplayReport.offSignalVerdicts(tally, isHoldout: true).first?.possibleHeld == true)
        #expect(ReplayReport.offSignalVerdicts(tally, isHoldout: false).first?.possibleHeld == false)
    }
}
