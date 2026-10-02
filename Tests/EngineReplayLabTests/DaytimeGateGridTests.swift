import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 Task 13 的 X2 / X3 表（计划 T13，执行口径 R-P7-H10）：实验室的白天零步心率进了 Apple 日聚合、建行成为夜前白天值；
/// 生产与门变体各整段重跑；没有白天值的用户两边逐日相同；第 33 节的排版。
@Suite("白天零步心率的门（计划 Task 13）")
struct DaytimeGateGridTests {

    private static let seed: UInt64 = 20_260_923

    @Test("缩小版：阶段 7 人群的行有夜前白天值、生产轨迹有白天 z；没有白天值的用户两边逐日相同；X2 / X3 / X4 都出")
    func smallRun() async {
        let configuration = ReplayConfiguration(
            populationSeeds: [Self.seed], usersPerSeed: SlowTests.scale(quick: 3, full: 8), dayRange: 380...390,
            calibrationSimulations: 100, scenarios: DaytimeGateGrid.scenarios
        )
        let result = await DaytimeGateGrid.run(configuration)
        let counts = result.counts
        #expect(counts.nullRows > 0 && counts.rowsWithDaytime > 0, "白天值进了行")
        #expect(counts.zCount > 0)
        #expect(counts.differingWithoutDaytime == 0)
        let production = counts.total(counts.production)
        let variant = counts.total(counts.variant)
        #expect(production.null.users == variant.null.users && production.null.users == configuration.usersPerSeed)
        #expect(production.infections.total == variant.infections.total)
        let report = ReplayReport.daytimeGateMarkdown(result, command: "test", section: .p7DaytimeGate)
        for heading in ["33.A.", "33.X2.", "33.X3.", "33.X4."] {
            #expect(report.contains("### \(heading) "), "缺 \(heading)")
        }
        let holdout = ReplayReport.daytimeGateMarkdown(result, command: "test", section: .p7DaytimeGateHoldout)
        #expect(holdout.contains("### 33h.X4. ") && holdout.contains("结论（留出）"))
    }

    @Test("判定：检出 +2 个百分点、红色 ≤ 3.00（留出 3.15）、推送 ≤ 6.0、没有白天值的用户逐日相同，四条都要过")
    func checks() {
        func tally(detected: Int, reds: Int, weeks: Int = 0) -> AcuteVariantTally {
            var tally = AcuteVariantTally()
            tally.infections = DetectionTally(total: 1_000, detected: detected, delays: [], backgroundHits: 0)
            tally.null.cusumDays = 36_525
            tally.null.redEvents = reds
            tally.null.behaviorDays = 36_525
            tally.null.findingWeeks = weeks
            return tally
        }
        var counts = DaytimeGateCounts()
        counts.production[true] = tally(detected: 600, reds: 250)
        counts.variant[true] = tally(detected: 625, reds: 290)
        #expect(DaytimeGateSelection.passes(counts, isHoldout: false))
        counts.variant[true] = tally(detected: 615, reds: 290)
        #expect(!DaytimeGateSelection.passes(counts, isHoldout: false), "只多 1.5 个百分点")
        counts.variant[true] = tally(detected: 625, reds: 310)
        #expect(!DaytimeGateSelection.passes(counts, isHoldout: false), "红色 3.10 > 3.00")
        #expect(DaytimeGateSelection.passes(counts, isHoldout: true), "留出的上限 3.15")
        counts.variant[true] = tally(detected: 625, reds: 290, weeks: 400)
        #expect(!DaytimeGateSelection.passes(counts, isHoldout: false), "推送 2.9 + 4.0 > 6.0")
        counts.variant[true] = tally(detected: 625, reds: 290)
        counts.differingWithoutDaytime = 1
        #expect(!DaytimeGateSelection.passes(counts, isHoldout: false))
    }
}
