import Foundation
import ModelEngine
import Testing
@testable import EngineReplayLab

/// Bull 2019 水平的周期变异（阶段 7 Task 1）：黄体期短而稳、周期长短主要由卵泡期决定；黄体效应从排卵夜起算。
@Suite("BullCycleModel：黄体与卵泡期的变异、黄体效应的起止、无排卵")
struct BullCycleTests {

    private static func profile(
        kind: ReproductiveProfile.Kind = .natural, follicular: Double = 16, luteal: Double = 12.5,
        follicularSD: Double = 4, lutealSD: Double = 1.5
    ) -> ReproductiveProfile {
        ReproductiveProfile(
            kind: kind, logging: .untracked, meanFollicularDays: follicular, meanLutealDays: luteal,
            follicularSD: follicularSD, lutealSD: lutealSD
        )
    }

    private static func sample(_ profile: ReproductiveProfile, cycles count: Int) -> [MenstrualCycle] {
        var g = SeededGenerator(seed: 42)
        let cycles = BullCycleModel.cycles(days: Int(profile.meanCycleDays * Double(count)), profile: profile, generator: &g)
        return cycles
    }

    private static func meanAndSD(_ values: [Double]) -> (mean: Double, sd: Double) {
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count - 1)
        return (mean, variance.squareRoot())
    }

    @Test("Bull：1000 个周期的黄体长均值 ≈ μ_L（±0.3）、SD ≈ σ_L（±0.2）", arguments: [(12.5, 1.5), (11.2, 0.9), (13.8, 1.9)])
    func lutealLengthMatchesParameters(luteal: Double, lutealSD: Double) {
        let profile = Self.profile(luteal: luteal, lutealSD: lutealSD)
        let cycles = Self.sample(profile, cycles: 1_050)
        let lutealLengths = cycles.filter(\.isOvulatory).map { Double($0.lutealDays) }
        #expect(lutealLengths.count >= 900)
        let stats = Self.meanAndSD(lutealLengths)
        #expect(abs(stats.mean - luteal) <= 0.3, "均值 \(stats.mean)")
        #expect(abs(stats.sd - lutealSD) <= 0.2, "SD \(stats.sd)")
        // 无排卵约 5%。
        let anovulatory = Double(cycles.filter { !$0.isOvulatory }.count) / Double(cycles.count)
        #expect(anovulatory > 0.02 && anovulatory < 0.09)
    }

    @Test("Bull：周期长的方差主要来自卵泡期（卵泡方差 / 总方差 > 0.7，σ_F ≥ 2σ_L 时）")
    func follicularDominatesLengthVariance() {
        for (follicularSD, lutealSD) in [(3.0, 1.5), (4.5, 1.2), (5.0, 2.0)] {
            let profile = Self.profile(follicularSD: follicularSD, lutealSD: lutealSD)
            let ovulatory = Self.sample(profile, cycles: 1_000).filter(\.isOvulatory)
            let follicular = Self.meanAndSD(ovulatory.compactMap { $0.follicularDays.map(Double.init) }).sd
            let length = Self.meanAndSD(ovulatory.map { Double($0.length) }).sd
            #expect(follicular * follicular / (length * length) > 0.7, "σ_F \(follicularSD)、σ_L \(lutealSD)")
        }
    }

    /// 阶段 7 人群里前几名有自然周期的女性（种子 20260923）。
    private static func naturalWomen(count: Int) -> [SyntheticUser] {
        var found: [SyntheticUser] = []
        var index = 0
        while found.count < count, index < 60 {
            let user = SyntheticUser.generate(populationSeed: 20_260_923, userIndex: index, dayRange: 700...700)
            if let kind = user.traits.reproductive?.kind, kind == .natural || kind == .intrauterineCopper {
                found.append(user)
            }
            index += 1
        }
        return found
    }

    @Test("黄体效应从排卵夜起、到下次开始前止")
    func lutealEffectSpansOvulationToNextStart() {
        let users = Self.naturalWomen(count: 3)
        #expect(users.count == 3)
        var checked = 0
        for user in users {
            for cycle in user.cycles where cycle.isOvulatory && cycle.start >= 1 && cycle.nextStart < user.nights.count {
                let ovulation = cycle.start + cycle.ovulationDay
                #expect(user.nights[ovulation - 1].lutealWeight == 0)
                #expect(user.nights[ovulation].lutealWeight > 0)
                #expect(user.nights[cycle.nextStart - 1].lutealWeight > 0)
                #expect(user.nights[cycle.nextStart].lutealWeight == 0)
                #expect((cycle.start..<ovulation).allSatisfy { user.nights[$0].lutealWeight == 0 })
                #expect((ovulation..<cycle.nextStart).allSatisfy { user.nights[$0].lutealWeight > 0 })
                #expect(user.cyclePhase(night: ovulation - 1) == .follicular && user.cyclePhase(night: ovulation) == .luteal)
                checked += 1
            }
        }
        #expect(checked > 40)
    }

    @Test("无排卵周期没有黄体效应（相位为无相位）")
    func anovulatoryCyclesHaveNoLutealEffect() {
        var checked = 0
        for user in Self.naturalWomen(count: 6) {
            for cycle in user.cycles where !cycle.isOvulatory && cycle.start >= 0 && cycle.nextStart <= user.nights.count {
                #expect((cycle.start..<cycle.nextStart).allSatisfy { user.nights[$0].lutealWeight == 0 })
                #expect((cycle.start..<cycle.nextStart).allSatisfy { user.cyclePhase(night: $0) == .unknown })
                checked += 1
            }
        }
        #expect(checked > 0)
        // 抽样器本身：无排卵周期的长度按卵泡 + 14。
        let cycles = Self.sample(Self.profile(kind: .intrauterineHormonal), cycles: 200)
        let anovulatory = cycles.filter { !$0.isOvulatory }
        #expect(anovulatory.count > 60)
        #expect(anovulatory.allSatisfy { $0.lutealDays == 0 && $0.length - ($0.follicularDays ?? 0) == 14 })
    }
}
