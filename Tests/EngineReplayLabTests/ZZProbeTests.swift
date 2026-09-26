import Foundation
import ModelEngine
import Testing
@testable import EngineReplayLab

struct ZZProbeTests {
    @Test func probe() {
        var lines: [String] = []
        for seed: UInt64 in [20_260_923, 20_260_926] {
            for index in 0..<8 {
                let user = SyntheticUser.generate(populationSeed: seed, userIndex: index, dayRange: 480...490, population: .phase7)
                let journal = BehaviorTruth.usesJournal(user: user)
                let truths = BehaviorTruth.nights(user: user)
                let logged = truths.filter(\.alcoholLogged).count
                lines.append("\(seed)/\(index) journal=\(journal) nights=\(user.nights.count) logged=\(logged)")
            }
        }
        #expect(Bool(false), "\(lines.joined(separator: "\n"))")
    }
}
