import Foundation
import ModelEngine

/// 用户什么时候标「身体不适」（阶段 7 Task 2，计划「身体不适标签」；B3 的基线保护与 T21 的对齐用）。
///
/// - 急性注入：每个感染簇有 50% 被标（逐簇独立，裁定值），从簇的第 2–3 夜（下标 +1 或 +2）起标、到簇末 + 1 夜。
/// - 空跑：每人每年 0.3 次「只是觉得不舒服」的 2–4 夜标签（Poisson），没有生理效应。它们在急性注入里照样在（同一个人的生活）。
///
/// 取数：`ReplaySeed.Stream.unwellTags` 一条流：先空跑的无效应标签（次数 + 每个 2 个数），再每个感染簇 2 个数（簇数随场景变，放在最后）。
/// 阶段 6 人群为空。
public enum UnwellTagBehavior {

    public static let infectionTagProbability = 0.5
    static let infectionStartOffset: ClosedRange<Int> = 1...2
    public static let spuriousTagsPerYear = 0.3
    static let spuriousLength: ClosedRange<Int> = 2...4

    public static func tags(user: SyntheticUser, effects: [InjectedEffect]) -> [UnwellTag] {
        guard user.traits.population == .phase7 else { return [] }
        var g = SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .unwellTags
        ))
        let days = user.nights.count
        var tags: [UnwellTag] = []
        let count = g.poisson(spuriousTagsPerYear * Double(days) / 365.25)
        for _ in 0..<count {
            let start = g.integer(0, max(0, days - 1))
            let length = g.integer(spuriousLength.lowerBound, spuriousLength.upperBound)
            tags.append(UnwellTag(firstNight: start, lastNight: min(days - 1, start + length - 1), followsInfection: false))
        }
        for effect in effects {
            guard case .acute(let cluster) = effect, cluster.kind == .infection else { continue }
            let tagged = g.bernoulli(infectionTagProbability)
            let offset = g.integer(infectionStartOffset.lowerBound, infectionStartOffset.upperBound)
            guard tagged else { continue }
            let first = min(cluster.startNight + offset, cluster.lastNight)
            tags.append(UnwellTag(firstNight: first, lastNight: min(days - 1, cluster.lastNight + 1), followsInfection: true))
        }
        return tags.sorted { ($0.firstNight, $0.lastNight) < ($1.firstNight, $1.lastNight) }
    }
}
