import Foundation
import ModelEngine

/// 注入效应的排期与幅度。只用 `ReplaySeed.Stream.effects` 一条流；每个锚点无论是否放得下都取同样多的数，
/// 所以不同回放长度的用户之间、中等与大幅度两档之间，同一锚点的抖动与幅度逐位相同（大幅度档与中等档的差别只在总量）。
public enum EffectSchedule {

    /// 感染簇首夜的锚点（± 10 夜抖动）。第一个在第 120 夜：确认层第 56 个打分夜后激活并完成首次校准，留出基线窗。
    static let infectionAnchors = [120, 300, 480, 660, 840, 1_020]
    /// 疫苗簇首夜的锚点（± 10 夜抖动），与感染交错，间隔约 90 夜：前一簇的 CUSUM 清零、改标与基线窗都已走完。
    static let vaccineAnchors = [210, 390, 570, 750, 930]
    /// 急性簇之后至少留多少夜（检出窗 + R3 窗）。
    static let acuteTailNights = 10

    /// 慢变化的开始夜（± 14 夜抖动）。VO2 在长期层启用（第 27 周 ≈ 第 182 夜）后再过约 10 周开始，
    /// 步数、作息分别再隔约 150 夜（行为层 8 周窗与长期层 8 周窗都已走出上一个效应）。
    static let vo2MaxStart = 250
    static let stepsStart = 400
    static let irregularityStart = 560
    /// 慢变化爬坡天数：规格 7.2 / 7.3 的 8 周。
    public static let slowRampDays = 56
    /// 慢变化之后至少留多少夜：爬坡 8 周 + 再 8 周检出窗。
    static let slowTailNights = 112

    /// 急性注入：感染与疫苗交替。感染 4–9 夜，峰值 RHR +4…9 bpm、呼吸率 +0.8…2.0、皮温 +0.3…0.8 °C、ln rMSSD −0.15…−0.40；
    /// 疫苗 3 夜（1、0.75、0.3），峰值 RHR +3.5…6.5、呼吸率 +0.5…1.2、皮温 +0.3…0.7、ln rMSSD −0.15…−0.35。
    /// 出处：Radin 2020 / Mishra 2020（感染 RHR +3…10 bpm）；Alavi 2022 的 +4 bpm 阈；规格 7.1 的簇长 6.2 天、疫苗 4 夜回基线。
    public static func acute(for user: SyntheticUser) -> [InjectedEffect] {
        var g = generator(for: user)
        var anchors: [(night: Int, kind: AcuteCluster.Kind)] = infectionAnchors.map { ($0, .infection) }
        anchors += vaccineAnchors.map { ($0, .vaccine) }
        anchors.sort { $0.night < $1.night }
        var effects: [InjectedEffect] = []
        for anchor in anchors {
            let jitter = g.integer(-10, 10)
            let infectionNights = g.integer(4, 9)
            let severity = (rhr: g.nextUnitOpen(), rr: g.nextUnitOpen(), skin: g.nextUnitOpen(), hrv: g.nextUnitOpen())
            let cluster: AcuteCluster
            switch anchor.kind {
            case .infection:
                cluster = AcuteCluster(
                    kind: .infection, startNight: anchor.night + jitter, nights: infectionNights,
                    peakRHR: 4 + 5 * severity.rhr,
                    peakRespiratoryRate: 0.8 + 1.2 * severity.rr,
                    peakSkinTemp: 0.3 + 0.5 * severity.skin,
                    peakLnRMSSDDrop: 0.15 + 0.25 * severity.hrv
                )
            case .vaccine:
                cluster = AcuteCluster(
                    kind: .vaccine, startNight: anchor.night + jitter, nights: 3,
                    peakRHR: 3.5 + 3 * severity.rhr,
                    peakRespiratoryRate: 0.5 + 0.7 * severity.rr,
                    peakSkinTemp: 0.3 + 0.4 * severity.skin,
                    peakLnRMSSDDrop: 0.15 + 0.2 * severity.hrv
                )
            }
            if cluster.lastNight + acuteTailNights < user.nights.count {
                effects.append(.acute(cluster))
            }
        }
        return effects
    }

    /// 慢变化注入：三条互不相干的通道错开放在同一次回放里。
    public static func slow(for user: SyntheticUser, magnitude: ReplayScenario.SlowMagnitude) -> [InjectedEffect] {
        var g = generator(for: user)
        // 与 `acute` 各自新建发生器、从流的开头取数，互不影响。
        let plan: [(kind: SlowChange.Kind, start: Int, total: Double)] = [
            (.vo2MaxDecline, vo2MaxStart, magnitude.vo2MaxTotal),
            (.stepsDecline, stepsStart, magnitude.stepsTotal),
            (.sleepIrregularity, irregularityStart, magnitude.irregularityAddedSD),
        ]
        var effects: [InjectedEffect] = []
        for item in plan {
            let jitter = g.integer(-14, 14)
            let change = SlowChange(kind: item.kind, startNight: item.start + jitter, rampDays: slowRampDays, total: item.total)
            if change.startNight + slowTailNights < user.nights.count {
                effects.append(.slow(change))
            }
        }
        return effects
    }

    private static func generator(for user: SyntheticUser) -> SeededGenerator {
        SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .effects
        ))
    }
}
