import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 车道 I T33d：Apple 档案呼吸率门的网格（预注册见车道 I 计划 T33d）。门的规则、选点规则，以及现行点与引擎、AJ 表逐位一致。
@Suite("Apple 档案的呼吸率门（车道 I T33d）")
struct AppleGateTests {

    private typealias F = TraceFixtures
    private static let seed: UInt64 = 20_260_923

    /// 两夜越阈（残差 2、阈 1：第 0 夜 S = 1.5、第 1 夜 S = 3）→ 第 1 夜确认，红不红只看门。
    private func confirmedPair(
        respiratory: (Double?, Double?), skin: (Double?, Double?) = (nil, nil), nights: (Int, Int) = (0, 1)
    ) -> [DayTrace] {
        [
            F.day(0, night: nights.0, residual: 2, threshold: 1, respiratoryZ: respiratory.0, skinTempZ: skin.0),
            F.day(1, night: nights.1, residual: 2, threshold: 1, respiratoryZ: respiratory.1, skinTempZ: skin.1),
        ]
    }

    private func reds(_ point: AppleGatePoint, _ days: [DayTrace]) -> [Int] {
        point.variant.redRows(in: days)
    }

    @Test("网格：预注册的 6 点，按离现行的距离排（先门阈、再统计量），现行在第一；名字互不相同")
    func gridMatchesPreregistration() {
        let grid = AppleGatePoint.grid
        #expect(grid.count == 6)
        #expect(grid.first == .current)
        #expect(grid.map(\.threshold) == [2.0, 2.0, 1.75, 1.75, 1.5, 1.5])
        #expect(grid.map(\.mergesTwoNights) == [false, true, false, true, false, true])
        #expect(Set(grid.map(\.title)).count == grid.count)
        #expect(AppleGatePoint.current.title.contains("现行"))
        // 现行点的变体就是生产的门（皮温与呼吸率同阈 2、热夜皮温不算）。
        let current = AppleGatePoint.current.variant
        #expect(current.secondaryGateZ == EngineParameters.CUSUM.secondaryGateZ && current.excludesHotNightSkinTemp)
        #expect(current.respiratoryGateZ == 2.0 && !current.mergesRespiratoryNights)
    }

    @Test("门阈：只动呼吸率那一条——RR z 1.6 在门阈 1.5 下开门、2.0 下不开；皮温一条照旧要 z ≥ 2")
    func thresholdMovesOnlyTheRespiratoryLeg() {
        let single15 = AppleGatePoint(mergesTwoNights: false, threshold: 1.5)
        let rr = confirmedPair(respiratory: (nil, 1.6))
        #expect(reds(.current, rr).isEmpty)
        #expect(reds(single15, rr) == [1])
        let skin = confirmedPair(respiratory: (nil, nil), skin: (nil, 1.6))
        #expect(reds(single15, skin).isEmpty)
        let skin20 = confirmedPair(respiratory: (nil, nil), skin: (nil, 2.0))
        #expect(reds(single15, skin20) == [1] && reds(.current, skin20) == [1])
        // 现行点与 `CUSUMVariant.current` 逐夜相同。
        for days in [rr, skin, skin20] {
            #expect(reds(.current, days) == CUSUMVariant.current.redRows(in: days))
        }
    }

    @Test("近 2 夜合并：(z_t + z_{t−1}) / √2——两夜各 1.5 合并 2.12 开门；前一夜缺或夜号不相邻退回单夜")
    func mergedStatistic() {
        let merged20 = AppleGatePoint(mergesTwoNights: true, threshold: 2.0)
        let sustained = confirmedPair(respiratory: (1.5, 1.5))
        #expect(reds(.current, sustained).isEmpty)
        #expect(reds(merged20, sustained) == [1])
        #expect(abs((merged20.variant.respiratoryStatistic(sustained, at: 1) ?? 0) - 3.0 / 2.0.squareRoot()) < 1e-12)
        // 第一行没有前一夜：单夜。
        #expect(merged20.variant.respiratoryStatistic(sustained, at: 0) == 1.5)
        // 前一夜没有呼吸率 z：退回单夜（1.9 不开、2.0 开）。
        #expect(reds(merged20, confirmedPair(respiratory: (nil, 1.9))).isEmpty)
        #expect(reds(merged20, confirmedPair(respiratory: (nil, 2.0))) == [1])
        // 夜号不相邻（中间有一夜没有行）：不合并。
        let gap = confirmedPair(respiratory: (1.5, 1.5), nights: (0, 2))
        #expect(merged20.variant.respiratoryStatistic(gap, at: 1) == 1.5)
        #expect(reds(merged20, gap).isEmpty)
        // 单夜变体不受影响。
        #expect(AppleGatePoint.current.variant.respiratoryStatistic(sustained, at: 1) == 1.5)
    }

    @Test("选点：可行点里检出最大，差 < 1 个百分点算平局取离现行最近的；没有可行点为 nil")
    func choiceRule() {
        let grid = AppleGatePoint.grid
        func verdict(_ index: Int, _ detection: Double, feasible: Bool = true) -> AppleGateVerdict {
            AppleGateVerdict(
                point: grid[index], budgetsMet: feasible, precisionHeld: true, detectionHeld: true, detection: detection
            )
        }
        // 最大的可行点是单夜 1.75（50.5%）；近 2 夜 2.0（50.0%）差 0.5 个百分点算平局，离现行更近 → 选它。不可行的 1.5 检出再高也不算。
        let tied = [verdict(0, 0.42), verdict(1, 0.500), verdict(2, 0.505), verdict(4, 0.60, feasible: false)]
        #expect(ReplayReport.appleGateChoice(tied) == grid[1])
        // 差 ≥ 1 个百分点：取检出最大的。
        let clear = [verdict(0, 0.42), verdict(1, 0.49), verdict(2, 0.505)]
        #expect(ReplayReport.appleGateChoice(clear) == grid[2])
        #expect(ReplayReport.appleGateChoice([verdict(0, 0.42, feasible: false)]) == nil)
        // 精度护栏不过也不可行。
        let imprecise = AppleGateVerdict(point: grid[3], budgetsMet: true, precisionHeld: false, detectionHeld: true, detection: 0.9)
        #expect(ReplayReport.appleGateChoice([verdict(0, 0.42), imprecise]) == grid[0])
    }

    @Test("预算（R-P7-I20）：同性别 WHOOP 超了预算时上限改为 WHOOP 值，没超时照预算；没有值不过")
    func budgetRule() {
        #expect(ReplayReport.within(3.2, budget: 3.0, whoop: 3.6))
        #expect(!ReplayReport.within(3.7, budget: 3.0, whoop: 3.6))
        #expect(!ReplayReport.within(3.2, budget: 3.0, whoop: 2.4))
        #expect(ReplayReport.within(3.0, budget: 3.0, whoop: nil))
        #expect(!ReplayReport.within(nil, budget: 3.0, whoop: 2.4))
    }

    @Test("缩小版成对回放：现行点与引擎、AJ 表逐位一致（空跑红色事件与含误报的周、感染检出）；WHOOP 参照同理；AL / AM 表都出；确定性")
    func smallPairedRun() throws {
        let configuration = ReplayConfiguration(
            populationSeeds: [Self.seed], usersPerSeed: SlowTests.scale(quick: 2, full: 6), dayRange: 380...390,
            calibrationSimulations: 100, scenarios: [.null, .acute, .appleNull, .appleAcute]
        )
        let results = ReplayLab.runSequentially(configuration)
        var infections = 0
        for outcome in results.outcomes {
            #expect(outcome.appleGates.count == AppleGatePoint.grid.count)
            let current = try #require(outcome.appleGates[.current])
            let appleNull = try #require(outcome.nullTallies[.appleNull])
            #expect(current.redEvents == appleNull.redEvents)
            #expect(current.findingWeeks == appleNull.findingWeeks)
            #expect(current.cusumDays == appleNull.cusumDays && current.behaviorDays == appleNull.behaviorDays)
            // 键路径谓词不放进 #expect（宏展开报「call can throw」，见进度文档的已知坑）。
            let appleInfections = outcome.effectOutcomes.filter { $0.kind == .infection && $0.scenario == .appleAcute }
            let appleDetected = appleInfections.filter { $0.detected }.count
            #expect(current.infectionClusters == appleInfections.count)
            #expect(current.infectionDetected == appleDetected)
            #expect(current.detectionDelays.count == current.infectionDetected)
            #expect(current.acuteRedEventsInInfection <= current.acuteRedEvents)

            let whoop = try #require(outcome.whoopGateReference)
            let whoopNull = try #require(outcome.nullTallies[.null])
            #expect(whoop.redEvents == whoopNull.redEvents && whoop.findingWeeks == whoopNull.findingWeeks)
            let whoopInfections = outcome.effectOutcomes.filter { $0.kind == .infection && $0.scenario == .acute }
            let whoopDetected = whoopInfections.filter { $0.detected }.count
            #expect(whoop.infectionClusters == whoopInfections.count)
            #expect(whoop.infectionDetected == whoopDetected)
            infections += appleInfections.count
        }
        #expect(infections > 0)

        let markdown = ReplayReport.appleGateMarkdown(results, command: "test", section: .p7AppleGate)
        #expect(markdown.contains("### 26.A.") && markdown.contains("### 26.AL.") && markdown.contains("### 26.AM."))
        #expect(markdown.contains("WHOOP 口径（现行门）") && markdown.contains("单夜 z ≥ 2（现行）") && markdown.contains("近 2 夜合并 z ≥ 1.5"))
        #expect(markdown.contains("按预注册选中") || markdown.contains("没有可行点"))
        let holdout = ReplayReport.appleGateMarkdown(results, command: "test", section: .p7AppleGateHoldout)
        #expect(holdout.contains("### 26h.AL.") && holdout.contains("留出种子只确认"))
        // 第 27 节（T37 复验）：AG–AJ 照第 24 节的形状，再加 AL（门网格照列、不选点，没有 AM）。
        let t37 = ReplayReport.appleMarkdown(results, command: "test", section: .p7AppleT37)
        #expect(t37.contains("### 27.AG.") && t37.contains("### 27.AJ.") && t37.contains("### 27.AL.") && !t37.contains("AM."))
        #expect(t37.contains("T37 复验"))
        let t37Holdout = ReplayReport.appleMarkdown(results, command: "test", section: .p7AppleT37Holdout)
        #expect(t37Holdout.contains("### 27h.AJ."))
        let verdictPoints = ReplayReport.appleGateVerdicts(results, isHoldout: false).map { $0.point }
        #expect(verdictPoints == AppleGatePoint.grid)
        #expect(ReplayLab.runSequentially(configuration) == results)
    }
}
