import Foundation
import Insights
import ModelEngine
import Testing
import TestSupport
@testable import EngineReplayLab

/// 阶段 7 Task 28 收口（执行口径 R-P7-H12）：第 37 节——全表前加 37.Ω 的硬预算逐条勾、对第 16 节现行并列。
@Suite("收口的终版全量回放（阶段 7 Task 28）")
struct FinalReplayTests {

    @Test("第 16 节现行的参照值与执行口径一致：感染检出 379 / 574、393 / 579；红色、推送、长期、行为两组种子各一个")
    func currentReferences() {
        #expect(FinalChecklist.currentInfection.tuning == (hits: 379, clusters: 574))
        #expect(FinalChecklist.currentInfection.holdout == (hits: 393, clusters: 579))
        #expect(FinalChecklist.currentRates["red"]?.tuning == 3.00 && FinalChecklist.currentRates["red"]?.holdout == 3.19)
        #expect(Set(FinalChecklist.currentRates.keys) == ["red", "push", "longTerm", "behavior"])
    }

    @Test("缩小版回放：37.Ω 七条都有值；37.Ω 在 37.B 之前；留出版用 3.15 与 13；小标题都带节前缀")
    func smallFinalRun() {
        let configuration = ReplayConfiguration(
            populationSeeds: [20_260_923], usersPerSeed: SlowTests.scale(quick: 2, full: 6), dayRange: 380...390,
            calibrationSimulations: 100, scenarios: [.null, .acute]
        )
        let results = ReplayLab.runSequentially(configuration)
        let checklist = FinalChecklist(results: results, isHoldout: false)
        #expect(checklist.items.count == 7)
        #expect(checklist.items.allSatisfy { $0.passed != nil }, "每一条都算得出")
        let report = ReplayReport.finalMarkdown(results, command: "test", section: .p7Final)
        let omega = report.range(of: "### 37.Ω. ")
        let verdicts = report.range(of: "### 37.B. ")
        #expect(omega != nil && verdicts != nil, "37.Ω and 37.B are both present")
        if let omega, let verdicts { #expect(omega.lowerBound < verdicts.lowerBound) }
        #expect(!report.contains("### B."), "小标题都带节前缀")
        let holdout = ReplayReport.finalMarkdown(results, command: "test", section: .p7FinalHoldout)
        #expect(holdout.contains("### 37h.Ω. ") && holdout.contains("≤ 3.15") && holdout.contains("≤ 13"))
    }
}
