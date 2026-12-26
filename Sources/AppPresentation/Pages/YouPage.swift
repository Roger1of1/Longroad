import Foundation
import Insights
import SceneEngine
import VitalsCore

/// The page behind the person (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2, You today). Pure. It never gives the person an age: he looks
/// like a kid, like himself, or old, and why.
public enum YouPage {

    /// `sleep`: last night's hours beside the usual night's; `bedtime`: the two clocks of a late night; `steps`: yesterday's beside a usual
    /// day's. The headline is the person's own answer in the picture (`SceneAnswer.you`), so the two can never differ.
    public static func answer(
        person: FigureAgeReadout.State, sleep: SleepAgainstUsual?, bedtime: BedtimeAgainstUsual?, steps: AgainstUsual?, call: DayCall
    ) -> PageAnswer {
        let headline: CatalogLine = SceneAnswer.you(person, sleep: sleep).sentence
        guard case .reading(let today) = person else {
            return PageAnswer(headline: headline, line: CatalogLine("detail.figureAge.line.waiting"), advice: CatalogLine("detail.advice.comes"))
        }
        return PageAnswer(
            headline: headline, line: line(today, sleep: sleep, bedtime: bedtime, steps: steps), advice: FigureAgeAdvice.make(today, call: call)
        )
    }

    /// What the headline comes from, beside the usual. Hours asleep, the clock and steps are numbers everybody reads; the heart is said in
    /// words, with what often moves it, and its number is behind "See the numbers".
    private static func line(
        _ today: FigureAgeReadout, sleep: SleepAgainstUsual?, bedtime: BedtimeAgainstUsual?, steps: AgainstUsual?
    ) -> CatalogLine? {
        let isOld: Bool = today.level == .old
        switch today.shownReason {
        case .sleepLength:
            return SceneAnswer.slept(today, sleep)
        case .usual:
            return today.level == .middle ? SceneAnswer.slept(today, sleep) : CatalogLine("detail.figureAge.line.together")
        case .nightHeart:
            return CatalogLine(isOld ? "detail.figureAge.line.heart.less" : "detail.figureAge.line.heart.calmer")
        case .movement:
            // The record weighs yesterday against eight weeks, the usual day beside it is its own: where the two disagree the words stand alone.
            guard let steps, steps.value != 1, isOld ? steps.value < steps.usual : steps.value > steps.usual else {
                return CatalogLine(isOld ? "detail.figureAge.line.steps.fewer" : "detail.figureAge.line.steps.more")
            }
            return CatalogLine(
                "detail.figureAge.line.steps \(CatalogLine.text) \(CatalogLine.text)", .count(steps.value), .count(steps.usual)
            )
        case .lateBedtime:
            return bedtime.map { bedtime in
                CatalogLine("detail.figureAge.line.bedtime \(CatalogLine.text) \(CatalogLine.text)", .time(bedtime.bedtime), .time(bedtime.usual))
            }
        case .strain:
            return CatalogLine("detail.figureAge.line.hardNights")
        case .unwell, .travel:
            return nil
        }
    }
}

/// When the person went to bed last night beside when they usually do: the two clocks behind "You went to bed late". Both or neither, and
/// only where last night's is later by more than the half hour every other sentence calls "as usual" (`NightHours.mostMinutesAsUsual`).
public struct BedtimeAgainstUsual: Sendable, Equatable {
    public let bedtime: Date
    /// The usual hour, on whatever day it was worked out for: only its clock is said.
    public let usual: Date

    public init(bedtime: Date, usual: Date) {
        self.bedtime = bedtime
        self.usual = usual
    }

    public static func make(bedtime: Date?, usual: Date?, calendar: Calendar) -> BedtimeAgainstUsual? {
        guard let bedtime, let usual else { return nil }
        let later: Int = minute(bedtime, calendar) - minute(usual, calendar)
        // On the clock's circle, the nearer way round: 12:40 AM is 70 minutes later than 11:30 PM.
        let turned: Int = (later + 720 + 1_440) % 1_440 - 720
        return turned > NightHours.mostMinutesAsUsual ? BedtimeAgainstUsual(bedtime: bedtime, usual: usual) : nil
    }

    private static func minute(_ date: Date, _ calendar: Calendar) -> Int {
        calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
    }
}
