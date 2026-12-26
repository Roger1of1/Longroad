import ActionEngine
import AppPresentation
import Foundation
import Testing
import VitalsCore

/// The Steps page, state by state (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2).
struct StepsPageTests {

    private static func day(
        goal: Int? = 8_000, advice: DayAdvice? = nil, withWalk: Int? = nil, keptUp: Bool = false, call: DayCall = .open, evening: Bool = false
    ) -> StepsPage.Day {
        StepsPage.Day(goal: goal, advice: advice, withWalk: withWalk, walkIsKeptUp: keptUp, call: call, isEvening: evening)
    }

    private static func words(_ steps: Int, heading: Int?, _ day: StepsPage.Day) -> PageWords {
        PageWords(StepsPage.answer(road: .reading(RoadReadout(position: 0.4, steps: steps, heading: heading)), day: day), .english)
    }

    struct State: Sendable, CustomTestStringConvertible {
        let name: String
        let steps: Int
        let heading: Int?
        let day: StepsPage.Day
        let words: PageWords

        var testDescription: String { name }
    }

    static let walk = DayAdvice.walk(minutes: 25)
    static let states: [State] = [
        State(
            name: "Home asks for a walk", steps: 1_720, heading: 4_900, day: day(advice: walk, withWalk: 7_400), words: PageWords(
                "1,720 steps so far", "About 4,900 by bedtime. Your goal is 8,000", "Take a 25-min walk. That adds about 2,500 steps."
            )
        ),
        State(
            name: "a walk, and nothing says where today leads", steps: 320, heading: nil, day: day(advice: walk),
            words: PageWords("320 steps so far", "Your goal is 8,000", "Take a 25-min walk. That adds about 2,500 steps.")
        ),
        State(
            name: "the walk is enough for the goal", steps: 3_100, heading: 6_200, day: day(advice: walk, withWalk: 8_700),
            words: PageWords("3,100 steps so far", "About 6,200 by bedtime. Your goal is 8,000", "Take a 25-min walk and you'll reach your goal.")
        ),
        State(
            name: "the goal is reached, and Home still asks for the walk", steps: 8_200, heading: 9_000, day: day(advice: walk, withWalk: 11_500),
            words: PageWords("8,200 steps so far", "About 9,000 by bedtime. Your goal is 8,000", "Take a 25-min walk. That adds about 2,500 steps.")
        ),
        State(
            name: "a walk, and no goal to measure it by", steps: 1_720, heading: 4_900, day: day(goal: nil, advice: walk, withWalk: 7_400),
            words: PageWords("1,720 steps so far", "About 4,900 by bedtime", "Take a 25-min walk. That adds about 2,500 steps.")
        ),
        State(
            name: "a walk on a day of low recovery is still Home's advice", steps: 1_720, heading: 4_900,
            day: day(advice: walk, withWalk: 7_400, call: .easy(.lowRecovery)), words: PageWords(
                "1,720 steps so far", "About 4,900 by bedtime. Your goal is 8,000", "Take a 25-min walk. That adds about 2,500 steps."
            )
        ),
        State(
            name: "unwell", steps: 1_720, heading: 4_900, day: day(advice: walk, withWalk: 7_400, call: .easy(.unwell)),
            words: PageWords("1,720 steps so far", "About 4,900 by bedtime. Your goal is 8,000", "You said you're not feeling well. Rest today.")
        ),
        State(
            name: "an easy day", steps: 1_180, heading: 5_000, day: day(advice: .easyDay, call: .easy(.lowRecovery)),
            words: PageWords("1,180 steps so far", "About 5,000 by bedtime. Your goal is 8,000", "Your body needs rest today. A short walk is plenty.")
        ),
        State(
            name: "yesterday's walk is worth keeping up", steps: 1_720, heading: 4_900, day: day(advice: .carryOn, keptUp: true),
            words: PageWords("1,720 steps so far", "About 4,900 by bedtime. Your goal is 8,000", "You walked well yesterday. Do the same today.")
        ),
        State(
            name: "the goal is reached", steps: 9_120, heading: 11_800, day: day(),
            words: PageWords("9,120 steps so far", "About 11,800 by bedtime. Your goal is 8,000", "You reached your goal. Nothing more to do today.")
        ),
        State(
            name: "on pace for it", steps: 5_300, heading: 8_600, day: day(),
            words: PageWords("5,300 steps so far", "About 8,600 by bedtime. Your goal is 8,000", "You're on track for your goal. Just carry on.")
        ),
        State(
            name: "short of it", steps: 1_720, heading: 4_900, day: day(),
            words: PageWords("1,720 steps so far", "About 4,900 by bedtime. Your goal is 8,000", "A walk would bring you closer to your goal.")
        ),
        State(
            name: "short of it in the evening", steps: 4_700, heading: 4_900, day: day(evening: true),
            words: PageWords("4,700 steps so far", "About 4,900 by bedtime. Your goal is 8,000", "It's late, so leave it for today. Tomorrow starts fresh.")
        ),
        State(
            name: "Home says when to be in bed", steps: 4_700, heading: 4_900, day: day(call: .bedEarlier(minutes: 40), evening: true),
            words: PageWords("4,700 steps so far", "About 4,900 by bedtime. Your goal is 8,000", "Go to bed 40\u{00A0}min earlier tonight.")
        ),
        State(
            name: "that hour has gone by", steps: 4_700, heading: nil, day: day(call: .bedNow(after: SceneAnswerTests.at(22, 45)), evening: true),
            words: PageWords("4,700 steps so far", "Your goal is 8,000", "It's past 10:45 PM. Go to bed now.")
        ),
        State(
            name: "no birthday, so no goal", steps: 1_720, heading: 4_900, day: day(goal: nil),
            words: PageWords("1,720 steps so far", "About 4,900 by bedtime", "Every walk counts today.")
        ),
        State(
            name: "no birthday and no pace", steps: 1, heading: nil, day: day(goal: nil),
            words: PageWords("One step so far", nil, "Every walk counts today.")
        ),
        State(
            name: "none yet", steps: 0, heading: nil, day: day(),
            words: PageWords("No steps yet today", "Your goal is 8,000", "A walk would bring you closer to your goal.")
        ),
    ]

    @Test("How far, where it leads, and what to do", arguments: states)
    func words(_ state: State) {
        #expect(Self.words(state.steps, heading: state.heading, state.day) == state.words)
        let road: RoadReadout.State = .reading(RoadReadout(position: 0.4, steps: state.steps, heading: state.heading))
        #expect(PageWords.isWholeInChinese(StepsPage.answer(road: road, day: state.day)))
    }

    /// A short night asks for an easy day, and walking is one; in the evening the page has its own word for the hour.
    @Test("After a short night, and in an evening nothing is asked for, the page stays as it is", arguments: states)
    func walkingIsFine(_ state: State) {
        guard state.day.call == .open else { return }
        for call in [DayCall.easy(.offDay), .evening] {
            let day = StepsPage.Day(
                goal: state.day.goal, advice: state.day.advice, withWalk: state.day.withWalk, walkIsKeptUp: state.day.walkIsKeptUp, call: call,
                isEvening: state.day.isEvening
            )
            #expect(Self.words(state.steps, heading: state.heading, day) == state.words)
        }
    }

    /// On the card the two sentences of the page would break over two lines (25 December 2026, on the sample at 402 pt).
    @Test("Its card in Details: where today leads and the goal in one short line, or whichever of the two there is")
    func card() {
        func card(_ heading: Int?, goal: Int?, _ language: CatalogText.Language = .english) -> String? {
            StepsPage.cardLine(RoadReadout(position: 0.4, steps: 1_720, heading: heading), goal: goal).map { CatalogText.shared.words($0, language) }
        }
        #expect(card(4_900, goal: 8_000) == "About 4,900 by bedtime, goal 8,000")
        #expect(card(4_900, goal: 8_000, .chinese) == "睡前大约 4,900 步，目标 8,000")
        #expect(card(4_900, goal: nil) == "About 4,900 by bedtime" && card(nil, goal: 8_000) == "Your goal is 8,000" && card(nil, goal: nil) == nil)
    }

    @Test("Nothing has come in: from where it comes, and where to look if it should have")
    func waiting() {
        let answer = StepsPage.answer(road: .waiting, day: Self.day(advice: Self.walk, withWalk: 7_400))
        #expect(PageWords(answer, .english) == PageWords(
            "No steps yet today", "They come in from your iPhone or watch as you walk.",
            "Walked already? Open the Health app and let Longroad read your steps."
        ))
        #expect(PageWords.isWholeInChinese(answer))
        let unwell = StepsPage.answer(road: .waiting, day: Self.day(call: .easy(.unwell)))
        #expect(PageWords(unwell, .english).advice == "You said you're not feeling well. Rest today." && unwell.line == answer.line)
    }

    @Test("The bar runs to the goal, or past it where the day leads further, and marks where the day is heading")
    func bar() {
        func bar(_ steps: Int, _ heading: Int?, goal: Int? = 8_000) -> StepsPage.Bar? {
            StepsPage.bar(RoadReadout(position: 0.4, steps: steps, heading: heading), goal: goal)
        }
        #expect(bar(2_000, 4_800) == StepsPage.Bar(steps: 0.25, heading: 0.6, goal: 1))
        #expect(bar(8_000, 10_000) == StepsPage.Bar(steps: 0.8, heading: 1, goal: 0.8), "the goal is a line inside the bar then")
        #expect(bar(10_000, nil) == StepsPage.Bar(steps: 1, heading: nil, goal: 0.8))
        #expect(bar(4_000, 4_000)?.heading == nil, "no mark where the day has already come")
        #expect(bar(0, nil) == StepsPage.Bar(steps: 0, heading: nil, goal: 1))
        #expect(bar(4_000, 6_000, goal: nil) == nil)
    }

    @Test("The goal is the one the walk is measured against")
    func goals() {
        #expect(StepsPage.goal(ageYears: 36) == 8_000 && StepsPage.goal(ageYears: 60) == 6_000 && StepsPage.goal(ageYears: nil) == nil)
    }
}
