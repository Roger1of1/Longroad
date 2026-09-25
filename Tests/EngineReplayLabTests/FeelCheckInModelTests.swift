import Foundation
import Testing
@testable import EngineReplayLab

/// 早上的感觉打卡（阶段 7 Task 2，产品假设）。
@Suite("FeelCheckInModel：打卡频率与取值")
struct FeelCheckInModelTests {

    @Test("打卡：40% 的早上有，1–5 取整；饮酒次晨与感染簇内的均分更低；空跑与急性注入的打卡日相同")
    func fortyPercentOfMorningsInOneToFive() {
        var mornings = 0
        var checkIns = 0
        var drinkingFeels: [Int] = []
        var otherFeels: [Int] = []
        var illFeels: [Int] = []
        for index in 0..<10 {
            let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: index, dayRange: 600...600)
            let effects = EffectSchedule.acute(for: user)
            let null = FeelCheckInModel.checkIns(user: user, observations: PhysiologyModel.observe(user: user, effects: []), effects: [])
            let acute = FeelCheckInModel.checkIns(
                user: user, observations: PhysiologyModel.observe(user: user, effects: effects), effects: effects
            )
            #expect(null.count == user.nights.count)
            #expect(zip(null, acute).allSatisfy { ($0 == nil) == ($1 == nil) })
            mornings += null.count
            for (night, feel) in null.enumerated() {
                guard let feel else { continue }
                checkIns += 1
                #expect((1...5).contains(feel))
                if user.nights[night].drinks >= 2 { drinkingFeels.append(feel) } else { otherFeels.append(feel) }
            }
            for (night, feel) in acute.enumerated() where EffectLoad(effects: effects, night: night).infectionShape > 0 {
                if let feel { illFeels.append(feel) }
            }
        }
        let share = Double(checkIns) / Double(mornings)
        #expect(abs(share - FeelCheckInModel.morningShare) < 0.03, "打卡占比 \(share)")
        func mean(_ values: [Int]) -> Double { Double(values.reduce(0, +)) / Double(max(values.count, 1)) }
        #expect(!drinkingFeels.isEmpty && !illFeels.isEmpty)
        #expect(mean(drinkingFeels) < mean(otherFeels) && mean(illFeels) < mean(otherFeels))
    }
}
