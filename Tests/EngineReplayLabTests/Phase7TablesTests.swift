import Foundation
import Ingestion
import ModelEngine
import Testing
import TestSupport
@testable import EngineReplayLab

/// 阶段 7 Task 2 的表（W、X、AA、AB、AD）：与成对空跑对齐、确定性、排版。
@Suite("阶段 7 Task 2 的表：成对对齐、并行 = 串行")
struct Phase7TablesTests {

    /// 两个种子各一人、约 460 夜（放得下 WHOOP 阶跃的开始 + 112 夜）：空跑、只有噪声、急性、大幅度慢变化、高原、WHOOP 阶跃。
    private static let configuration = ReplayConfiguration(
        populationSeeds: [20_260_923, 20_260_926], usersPerSeed: SlowTests.scale(quick: 1, full: 3), dayRange: 460...470,
        calibrationSimulations: 100,
        scenarios: [
            .null, ReplayScenario(effects: .none, data: .noiseOnly), .acute, .slow(.large), .altitudeTrips, .whoopStep,
        ]
    )

    @Test("W、X 表的列与成对空跑对齐：把空跑当成注入跑喂进去，段内与对照逐格相等；表的每一行与表头同宽")
    func pairedColumnsAlign() throws {
        // 找一名有高原行的用户。
        let candidates = (0..<30).lazy.map { SyntheticUser.generate(populationSeed: 20_260_923, userIndex: $0, dayRange: 460...460) }
        let traveler = candidates.first { user in
            !AltitudeTrip.trips(for: user).isEmpty && DaytimeHeartModel.generate(user: user, effects: []).recordsHeartRate
        }
        let user = try #require(traveler)
        var memo = CalibrationMemo()
        let null = UserReplay.run(user: user, scenario: .null, effects: [], calibrationSimulations: 100, memo: &memo)
        let altitudeEffects = EffectSchedule.effects(for: .altitudeTrips, user: user)
        let stepEffects = EffectSchedule.effects(for: .whoopStep, user: user)
        #expect(!altitudeEffects.isEmpty && !stepEffects.isEmpty)
        // 空跑的轨迹 + 注入的效应表：窗与计法都一样，只差效应本身 → 段内与对照必须逐格相等。
        let pseudoAltitude = UserRunTrace(
            scenario: .altitudeTrips, effects: altitudeEffects, rows: null.rows, days: null.days, finalRelabels: null.finalRelabels,
            appleDailies: null.appleDailies
        )
        let confounders = ConfounderTally(user: user, nullTrace: null, altitudeTrace: pseudoAltitude)
        for kind in [ConfounderSegment.altitudeSameZone, .altitudeCrossZone] {
            guard let counts = confounders.segments[kind] else { continue }
            #expect(counts.redEvents == counts.controlRedEvents && counts.yellowClusters == counts.controlYellowClusters)
        }
        #expect(
            [ConfounderSegment.altitudeSameZone, .altitudeCrossZone].compactMap { confounders.segments[$0]?.segments }.reduce(0, +)
                == altitudeEffects.count
        )
        let pseudoStep = UserRunTrace(
            scenario: .whoopStep, effects: stepEffects, rows: null.rows, days: null.days, finalRelabels: null.finalRelabels,
            appleDailies: null.appleDailies
        )
        let cross = CrossSourceTally(user: user, nullTrace: null, acuteTrace: nil, whoopStepTrace: pseudoStep)
        let nullCross = CrossSourceTally(user: user, nullTrace: null, acuteTrace: nil, whoopStepTrace: nil)
        for rule in CrossSourceRule.allCases {
            let counts = try #require(cross.rules[rule])
            #expect(counts.steps == 1 && counts.postStepRedEvents == counts.pairedNullPostStepRedEvents, "\(rule)")
            // 把空跑当阶跃喂：阶跃窗里的抑制与红色事件的被挡数就是空跑同窗的（成对对齐）。
            #expect(counts.postStepRedEventsBlocked <= counts.postStepRedEvents)
            #expect(counts.suppressedDays == nullCross.rules[rule]?.suppressedDays && counts.days > 0, "\(rule)")
        }
        // 真的阶跃：WHOOP 读数 +6 让两源之差（Apple − WHOOP）在阶跃之后变小。
        let step = UserReplay.run(user: user, scenario: .whoopStep, effects: stepEffects, calibrationSimulations: 100, memo: &memo)
        func differences(_ trace: UserRunTrace) -> [Double?] {
            CrossSourceRHRCheck.differences(
                days: CrossSourceRHRCheck.days(rows: trace.rows, appleDailies: trace.appleDailies), restarts: []
            )
        }
        let stepDifferences = differences(step)
        let nullDifferences = differences(null)
        let paired = zip(stepDifferences, nullDifferences).compactMap { pair -> Double? in
            guard let a = pair.0, let b = pair.1 else { return nil }
            return a - b
        }
        #expect(!paired.isEmpty && paired.allSatisfy { $0 <= 1e-9 } && (paired.min() ?? 0) < -5)

        // 排版：W、X、AA、AB、AD 每一行与表头同宽。
        let results = ReplayLab.runSequentially(Self.configuration)
        let report = ReplayReport.markdown(results, command: "test")
        for heading in ["### 22.W.", "### 22.X.", "### 22.AA.", "### 22.AB.", "### 22.AD.", "### 22.Z."] {
            #expect(report.contains(heading), "\(heading)")
        }
        for line in report.split(separator: "\n") where line.hasPrefix("|") {
            #expect(line.hasSuffix("|"))
        }
        for block in report.components(separatedBy: "\n\n") where block.hasPrefix("|") {
            let widths = block.split(separator: "\n").map { $0.filter { $0 == "|" }.count }
            #expect(Set(widths).count == 1, "\(block.prefix(40))")
        }
    }

    @Test("新组件并行与串行逐位相同（阶段 7 Task 2：W、X、AA、AB、AD 都有内容）")
    func phaseSevenTaskTwoIsDeterministic() async {
        let parallel = await ReplayLab.run(Self.configuration)
        let sequential = ReplayLab.runSequentially(Self.configuration)
        #expect(parallel == sequential)
        #expect(sequential.daytimeHeart.users == sequential.outcomes.count)
        #expect(sequential.crossSource.users == sequential.outcomes.count && (sequential.crossSource.rules[.production]?.steps ?? 0) > 0)
        #expect(sequential.behaviorTruth.users == sequential.outcomes.count && sequential.behaviorTruth.checkIns > 0)
        #expect(sequential.acuteDiagnostics.phi.count == sequential.outcomes.count)
        #expect(sequential.acuteDiagnostics.channels[.noiseOnly] != nil)
        #expect(sequential.cardio.walkingDays > 0 && !sequential.cardio.walkingInjectionDeltas.isEmpty)
        #expect(!sequential.confounders.segments.isEmpty)
        // 高原与 WHOOP 阶跃不是要检出的效应：G 表里没有它们。
        #expect(sequential.effectOutcomes.allSatisfy { $0.scenario != .altitudeTrips && $0.scenario != .whoopStep })
    }
}
