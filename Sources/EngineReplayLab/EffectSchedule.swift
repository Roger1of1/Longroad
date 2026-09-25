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
    /// 睡眠 RHR 缓慢上升的开始夜（± 14 夜抖动）：与 VO2 同一时点——长期层启用后约 10 周，趋势 DLM 与重选都已走完。
    static let restingHeartRateRiseStart = 250
    /// 睡眠 RHR 缓慢上升的速度，bpm/日（控制者裁定 R4-5-1 的注入：+0.1 bpm/日、持续 8 周，累计 +5.6 bpm，
    /// 约 2.8 倍 MCID 2 bpm、3 倍真实量级噪声下的 MDC95_week ≈ 1.8）。
    public static let restingHeartRateRisePerDay = 0.1
    /// ln rMSSD 缓慢下降的开始夜（± 14 夜抖动）：与 VO2 同一时点，带早已建立、长期层已启用。
    static let hrvDeclineStart = 250
    /// ln rMSSD 缓慢下降的 8 周总量（实地核对 1 的追加验证 (b)，控制者给的量级）：−0.12 ln ≈ rMSSD 下降 11%，约 1.6 倍带宽下限 0.06 的两倍、
    /// 规格 6.5 单夜 MDC95 0.23 的一半——单夜看不出、只能靠多周的趋势看出来的那种变化。
    public static let hrvDeclineTotal = -0.12
    /// ln rMSSD 较快下降的 8 周总量（裁定 R-F2 的验证）：缓慢下降的两倍速度，−0.24 ln ≈ rMSSD 下降 21%。
    public static let hrvFastDeclineTotal = -0.24
    /// ln rMSSD 回升的 8 周总量（裁定 R-F2 的验证，「好转」方向）：缓慢下降的镜像，+0.12 ln ≈ rMSSD 上升 13%。
    public static let hrvRiseTotal = 0.12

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

    /// 缓慢 RHR 上升注入：一次，+0.1 bpm/日爬坡 8 周后保持（`SlowChange` 的「持续的真实变化，不回落」）。只动 RHR（`EffectLoad`）。
    /// 抖动与 `slow` 一样从效应流的开头取（各自新建发生器），所以与 VO2 下降同一个开始夜——两者在不同场景里，互不影响。
    public static func restingHeartRateRise(for user: SyntheticUser) -> [InjectedEffect] {
        var g = generator(for: user)
        let jitter = g.integer(-14, 14)
        let change = SlowChange(
            kind: .restingHeartRateRise, startNight: restingHeartRateRiseStart + jitter, rampDays: slowRampDays,
            total: restingHeartRateRisePerDay * Double(slowRampDays)
        )
        return change.startNight + slowTailNights < user.nights.count ? [.slow(change)] : []
    }

    /// ln rMSSD 缓慢下降注入：一次，−0.12 ln 在 8 周里线性爬坡后保持。只动 ln rMSSD（`EffectLoad`）。抖动取法同 `restingHeartRateRise`。
    public static func hrvDecline(for user: SyntheticUser) -> [InjectedEffect] {
        var g = generator(for: user)
        let jitter = g.integer(-14, 14)
        let change = SlowChange(kind: .hrvDecline, startNight: hrvDeclineStart + jitter, rampDays: slowRampDays, total: hrvDeclineTotal)
        return change.startNight + slowTailNights < user.nights.count ? [.slow(change)] : []
    }

    /// ln rMSSD 较快下降注入：−0.24 ln 在 8 周里线性爬坡后保持。开始夜与抖动同 `hrvDecline`（同一条效应流的开头）。
    public static func hrvFastDecline(for user: SyntheticUser) -> [InjectedEffect] {
        hrvChange(for: user, kind: .hrvFastDecline, total: hrvFastDeclineTotal)
    }

    /// ln rMSSD 回升注入：+0.12 ln 在 8 周里线性爬坡后保持。开始夜与抖动同 `hrvDecline`。
    public static func hrvRise(for user: SyntheticUser) -> [InjectedEffect] {
        hrvChange(for: user, kind: .hrvRise, total: hrvRiseTotal)
    }

    private static func hrvChange(for user: SyntheticUser, kind: SlowChange.Kind, total: Double) -> [InjectedEffect] {
        var g = generator(for: user)
        let jitter = g.integer(-14, 14)
        let change = SlowChange(kind: kind, startNight: hrvDeclineStart + jitter, rampDays: slowRampDays, total: total)
        return change.startNight + slowTailNights < user.nights.count ? [.slow(change)] : []
    }

    /// 某场景要注入的效应（空跑为空）。
    public static func effects(for scenario: ReplayScenario, user: SyntheticUser) -> [InjectedEffect] {
        switch scenario.effects {
        case .none: []
        case .acute: acute(for: user)
        case .slow(let magnitude): slow(for: user, magnitude: magnitude)
        case .restingHeartRateRise: restingHeartRateRise(for: user)
        case .hrvDecline: hrvDecline(for: user)
        case .hrvFastDecline: hrvFastDecline(for: user)
        case .hrvRise: hrvRise(for: user)
        case .altitudeTrips: AltitudeTrip.trips(for: user).map(InjectedEffect.altitude)
        case .whoopStep: WhoopStepChange.change(for: user).map { [InjectedEffect.whoopStep($0)] } ?? []
        }
    }

    private static func generator(for user: SyntheticUser) -> SeededGenerator {
        SeededGenerator(seed: ReplaySeed.derive(
            population: user.traits.populationSeed, user: user.traits.userIndex, stream: .effects
        ))
    }
}
