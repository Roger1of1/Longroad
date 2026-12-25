import ActionEngine
import Foundation
import Insights
import VitalsCore

/// What a day's numbers are set beside (25 December 2026, D-UI-25, `docs/plans/2026-12-24-clear-first-minute.md`, section 3.13 (e)): the
/// person's own usual night, the steps of their typical day and their age, read together (`InsightsService.usualDay(today:)`) so that a
/// picture needs one read of the store for them.
///
/// Pure, like `TypicalSteps`: it runs off the Mac.
public struct UsualDay: Sendable, Equatable {
    public let night: UsualNight
    /// The steps of a typical day (`TypicalSteps.of`); nil with too few days.
    public let steps: Double?
    /// The person's age in whole years, as the walk's length counts it; nil: not known.
    public let ageYears: Double?

    public init(night: UsualNight, steps: Double?, ageYears: Double?) {
        self.night = night
        self.steps = steps
        self.ageYears = ageYears
    }
}

extension DayReadout {

    /// The numbers a picture carries. `report`: the report of today's own settlement, nil when the picture is not of today's cycle (a
    /// stale one, a night still awaited) or its night is last night no more (`LastNight`), so no number is ever another day's.
    /// `advice`: what the day's sentence asks for; a walk carries the steps its length comes from. `isAgeRepeated`: the record's
    /// `repeatsTheMorningBefore`.
    public init?(report: DailyReport?, usual: UsualDay?, advice: DayAdvice?, isAgeRepeated: Bool) {
        let percent: Int? = report?.readiness?.percentOffUsual()
        var steps: WalkSteps?
        if case .walk(let minutes) = advice {
            steps = TypicalSteps.behindWalk(minutes: minutes, typical: usual?.steps, ageYears: usual?.ageYears)
        }
        self.init(
            night: NightHours(asleepHours: report?.coverage.asleepHours, usualHours: usual?.night.hours),
            recoveryPercent: percent.flatMap { abs($0) >= ReadinessSummary.leastPercentOffUsual ? $0 : nil },
            walkSteps: steps, isAgeRepeated: isAgeRepeated
        )
    }
}
