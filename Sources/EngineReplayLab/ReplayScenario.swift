import Foundation
import ModelEngine

/// 一个用户上跑的一种回放 = 注入什么效应 × 数据按什么口径生成。
/// 同一用户的所有场景共享同一生活计划与同一组噪声：注入跑与同口径的空跑逐夜成对，差别只来自效应本身。
public struct ReplayScenario: Hashable, Sendable, Comparable {

    /// 注入的效应。
    public enum Effects: Hashable, Sendable {
        /// 空假设：没有疾病、没有长期变化。
        case none
        /// 感染簇与疫苗簇交替，间隔约 90 天。
        case acute
        /// VO2 max 8 周下降、步数 8 周下降、作息不规律 8 周上升，错开放在同一次回放里（三条通道互不相干）。
        case slow(SlowMagnitude)
        /// 睡眠 RHR 缓慢上升 +0.1 bpm/日、持续 8 周（之后保持）：确认层冻结上限（R4-5-1）要让长期层学到的那种变化。
        /// 单独成一个场景，不混进 `slow`：它会改确认层与急性规则，混进去会连带改动 `slow` 场景里行为层的红色屏蔽。
        case restingHeartRateRise
        /// ln rMSSD 缓慢下降 −0.12 ln、8 周爬坡后保持（实地核对 1 的追加验证 (b)）：R-F1 的 28 日滚动带跟得上这种速度，
        /// 量它会不会被长期层或周报接住。单独成一个场景，理由同上。
        case hrvDecline
        /// ln rMSSD 较快下降 −0.24 ln / 8 周（裁定 R-F2 的验证：速度是缓慢下降的两倍）。单独成一个场景，理由同上。
        case hrvFastDecline
        /// ln rMSSD 回升 +0.12 ln / 8 周（裁定 R-F2 的验证：「好转」方向，缓慢下降的镜像）。单独成一个场景，理由同上。
        case hrvRise
        /// 高原行（阶段 7 Task 2，`AltitudeTrip`）：30% 的用户每年 1–2 次 3–10 夜，与空跑成对（W 表）。
        case altitudeTrips
        /// WHOOP 睡眠 RHR 读数第 300 ± 30 夜起 +6 bpm（阶段 7 Task 2，`WhoopStepChange`；X 表）。
        case whoopStep
    }

    /// 数据口径。`production` 是生产路径的真实行为；其余是敏感性对照，用来把「算法」与「数据形状」分开。
    public enum DataVariant: String, Hashable, Sendable, CaseIterable {
        /// 生产口径：RHR 为整数（WHOOP API）、没戴 WHOOP 的夜让前一周期延长、Apple 窗只含起床那一个白天
        ///（`DayBoundary.daytimeWindow` 的 18 h 上限，2026-09-24 起）。
        case production
        /// RHR 不取整。
        case unroundedRHR
        /// 2026-09-24 之前的 Apple 窗口径：延长的周期把两三个白天的步数与站立累加进一行（行值与第 8 节那次回放逐位相同），
        /// 其余同生产口径。用来单独量出窗口修正对各层的影响（采纳后的第一次回放与采纳前的预测对照）。
        case legacyAppleWindows
        /// 只留 AR(1) 噪声与 RHR 取整：没有饮酒、训练、晚睡、时差、黄体期、热夜、季节、慢波动的生理效应，也没有缺失。
        /// 日历与标签照旧（周末、训练日、出行仍打标签），量的是方法本身在「理想数据」上的误报。
        case noiseOnly
        /// 生产口径 + ln rMSSD 的月尺度慢波动（裁定 R-F3 的「慢波动空跑」，`HRVWander.Shape.weeklyAR1`）：周节点上的平稳 AR(1)，
        /// 节点间线性插值。合成人群的 ln rMSSD 原本只有季节项与夜间 AR(1)，真人的压力期、训练周期、作息阶段会让 HRV 按月起伏；
        /// 这是一个空假设（没有持续的变化），长期层在它上面报的都算误报。
        case hrvWander
        /// 同上，慢波动换成正弦（`HRVWander.Shape.sinusoid`）：振幅 0.03–0.05 ln、周期 6–12 周、相位随机。敏感性对照，不进约束。
        case hrvWanderSinusoid
        /// 只戴 Apple Watch（阶段 7 车道 I Task 29）：同一个人同一段生活，夜间读数换成 Apple Watch 的（`AppleReadingModel`：机型、
        /// 戴表率、设备偏移与噪声），记录经生产的 `AppleNightAssembler` 合成（`AppleRecordAssembler`）；与 WHOOP 口径成对。
        case appleWatch
        /// Apple 口径的消融（车道 I T33c 诊断，`AppleAblation`）：每夜都戴。
        case appleWatchFullWear
        /// 同上：睡眠 RHR 没有逐夜噪声。
        case appleWatchQuietRHR
        /// 同上：呼吸率没有设备噪声。
        case appleWatchQuietRespiration
        /// 同上：各机型都有腕温、没有前几夜的空窗。
        case appleWatchWristTemperatureEverywhere
        /// 同上：以上全部。
        case appleWatchAllIdeal
        /// 车道 I T33b（裁定 R-P7-I24）：只戴 Apple Watch、显式取白天负荷的一种用法（L∅ / L0 / L1）；测量层同 `appleWatch`。
        /// `appleWatch` 本身跟生产（`EngineParameters.Covariates.appleLoadProduction`），这三个不随生产变，第 36 节的三行用它们。
        case appleWatchLoadNone
        case appleWatchLoadStrain
        case appleWatchLoadColumn
        /// TS-6 realism variants (`docs/plans/2026-11-02-replay-realism-generator-preregistration.md`, section 3.8): new null
        /// data variants built from the production person (`RealismModel`, random streams 20–24). Each changes only the quantities
        /// its mechanisms name; the WHOOP forms are read like `production`, the Apple forms like `appleWatch`.
        /// V1, G1: wear as a persistent, heterogeneous process (WHOOP path).
        case realismWear
        /// V1a, G1 on the Apple path.
        case appleWatchRealismWear
        /// V2, G2: Student-t tails for ln RMSSD, respiratory rate and skin temperature.
        case realismTails
        /// V3, G3: more nightly noise in ln RMSSD.
        case realismHRVNoise
        /// V4, G4: skin temperature less persistent and noisier.
        case realismSkinTemperature
        /// V5, G5: sleep more irregular and less weekly.
        case realismSleep
        /// V6, G5 + G6: weaker weekend drinking.
        case realismSleepWeekend
        /// V7: every mechanism whose single variant passed the realism gate (WHOOP path).
        case realismAll
        /// V7r: as V7, wear not forced around injected clusters.
        case realismAllRealWear
        /// V7a: V7 with its Apple measurement parts (Apple path).
        case appleWatchRealismAll
        /// V7ar: as V7a, wear not forced around injected clusters.
        case appleWatchRealismAllRealWear

        /// Apple 口径（含消融）对应的消融；WHOOP 的各口径为 nil。
        public var appleAblation: AppleAblation? {
            switch self {
            case .appleWatch: .baseline
            case .appleWatchFullWear: .fullWear
            case .appleWatchQuietRHR: .quietRHR
            case .appleWatchQuietRespiration: .quietRespiration
            case .appleWatchWristTemperatureEverywhere: .wristTemperatureEverywhere
            case .appleWatchAllIdeal: .all
            case .appleWatchLoadNone, .appleWatchLoadStrain, .appleWatchLoadColumn: .baseline
            case .appleWatchRealismWear, .appleWatchRealismAll, .appleWatchRealismAllRealWear: .baseline
            case .production, .unroundedRHR, .legacyAppleWindows, .noiseOnly, .hrvWander, .hrvWanderSinusoid: nil
            case .realismWear, .realismTails, .realismHRVNoise, .realismSkinTemperature, .realismSleep, .realismSleepWeekend,
                 .realismAll, .realismAllRealWear: nil
            }
        }

        /// 只戴 Apple Watch（原口径或它的消融）。
        public var isAppleWatch: Bool { appleAblation != nil }

        /// Apple 口径用的白天负荷用法（车道 I T33b）：三个显式口径各自的，其余 Apple 口径跟生产；WHOOP 口径为 nil。
        public var appleLoad: AppleLoadUse? {
            switch self {
            case .appleWatchLoadNone: .off
            case .appleWatchLoadStrain: .strainSlot
            case .appleWatchLoadColumn: .regressionColumn
            default: isAppleWatch ? EngineParameters.Covariates.appleLoadProduction : nil
            }
        }
    }

    /// 慢变化的幅度档。
    public enum SlowMagnitude: String, Hashable, Sendable, CaseIterable, Comparable {
        /// 约 2 倍规格的实际意义阈 / MCID。
        case moderate
        /// 约 4 倍。
        case large

        public static func < (lhs: SlowMagnitude, rhs: SlowMagnitude) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }

        /// VO2 max 8 周总变化，mL/kg/min（MCID 1.0，规格 7.2）。
        public var vo2MaxTotal: Double {
            switch self {
            case .moderate: -2.0
            case .large: -4.0
            }
        }

        /// 日步数 8 周总变化（实际意义阈 −1,000，规格 7.3）。
        public var stepsTotal: Double {
            switch self {
            case .moderate: -2_000
            case .large: -4_000
            }
        }

        /// 作息不规律注入的附加抖动 SD，分钟。周内睡眠中点 SD 基线约 35–55 分钟，75 分钟附加抖动约 +40 分钟、
        /// 120 分钟约 +80 分钟（实际意义阈 +30，规格 7.3）。
        public var irregularityAddedSD: Double {
            switch self {
            case .moderate: 75
            case .large: 120
            }
        }

        public var title: String {
            switch self {
            case .moderate: "中等幅度"
            case .large: "大幅度"
            }
        }
    }

    public let effects: Effects
    public let data: DataVariant

    public init(effects: Effects, data: DataVariant = .production) {
        self.effects = effects
        self.data = data
    }

    /// 主空跑（生产口径）。
    public static let null = ReplayScenario(effects: .none)
    public static let acute = ReplayScenario(effects: .acute)
    public static func slow(_ magnitude: SlowMagnitude, data: DataVariant = .production) -> ReplayScenario {
        ReplayScenario(effects: .slow(magnitude), data: data)
    }
    public static let restingHeartRateRise = ReplayScenario(effects: .restingHeartRateRise)
    public static let hrvDecline = ReplayScenario(effects: .hrvDecline)
    public static let hrvFastDecline = ReplayScenario(effects: .hrvFastDecline)
    public static let hrvRise = ReplayScenario(effects: .hrvRise)
    public static let altitudeTrips = ReplayScenario(effects: .altitudeTrips)
    public static let whoopStep = ReplayScenario(effects: .whoopStep)
    /// Apple 单持的空跑与急性注入（阶段 7 车道 I Task 29）。
    public static let appleNull = ReplayScenario(effects: .none, data: .appleWatch)
    public static let appleAcute = ReplayScenario(effects: .acute, data: .appleWatch)
    /// Apple 口径消融的空跑与急性注入（车道 I T33c）。
    public static func apple(_ ablation: AppleAblation, effects: Effects) -> ReplayScenario {
        ReplayScenario(effects: effects, data: ablation.dataVariant)
    }

    /// 没有注入效应。
    public var isNull: Bool { effects == .none }

    /// 同口径的空跑（注入跑的成对对照）。
    public var pairedNull: ReplayScenario { ReplayScenario(effects: .none, data: data) }

    private var order: (Int, Int) {
        let effectOrder: Int
        switch effects {
        case .none: effectOrder = 0
        case .acute: effectOrder = 1
        case .slow(let magnitude): effectOrder = 2 + (SlowMagnitude.allCases.firstIndex(of: magnitude) ?? 0)
        case .restingHeartRateRise: effectOrder = 2 + SlowMagnitude.allCases.count
        case .hrvDecline: effectOrder = 3 + SlowMagnitude.allCases.count
        case .hrvFastDecline: effectOrder = 4 + SlowMagnitude.allCases.count
        case .hrvRise: effectOrder = 5 + SlowMagnitude.allCases.count
        case .altitudeTrips: effectOrder = 6 + SlowMagnitude.allCases.count
        case .whoopStep: effectOrder = 7 + SlowMagnitude.allCases.count
        }
        return (effectOrder, DataVariant.allCases.firstIndex(of: data) ?? 0)
    }

    public static func < (lhs: ReplayScenario, rhs: ReplayScenario) -> Bool {
        lhs.order < rhs.order
    }

    /// 报告里用的中文名。
    public var title: String {
        let base: String
        switch effects {
        case .none: base = "空假设"
        case .acute: base = "急性注入"
        case .slow(let magnitude): base = "慢变化注入（\(magnitude.title)）"
        case .restingHeartRateRise: base = "缓慢 RHR 上升注入（+0.1 bpm/日 × 8 周）"
        case .hrvDecline: base = "缓慢 HRV 下降注入（ln rMSSD −0.12 × 8 周）"
        case .hrvFastDecline: base = "较快 HRV 下降注入（ln rMSSD −0.24 × 8 周）"
        case .hrvRise: base = "HRV 回升注入（ln rMSSD +0.12 × 8 周）"
        case .altitudeTrips: base = "高原行（2000–3500 m，3–10 夜）"
        case .whoopStep: base = "WHOOP 睡眠 RHR 读数阶跃（+6 bpm）"
        }
        switch data {
        case .production: return base
        case .unroundedRHR: return base + "·RHR 不取整"
        case .legacyAppleWindows: return base + "·Apple 窗旧口径（多日累加）"
        case .noiseOnly: return base + "·只有噪声"
        case .hrvWander: return base + "·ln rMSSD 月尺度慢波动"
        case .hrvWanderSinusoid: return base + "·ln rMSSD 正弦慢波动"
        case .appleWatch: return base + "·只戴 Apple Watch"
        case .appleWatchFullWear, .appleWatchQuietRHR, .appleWatchQuietRespiration, .appleWatchWristTemperatureEverywhere,
             .appleWatchAllIdeal:
            return base + "·只戴 Apple Watch" + (data.appleAblation.map { "（\($0.title)）" } ?? "")
        case .appleWatchLoadNone: return base + "·只戴 Apple Watch（L∅：不用负荷）"
        case .appleWatchLoadStrain: return base + "·只戴 Apple Watch（L0：负荷进 strain 槽）"
        case .appleWatchLoadColumn: return base + "·只戴 Apple Watch（L1：负荷进回归块）"
        case .realismWear, .appleWatchRealismWear, .realismTails, .realismHRVNoise, .realismSkinTemperature, .realismSleep,
             .realismSleepWeekend, .realismAll, .realismAllRealWear, .appleWatchRealismAll, .appleWatchRealismAllRealWear:
            return base + " · realism " + (RealismVariant(data).map(\.id) ?? data.rawValue)
        }
    }
}
