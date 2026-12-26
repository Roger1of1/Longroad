import ActionEngine
import AppPresentation
import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore

/// The four boxes of one moment beside one another. On the night of 25 December 2026 a reader walked every combination of the pages and found one
/// asking for what another, or Home, or the person in the picture advised against; these are the rules that came of it, over every combination.
struct PagesAgreeTests {

    private struct Moment {
        let advice: DayAdvice?
        let action: ActionLineFact?
        let look: FigureAgeReadout?
        let tier: StatusTier?
        let mark: UnwellMark
        let sky: Weather
        let hour: Int

        /// Home's sentence, or today's action once the sentence is about the night.
        var isEasyDay: Bool { advice == .easyDay || action != nil }
        /// Low or very low.
        var weekIsLow: Bool { tier == .care || tier == .recover }
        /// Old for anything but a day of few steps, which a walk mends and which asks nothing of the other pages.
        var looksWorn: Bool { look?.level == .old && look?.shownReason != .movement }
        var isEvening: Bool { hour >= 20 || hour < 4 }
    }

    private static let calendar = SceneAnswerTests.calendar
    /// A quarter to eleven at night.
    private static let bedtime = DayAdvice.bedtime(minuteOfDay: 1_365)

    private static let moments: [Moment] = {
        let easy = ActionLineFact(
            actionKey: ActionID.easyDay.rawValue, variant: 0, sourceKey: TriggerSource.consecutiveHardDays.rawValue, parameter: nil, basisDays: nil
        )
        // By day the sentence is about the day, from eight in the evening about the night, whatever the action was.
        let days: [(DayAdvice?, ActionLineFact?)] = [(nil, nil), (.walk(minutes: 25), nil), (.easyDay, easy)]
        let evenings: [(DayAdvice?, ActionLineFact?)] = [(nil, nil), (nil, easy), (bedtime, nil), (bedtime, easy), (.earlierNight(minutes: 40), nil)]
        let looks: [FigureAgeReadout?] = [nil] + FigureAgeLevel.allCases.flatMap { level in
            DailyFigureAge.Reason.allCases.map { reason in FigureAgeReadout(level: level, reason: reason) }
        }
        let hours: [(Int, [(DayAdvice?, ActionLineFact?)])] = [(10, days), (19, days), (20, evenings), (23, evenings), (1, evenings)]
        var all: [Moment] = []
        for (hour, lines) in hours { for (advice, action) in lines { for look in looks { for tier in [nil] + StatusTier.allCases {
            for mark in [UnwellMark.off, .on, .over] { for sky in [Weather.clear, .cloudy, .rain] {
                all.append(Moment(advice: advice, action: action, look: look, tier: tier, mark: mark, sky: sky, hour: hour))
            } }
        } } } }
        return all
    }()

    private static let slopes: [StatusTier: SlopeReadout.State] = Dictionary(uniqueKeysWithValues: StatusTier.allCases.map { tier in
        (tier, SlopeReadout.make(report: ReadoutFixtures.report(tier: tier), sceneIsDashed: false, firstRun: false))
    })

    /// The keys of the four boxes.
    private struct Boxes {
        let recovery: String
        let energy: String
        let you: String
        let steps: String
    }

    /// As the pages make them (`HomeReadouts.call`).
    private static func boxes(_ moment: Moment) -> Boxes {
        let now: Date = SceneAnswerTests.at(moment.hour)
        let person: FigureAgeReadout.State = moment.look.map { look in .reading(look) } ?? .waiting
        let slope: SlopeReadout.State = moment.tier.flatMap { tier in slopes[tier] } ?? .waiting(.lastNight)
        let call = DayCall.make(
            advice: moment.advice, action: moment.action, person: person, slope: slope, mark: moment.mark, at: now, calendar: calendar
        )
        let sky = WeatherReadout(
            current: moment.sky, title: .restOfDay(moment.sky), remaining: nil, next: [], strip: [], stripEnd: now, forecastAt: now
        )
        let road = RoadReadout(position: 0.4, steps: 4_200, heading: 6_900, cap: 10_000)
        let day = StepsPage.Day(goal: 8_000, advice: moment.advice, withWalk: 9_400, walkIsKeptUp: false, call: call, isEvening: moment.isEvening)
        let you = YouPage.answer(
            person: person, mark: moment.mark, sleep: nil, bedtime: nil, steps: nil, call: call, isEvening: moment.isEvening
        )
        func key(_ answer: PageAnswer) -> String { answer.advice?.key ?? "" }
        return Boxes(
            recovery: key(RecoveryPage.answer(slope: slope, percent: nil, call: call)),
            energy: key(EnergyPage.answer(sky: .forecast(sky), spirit: .waiting, call: call, at: now, calendar: calendar)),
            you: key(you), steps: key(StepsPage.answer(road: .reading(road), day: day))
        )
    }

    /// Holds a rule over every moment it is about, and names the first in which it does not hold.
    private static func hold(_ applies: (Moment) -> Bool, _ rule: (Moment, Boxes) -> Bool) {
        let about: [Moment] = moments.filter(applies)
        let broken: [Moment] = about.filter { moment in !rule(moment, boxes(moment)) }
        #expect(about.count > 100 && broken.isEmpty, "\(broken.count) of \(about.count): \(broken.first.map { "\($0), \(boxes($0))" } ?? "")")
    }

    @Test("With the person's own mark on, every box is the mark's")
    func unwell() {
        Self.hold({ $0.mark == .on }) { _, boxes in
            boxes.you == "detail.figureAge.action.unwell" && [boxes.recovery, boxes.energy, boxes.steps].allSatisfy { $0 == "detail.advice.unwell" }
        }
    }

    @Test("Nobody is sent to a hard workout from eight in the evening, on an easy day, or while the person in the picture looks worn")
    func hardWorkout() {
        Self.hold({ $0.isEvening || $0.isEasyDay || $0.looksWorn }) { _, boxes in
            ![boxes.recovery, boxes.you].contains("detail.advice.goodDay")
        }
    }

    @Test("Nor to the hardest thing of the day from eight in the evening, on an easy day, in a low week, or while he looks worn")
    func hardestThing() {
        Self.hold({ $0.isEvening || $0.isEasyDay || $0.weekIsLow || $0.looksWorn }) { _, boxes in
            !boxes.energy.hasPrefix("detail.energy.do.high") && !boxes.energy.hasPrefix("detail.energy.do.rises")
        }
    }

    @Test("Where the week asks for rest there is no walk to the goal, unless Home asks for it")
    func walkToTheGoal() {
        Self.hold({ $0.weekIsLow && $0.advice != .walk(minutes: 25) }) { _, boxes in boxes.steps != "detail.road.do.closer" }
    }

    @Test("Home's hour for bed is the same sentence on every page, and past it another; a low road and a page without a reading keep their own")
    func bed() {
        Self.hold({ $0.advice == Self.bedtime && $0.mark == .off && $0.look?.shownReason != .unwell }) { moment, boxes in
            let expected: String = moment.hour == 20 ? "detail.advice.bed %@" : "detail.advice.bedNow %@"
            let recoveryHasItsOwn: Bool = moment.weekIsLow || moment.tier == nil
            return boxes.energy == expected && boxes.steps == expected && (moment.look == nil || boxes.you == expected)
                && (recoveryHasItsOwn || boxes.recovery == expected)
        }
    }
}
