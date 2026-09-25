import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

/// V 表（阶段 7 Task 1）：按记录状态 × 真实相位分格的计数。
@Suite("CyclePhaseTally：V 表的格与 LUTEAL 标签的准确度")
struct CyclePhaseTallyTests {

    /// 两个种子各两人、约 200 夜的空跑（确认层第 56 个打分夜起激活）。
    private static let small = ReplayConfiguration(
        populationSeeds: [20_260_923, 20_260_926], usersPerSeed: 2, dayRange: 200...210, calibrationSimulations: 100,
        scenarios: [.null]
    )

    @Test("V 表：相位 × 性别 × 记录状态各格人年之和 = 总激活人年")
    func cellsPartitionTheExposure() {
        let results = ReplayLab.runSequentially(Self.small)
        let tally = results.cyclePhases
        let null = results.nullTally()
        #expect(null.cusumDays > 0)
        #expect(tally.cusumDays == null.cusumDays)
        #expect(tally.cells.values.reduce(0) { $0 + $1.redEvents } == null.redEvents)
        #expect(tally.cells.values.reduce(0) { $0 + $1.acuteRulesDays } == null.acuteRulesDays)
        #expect(tally.cells.values.reduce(0) { $0 + $1.swcDays } == null.swcDays)
        // 每人的记录状态都在格里；男性只有「无相位」一格。
        #expect(tally.cells.keys.allSatisfy { $0.status != .male || $0.phase == .unknown })
        #expect(Set(results.outcomes.map(\.recordStatus)).isSubset(of: Set(tally.cells.keys.map(\.status))))
    }

    @Test("V 表：LUTEAL 精确率与召回率在「按真相位打标签」的替身上 = 1")
    func perfectLabelsScoreOne() throws {
        let candidates = (0..<40).lazy.map {
            SyntheticUser.generate(populationSeed: 20_260_923, userIndex: $0, dayRange: 300...300)
        }
        let natural = candidates.first { $0.traits.reproductive?.kind == .natural }
        let user = try #require(natural)
        let days = user.nights.indices.map { night in
            TraceFixtures.day(night, labels: user.cyclePhase(night: night) == .luteal ? [.luteal] : [])
        }
        let tally = CyclePhaseTally(
            status: user.traits.recordStatus, phase: user.cyclePhase(night:), nullTrace: TraceFixtures.trace(days), acuteTrace: nil
        )
        let accuracy = try #require(tally.lutealLabels[user.traits.recordStatus])
        #expect(accuracy.trueLuteal > 50)
        #expect(accuracy.precision == 1 && accuracy.recall == 1)
        // 反过来：一夜都不打 → 召回 0、精确率无定义。
        let none = CyclePhaseTally(
            status: .femaleTracked, phase: user.cyclePhase(night:),
            nullTrace: TraceFixtures.trace(user.nights.indices.map { TraceFixtures.day($0) }), acuteTrace: nil
        )
        #expect(none.lutealLabels[.femaleTracked]?.recall == 0 && none.lutealLabels[.femaleTracked]?.precision == nil)
    }
}
