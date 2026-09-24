import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import EngineReplayLab

@Suite("RedAttribution：成因回看窗与生理模型的时间对齐、基线占比")
struct RedAttributionTests {

    private static let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: 0, dayRange: 600...600)

    /// `PhysiologyModel`：夜 d 的训练剂量 = 白天 d−1 的负荷 + 0.5 × 白天 d−2（`NightPlan` 下标 i 的白天在第 i 夜之后）。
    /// 回看窗是红色当夜与前 3 夜（d−3…d），能影响它们的白天是 d−5…d−1；红色当夜之后的白天 d 不可能是成因。
    @Test("大强度训练看红色夜之前的白天 d−5…d−1，不看之后的白天 d")
    func heavyTrainingLooksAtPrecedingDaytimes() throws {
        let heavy = Self.user.nights.map(\.daytimeHeavy)
        // 红色夜之后那个白天练了大强度、之前 5 个白天都没有：不算成因。
        let after = try #require((5..<heavy.count).first { heavy[$0] && !heavy[($0 - 5)..<$0].contains(true) })
        #expect(!RedAttribution(day: TraceFixtures.day(0, night: after), user: Self.user).heavyTraining)
        // 只有前第 5 个白天练了（经 0.5 × 前第 2 个白天影响窗内第一夜 d−3）：算成因。
        let early = try #require((5..<heavy.count).first { heavy[$0 - 5] && !heavy[($0 - 4)...$0].contains(true) })
        #expect(RedAttribution(day: TraceFixtures.day(0, night: early), user: Self.user).heavyTraining)
        // 前一个白天练了：算成因。
        let previous = try #require((5..<heavy.count).first { heavy[$0 - 1] && !heavy[$0] })
        #expect(RedAttribution(day: TraceFixtures.day(0, night: previous), user: Self.user).heavyTraining)
    }

    @Test("计数：各项按成因累计、可相加，占比 = 次数 ÷ 夜数")
    func countsAndShares() {
        let attributions = (30..<90).map { RedAttribution(day: TraceFixtures.day(0, night: $0), user: Self.user) }
        let counts = AttributionCounts(attributions)
        #expect(counts.total == 60)
        #expect(counts.drinking == attributions.filter(\.drinking).count)
        #expect(counts.heavyTraining == attributions.filter(\.heavyTraining).count)
        #expect(counts.unexplained == attributions.filter(\.unexplained).count)
        let doubled = counts + counts
        #expect(doubled.total == 120 && doubled.luteal == 2 * counts.luteal)
        #expect(counts.share(\.drinking) == Double(counts.drinking) / 60)
        #expect(AttributionCounts().share(\.drinking) == nil)
    }
}
