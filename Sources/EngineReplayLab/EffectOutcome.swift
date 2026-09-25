import Foundation
import ModelEngine
import VitalsCore

/// 一次注入效应的检出结果，并附成对空跑在同一窗口里的「背景命中」（没有效应时同一判据也会响的概率）。
public struct EffectOutcome: Sendable, Equatable {

    public enum Kind: String, Sendable, CaseIterable, Comparable {
        case infection
        case vaccine
        case vo2MaxDecline
        case stepsDecline
        case sleepIrregularity
        case restingHeartRateRise
        case hrvDecline
        case hrvFastDecline
        case hrvRise

        public static func < (lhs: Kind, rhs: Kind) -> Bool {
            (allCases.firstIndex(of: lhs) ?? 0) < (allCases.firstIndex(of: rhs) ?? 0)
        }

        public var title: String {
            switch self {
            case .infection: "感染簇"
            case .vaccine: "疫苗簇"
            case .vo2MaxDecline: "VO2 max 8 周下降"
            case .stepsDecline: "步数持续下降"
            case .sleepIrregularity: "睡眠中点 SD 上升"
            case .restingHeartRateRise: "睡眠 RHR 缓慢上升"
            case .hrvDecline: "ln rMSSD 缓慢下降（长期层）"
            case .hrvFastDecline: "ln rMSSD 较快下降（长期层）"
            case .hrvRise: "ln rMSSD 回升（长期层）"
            }
        }
    }

    public let kind: Kind
    public let scenario: ReplayScenario
    public let cohort: UserTraits.Cohort
    public let startNight: Int
    /// 急性：峰值 RHR 升高（bpm）；慢变化：总量（mL/kg/min、步/日、附加抖动分钟）。
    public let size: Double
    /// 检出延迟（夜，从效应首夜算）；窗内没检出为 nil。急性簇的判据是确认层红色，慢变化是对应层对应通道的发现。
    public let delay: Int?
    /// 急性簇：窗内 R2 候选（黄）的延迟。
    public let yellowDelay: Int?
    /// 疫苗簇：R3 事后改标 TRANSIENT_IMMUNE。
    public let revoked: Bool
    /// 成对空跑在同一窗口里同一判据命中。
    public let backgroundHit: Bool

    public var detected: Bool { delay != nil }

    public init(
        kind: Kind, scenario: ReplayScenario, cohort: UserTraits.Cohort, startNight: Int, size: Double,
        delay: Int?, yellowDelay: Int?, revoked: Bool, backgroundHit: Bool
    ) {
        self.kind = kind
        self.scenario = scenario
        self.cohort = cohort
        self.startNight = startNight
        self.size = size
        self.delay = delay
        self.yellowDelay = yellowDelay
        self.revoked = revoked
        self.backgroundHit = backgroundHit
    }
}
