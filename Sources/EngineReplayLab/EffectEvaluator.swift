import Foundation
import ModelEngine
import VitalsCore

/// 效应的检出窗与判据。
public enum EffectEvaluator {

    /// 慢变化的检出窗长度（夜）：8 周爬坡 + 8 周。
    public static let slowWindowNights = 112
    /// 感染簇：到簇末再 2 夜（红色要连续两夜越阈）。
    static let infectionTailNights = 2
    /// 疫苗簇：首夜起 6 夜（R3 窗是簇的第 3–4 夜）。
    static let vaccineWindowNights = 6

    /// 要检出的效应的种类；高原行与 WHOOP 读数阶跃不是要检出的效应（它们各有自己的表，W、X），为 nil。
    public static func kind(of effect: InjectedEffect) -> EffectOutcome.Kind? {
        switch effect {
        case .acute(let cluster):
            cluster.kind == .infection ? .infection : .vaccine
        case .slow(let change):
            switch change.kind {
            case .vo2MaxDecline: .vo2MaxDecline
            case .stepsDecline: .stepsDecline
            case .sleepIrregularity: .sleepIrregularity
            case .restingHeartRateRise: .restingHeartRateRise
            case .hrvDecline: .hrvDecline
            case .hrvFastDecline: .hrvFastDecline
            case .hrvRise: .hrvRise
            }
        case .altitude, .whoopStep:
            nil
        }
    }

    /// 检出窗（生活计划夜的闭区间）。高原行取段内到段尾 + 2 夜，WHOOP 阶跃取开始后 112 夜（只供 W、X 表数段内红色）。
    public static func window(of effect: InjectedEffect) -> ClosedRange<Int> {
        switch effect {
        case .acute(let cluster):
            cluster.kind == .infection
                ? cluster.startNight...(cluster.lastNight + infectionTailNights)
                : cluster.startNight...(cluster.startNight + vaccineWindowNights - 1)
        case .slow(let change):
            change.startNight...(change.startNight + slowWindowNights - 1)
        case .altitude(let trip):
            trip.nights.lowerBound...(trip.nights.upperBound + infectionTailNights)
        case .whoopStep(let step):
            step.startNight...(step.startNight + slowWindowNights - 1)
        }
    }

    static func size(of effect: InjectedEffect) -> Double {
        switch effect {
        case .acute(let cluster): cluster.peakRHR
        case .slow(let change): change.total
        case .altitude(let trip): trip.meters
        case .whoopStep(let step): step.bpm
        }
    }

    /// 现行规则下某类效应的检出事件所在的夜。
    public static func eventNights(for kind: EffectOutcome.Kind, in days: [DayTrace]) -> [Int] {
        switch kind {
        case .infection, .vaccine:
            days.filter(\.cusumIsRed).map(\.night)
        case .vo2MaxDecline:
            days.filter { $0.longTermFindings.contains { $0.key == .vo2Max && !$0.isImprovement } }.map(\.night)
        case .stepsDecline:
            days.filter { $0.behaviorFindings.contains { $0.key == .steps } }.map(\.night)
        case .sleepIrregularity:
            days.filter { $0.behaviorFindings.contains { $0.key == .sleepOnsetShift } }.map(\.night)
        case .restingHeartRateRise:
            days.filter { $0.longTermFindings.contains { $0.key == .sleepRHR && !$0.isImprovement } }.map(\.night)
        case .hrvDecline, .hrvFastDecline:
            // 2.11.0 起长期层有 ln rMSSD 通道（裁定 R-F2）：检出 = 长期层 ln rMSSD 恶化发现。第 13 节 Q 表的「周报候选」口径见
            // `digestCandidateNights`（`HRVChangeOutcome` 仍按它记，与 2.10.0 对照）。
            days.filter { $0.longTermFindings.contains { $0.key == .lnRMSSD && !$0.isImprovement } }.map(\.night)
        case .hrvRise:
            days.filter { $0.longTermFindings.contains { $0.key == .lnRMSSD && $0.isImprovement } }.map(\.night)
        }
    }

    /// 周报候选口径（第 13 节 Q 表）：下降类 = 窗内任何一条长期层恶化或行为层发现；回升 = 任何一条长期层好转。
    /// 比「对应通道的发现」宽：不管是哪个特征、方向对就算，量的是「这周的周报里有没有一条方向相符的东西」。
    public static func digestCandidateNights(for kind: EffectOutcome.Kind, in days: [DayTrace]) -> [Int] {
        switch kind {
        case .hrvRise:
            days.filter { $0.longTermFindings.contains(where: \.isImprovement) }.map(\.night)
        default:
            days.filter { day in
                day.longTermFindings.contains { !$0.isImprovement } || !day.behaviorFindings.isEmpty
            }.map(\.night)
        }
    }

    /// 窗内第一个事件的延迟；没有为 nil。
    public static func delay(eventNights: [Int], window: ClosedRange<Int>) -> Int? {
        eventNights.filter(window.contains).min().map { $0 - window.lowerBound }
    }

    /// 一次注入跑的全部效应结果（成对空跑给背景命中）。
    public static func outcomes(
        trace: UserRunTrace, nullTrace: UserRunTrace, cohort: UserTraits.Cohort
    ) -> [EffectOutcome] {
        trace.effects.compactMap { effect -> EffectOutcome? in
            guard let kind = kind(of: effect) else { return nil }
            let window = window(of: effect)
            let events = eventNights(for: kind, in: trace.days)
            let background = eventNights(for: kind, in: nullTrace.days)
            let yellowDelay: Int?
            var revoked = false
            switch effect {
            case .acute(let cluster):
                yellowDelay = delay(eventNights: trace.days.filter(\.isYellow).map(\.night), window: window)
                if cluster.kind == .vaccine {
                    revoked = trace.days.contains { day in
                        (cluster.startNight...(cluster.startNight + 3)).contains(day.night)
                            && trace.finalRelabels[day.row] == .transientImmune
                    }
                }
            case .slow, .altitude, .whoopStep:
                yellowDelay = nil
            }
            return EffectOutcome(
                kind: kind, scenario: trace.scenario, cohort: cohort, startNight: effect.startNight,
                size: size(of: effect), delay: delay(eventNights: events, window: window), yellowDelay: yellowDelay,
                revoked: revoked, backgroundHit: delay(eventNights: background, window: window) != nil
            )
        }
    }
}
