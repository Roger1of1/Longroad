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

    public static func kind(of effect: InjectedEffect) -> EffectOutcome.Kind {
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
            }
        }
    }

    /// 检出窗（生活计划夜的闭区间）。
    public static func window(of effect: InjectedEffect) -> ClosedRange<Int> {
        switch effect {
        case .acute(let cluster):
            cluster.kind == .infection
                ? cluster.startNight...(cluster.lastNight + infectionTailNights)
                : cluster.startNight...(cluster.startNight + vaccineWindowNights - 1)
        case .slow(let change):
            change.startNight...(change.startNight + slowWindowNights - 1)
        }
    }

    static func size(of effect: InjectedEffect) -> Double {
        switch effect {
        case .acute(let cluster): cluster.peakRHR
        case .slow(let change): change.total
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
        case .hrvDecline:
            // 长期层与行为层都没有 ln rMSSD 这条通道：「接住」只能是周报里出现任何一条发现（长期层恶化或行为层，`WeeklyDigestPolicy` 的候选）。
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
        trace.effects.map { effect in
            let kind = kind(of: effect)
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
            case .slow:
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
