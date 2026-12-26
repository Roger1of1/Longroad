import Foundation
import Insights
import SceneEngine
import VitalsCore

/// The page behind the person (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2, You today). Pure. It never gives the person an age: he looks
/// like a kid, like himself, or old, and why.
public enum YouPage {

    /// `mark`: the person's own "not feeling well" (`UnwellMark`; nil: not read); `sleep`: last night's hours beside the usual night's;
    /// `bedtime`: the two clocks of a late night; `steps`: yesterday's beside a usual day's; `call` and `isEvening` (`DayCall`): what the day
    /// asks for, and whether it is over. The headline is the person's own answer in the picture (`SceneAnswer.you`), so the two can never
    /// differ, but for what the person has said since the morning.
    public static func answer(
        person: FigureAgeReadout.State, mark: UnwellMark?, sleep: SleepAgainstUsual?, bedtime: BedtimeAgainstUsual?, steps: AgainstUsual?,
        call: DayCall, isEvening: Bool
    ) -> PageAnswer {
        if feelsBetter(person, mark) {
            // Behind them lie hard nights, and what they ask for is the same.
            let advice: CatalogLine = FigureAgeAdvice.make(FigureAgeReadout(level: .old, reason: .strain), call: call, isEvening: isEvening)
            return PageAnswer(headline: CatalogLine("detail.figureAge.answer.better"), advice: advice)
        }
        let person: FigureAgeReadout.State = asMarked(person, mark)
        let headline: CatalogLine = SceneAnswer.you(person, sleep: sleep).sentence
        guard case .reading(let today) = person else {
            return PageAnswer(headline: headline, line: CatalogLine("detail.figureAge.line.waiting"), advice: CatalogLine("detail.advice.comes"))
        }
        return PageAnswer(
            headline: headline, line: line(today, sleep: sleep, bedtime: bedtime, steps: steps),
            advice: FigureAgeAdvice.make(today, call: call, isEvening: isEvening)
        )
    }

    /// While the mark is on they are unwell, whatever last night made of the look.
    private static func asMarked(_ person: FigureAgeReadout.State, _ mark: UnwellMark?) -> FigureAgeReadout.State {
        mark == .on ? .reading(FigureAgeReadout(level: .old, reason: .unwell)) : person
    }

    /// He still looks unwell, by last night, and the person has said since that they feel better.
    private static func feelsBetter(_ person: FigureAgeReadout.State, _ mark: UnwellMark?) -> Bool {
        guard mark == .over, case .reading(let today) = person else { return false }
        return today.shownReason == .unwell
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

    // MARK: Its card in Details

    /// What stands under last night's hours on their card, in a few words: the hours beside the usual on a day that is about them and on an
    /// ordinary one, else what the headline begins with ("You went to bed late"). The card says neither "old" nor "kid": his head shows it.
    /// `slept`: the hours the card gives. On an ordinary day "About as usual" under hours that no usual is known for would read as said of
    /// them, so nothing stands there; without hours it is the card's own word for the day. Nil: nothing to say.
    public static func cardLine(
        person: FigureAgeReadout.State, mark: UnwellMark?, slept: DurationParts?, sleep: SleepAgainstUsual?
    ) -> CatalogLine? {
        if feelsBetter(person, mark) { return CatalogLine("home.notebook.night.feelsBetter") }
        guard case .reading(let today) = asMarked(person, mark) else { return sleep.map(besideTheUsual) }
        let isOld: Bool = today.level == .old
        switch today.shownReason {
        case .sleepLength: return CatalogLine(isOld ? "detail.figureAge.compare.less" : "detail.figureAge.compare.more")
        case .nightHeart: return CatalogLine(isOld ? "home.notebook.night.restedPoorly" : "home.notebook.night.restedWell")
        case .movement: return CatalogLine(isOld ? "home.notebook.night.movedLess" : "home.notebook.night.movedMore")
        case .lateBedtime: return CatalogLine("home.notebook.night.lateToBed")
        case .strain: return CatalogLine("home.notebook.night.hardNights")
        case .unwell: return CatalogLine("home.notebook.night.unwell")
        case .travel: return CatalogLine("detail.slope.answer.travel")
        case .usual:
            switch today.level {
            case .child: return CatalogLine("home.notebook.night.better")
            case .middle: return sleep.map(besideTheUsual) ?? (slept == nil ? CatalogLine("detail.figureAge.compare.about") : nil)
            case .old: return CatalogLine("home.notebook.night.worse")
            }
        }
    }

    private static func besideTheUsual(_ sleep: SleepAgainstUsual) -> CatalogLine {
        if sleep.isAsUsual { return CatalogLine("detail.figureAge.compare.about") }
        return CatalogLine(sleep.difference < 0 ? "detail.figureAge.compare.less" : "detail.figureAge.compare.more")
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
