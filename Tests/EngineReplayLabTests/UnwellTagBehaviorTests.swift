import Foundation
import Testing
@testable import EngineReplayLab

/// 身体不适标签（阶段 7 Task 2）。
@Suite("UnwellTagBehavior：感染簇第 2–3 夜起标、空跑的零星无效应标签")
struct UnwellTagBehaviorTests {

    @Test("身体不适标签：感染用户在簇第 2–3 夜起标、到簇末 + 1；约一半的簇被标；空跑有零星无效应标签（约 0.3 次 / 人年）")
    func tagsFollowInfectionsAndOccasionallyNothing() {
        var clusters = 0
        var tagged = 0
        var spurious = 0
        var personYears = 0.0
        for index in 0..<40 {
            let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: index, dayRange: 900...900)
            let effects = EffectSchedule.acute(for: user)
            let null = UnwellTagBehavior.tags(user: user, effects: [])
            let acute = UnwellTagBehavior.tags(user: user, effects: effects)
            #expect(null.allSatisfy { !$0.followsInfection && (2...4).contains($0.nights.count) || $0.lastNight == user.nights.count - 1 })
            // 空跑的无效应标签在急性注入里照样在（同一个人的生活）。
            #expect(Set(null.map(\.firstNight)).isSubset(of: Set(acute.map(\.firstNight))))
            spurious += null.count
            personYears += Double(user.nights.count) / 365.25
            for effect in effects {
                guard case .acute(let cluster) = effect, cluster.kind == .infection else { continue }
                clusters += 1
                guard let tag = acute.first(where: { $0.followsInfection && $0.lastNight == cluster.lastNight + 1 }) else { continue }
                tagged += 1
                #expect(tag.firstNight == cluster.startNight + 1 || tag.firstNight == cluster.startNight + 2)
            }
            #expect(acute.filter(\.followsInfection).count <= effects.count)
        }
        let share = Double(tagged) / Double(clusters)
        #expect(clusters > 100 && share > 0.35 && share < 0.65, "被标 \(share)")
        let rate = Double(spurious) / personYears
        #expect(rate > 0.15 && rate < 0.5, "无效应标签 \(rate) / 人年")
    }
}
