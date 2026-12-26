import AppPresentation
import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore

/// The page behind the road, state by state (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2). Since the evening of 25 December 2026 no number
/// but the seven nights stands before "See the numbers".
struct RecoveryPageTests {

    private static func slope(_ tier: StatusTier, bandPosition: Double = 0) -> SlopeReadout.State {
        SlopeReadout.make(report: ReadoutFixtures.report(tier: tier, bandPosition: bandPosition), sceneIsDashed: false, firstRun: false)
    }

    struct Level: Sendable, CustomTestStringConvertible {
        let tier: StatusTier
        let bandPosition: Double
        let percent: Int
        let words: PageWords

        var testDescription: String { "\(tier)" }
    }

    static let fourLevels: [Level] = [
        Level(tier: .go, bandPosition: 1.4, percent: 9, words: PageWords(
            "Your body is well rested", "Better rested than usual over the last 7 nights", "A good day for a hard workout or a big task."
        )),
        Level(tier: .steady, bandPosition: 0, percent: 2, words: PageWords(
            "Your body is rested as usual", "Rested about as usual over the last 7 nights", "A normal day. Do what you planned."
        )),
        Level(tier: .care, bandPosition: -1.4, percent: -12, words: PageWords(
            "Your body needs more rest", "Less rested than usual over the last 7 nights", "Take it easy today. Leave hard exercise for another day."
        )),
        Level(tier: .recover, bandPosition: -2, percent: -21, words: PageWords(
            "Your body needs a real rest", "Much less rested than usual over the last 7 nights", "Rest today, and take it easy tomorrow."
        )),
    ]

    @Test("The four levels", arguments: fourLevels)
    func words(_ level: Level) {
        let slope: SlopeReadout.State = Self.slope(level.tier, bandPosition: level.bandPosition)
        let answer = RecoveryPage.answer(slope: slope, percent: level.percent, call: .open)
        #expect(PageWords(answer, .english) == level.words)
        #expect(PageWords.isWholeInChinese(answer))
    }

    /// The picture's own words for the road and the page's headline say the same thing (D-UI-28).
    @Test("What the road says ends with the page's headline", arguments: StatusTier.allCases, CatalogText.Language.allCases)
    func theRoadSaysTheSame(tier: StatusTier, language: CatalogText.Language) {
        let road: String = CatalogText.shared.words(SceneAnswer.hill(Self.slope(tier)).sentence, language)
        let page: String = CatalogText.shared.words(RecoveryPage.headline(tier), language)
        #expect(road.lowercased().hasSuffix(page.lowercased()), "\(road) / \(page)")
    }

    /// Behind "See the numbers". Within the difference that every sentence takes for none, the row says so and gives no number.
    @Test("The week beside the usual, in per cent", arguments: [
        (-21, "21% below", "低 21%"), (-5, "5% below", "低 5%"), (-4, "About the same", "差不多"), (0, "About the same", "差不多"),
        (4, "About the same", "差不多"), (5, "5% above", "高 5%"), (9, "9% above", "高 9%"),
    ])
    func perCent(percent: Int, english: String, chinese: String) {
        #expect(ReadinessSummary.leastPercentOffUsual == 5)
        let line: CatalogLine = RecoveryPage.againstUsual(percent: percent)
        #expect(CatalogText.shared.words(line, .english) == english)
        #expect(CatalogText.shared.words(line, .chinese) == chinese)
    }

    @Test("Good and normal keep their advice only on a day Home leaves open", arguments: [StatusTier.go, .steady])
    func homeWins(tier: StatusTier) throws {
        let expected: [(DayCall, String)] = [
            (.easy(.hardNight), "But you rested poorly last night, so take it easy today."),
            (.easy(.hardDays), "But you had two hard days in a row, so take it easy today."),
            (.easy(.hardNights), "But a few nights were hard on you, so take it easy today."),
            // Not a bare "Take it easy today", which it was until the night of 25 December 2026: under a good answer it needs its reason.
            (.easy(.lowRecovery), "But a few nights were hard on you, so take it easy today."),
            (.easy(.offDay), "But today may not be your best day, so take it easy."),
            (.easy(.unwell), "You said you're not feeling well. Rest today."),
            (.bed(by: SceneAnswerTests.at(22, 45)), "Be in bed by 10:45 PM tonight."),
            (.bedNow(after: SceneAnswerTests.at(22, 45)), "It's past 10:45 PM. Go to bed now."),
            (.evening, "Go to bed on time tonight to keep it that way."),
        ]
        for (call, words) in expected {
            let advice = try #require(RecoveryPage.answer(slope: Self.slope(tier), percent: 0, call: call).advice)
            #expect(CatalogText.shared.words(advice, .english) == words)
        }
    }

    @Test("Low and very low are easy days already, and only the person's own mark says it otherwise", arguments: [StatusTier.care, .recover])
    func lowKeepsItsOwn(tier: StatusTier) {
        let own: CatalogLine? = RecoveryPage.answer(slope: Self.slope(tier), percent: -12, call: .open).advice
        for reason in DayCall.Reason.allCases where reason != .unwell {
            #expect(RecoveryPage.answer(slope: Self.slope(tier), percent: -12, call: .easy(reason)).advice == own)
        }
        #expect(RecoveryPage.answer(slope: Self.slope(tier), percent: -12, call: .evening).advice == own)
        #expect(RecoveryPage.answer(slope: Self.slope(tier), percent: -12, call: .easy(.unwell)).advice == CatalogLine("detail.advice.unwell"))
    }

    // MARK: Against what

    /// The road, where the week's mean stands in the usual range (beyond 1 is out of it), its per cent off the usual, and the line.
    static let weeks: [(tier: StatusTier, bandPosition: Double, percent: Int?, line: String)] = [
        // Out of the range is enough, and so is five per cent inside it.
        (.go, 1.1, 4, "Better rested than usual over the last 7 nights"), (.go, 0.9, 6, "Better rested than usual over the last 7 nights"),
        (.go, 1.4, nil, "Better rested than usual over the last 7 nights"), (.care, -1.1, -4, "Less rested than usual over the last 7 nights"),
        (.care, -0.9, -6, "Less rested than usual over the last 7 nights"),
        // Inside the usual range a normal road is as usual, whatever the per cent.
        (.steady, 0.8, 8, "Rested about as usual over the last 7 nights"), (.steady, -0.8, -8, "Rested about as usual over the last 7 nights"),
        // A road held for some days while the week is back at its usual, or level for want of data: the line says what is read.
        (.go, 0.4, 2, "Based on your last 7 nights"), (.care, -0.4, -2, "Based on your last 7 nights"),
        (.steady, 1.3, 14, "Based on your last 7 nights"), (.steady, -1.3, -14, "Based on your last 7 nights"),
        // Very steep comes from a heart that ran fast at night, and the week's average need not show it. Never without what often does that.
        (.recover, 0.1, 1, "Your heart has been beating faster than usual at night. Stress or late meals can do that."),
        (.recover, -0.8, -9, "Your heart has been beating faster than usual at night. Stress or late meals can do that."),
    ]

    @Test("The week in words, and only where the week bears the headline out", arguments: weeks)
    func lines(tier: StatusTier, bandPosition: Double, percent: Int?, line: String) {
        let answer = RecoveryPage.answer(slope: Self.slope(tier, bandPosition: bandPosition), percent: percent, call: .open)
        #expect(PageWords(answer, .english).line == line)
        #expect(PageWords.isWholeInChinese(answer))
    }

    /// Details' card and the page judge the week once: the card says what the page's line begins with, and nothing where the page says why the
    /// week does not show it.
    @Test("Its card in Details says the same in a few words", arguments: weeks, CatalogText.Language.allCases)
    func card(week: (tier: StatusTier, bandPosition: Double, percent: Int?, line: String), language: CatalogText.Language) throws {
        guard case .reading(let reading) = Self.slope(week.tier, bandPosition: week.bandPosition) else {
            Issue.record("a report with a reading")
            return
        }
        let card: String? = RecoveryPage.cardLine(reading, percent: week.percent).map { CatalogText.shared.words($0, language) }
        let page: PageAnswer = RecoveryPage.answer(slope: .reading(reading), percent: week.percent, call: .open)
        let pageLine: CatalogLine = try #require(page.line)
        #expect((card == nil) == !week.line.hasSuffix("usual over the last 7 nights"))
        guard let card else { return }
        // Chinese puts the nights first, so the card's few words end the sentence there.
        let words: String = CatalogText.shared.words(pageLine, language)
        #expect(language == .english ? words.hasPrefix(card) : words.hasSuffix(card), "\(card) / \(words)")
    }

    // MARK: No reading

    struct Missing: Sendable, CustomTestStringConvertible {
        let wait: SlopeReadout.Wait
        let words: PageWords

        var testDescription: String { "\(wait)" }
    }

    private static let learning = PageWords(
        "Still learning what's normal for you", "It takes a few weeks of nights. Until then the road is dashed.",
        "Wear your watch to sleep. Every night helps."
    )
    static let missing: [Missing] = [
        Missing(wait: .lastNight, words: PageWords(
            "Waiting for last night's sleep", "Until then the road is dashed.",
            "If you wore your watch to bed, just wait. If not, wear it tonight."
        )),
        Missing(wait: .firstData, words: learning), Missing(wait: .notAssessed(.bandNotEstablished), words: learning),
        Missing(wait: .notAssessed(.travelNotAssessed), words: PageWords(
            "You changed time zones", "The road is dashed until your body clock catches up.", "Nothing to do. It takes a week at most."
        )),
        Missing(wait: .notAssessed(.weekWindowThin), words: PageWords(
            "Not enough nights this week", "The road is dashed until a few more nights come in.", "Wear your watch to sleep tonight."
        )),
        Missing(wait: .notAssessed(.unscorable), words: PageWords(
            "Your watch caught too little of last night", "The road is dashed until a new night comes in.", "Wear your watch to sleep tonight."
        )),
        Missing(wait: .notAssessed(.stale), words: PageWords(
            "No sleep data for over a day", "The road is dashed until a new night comes in.", "Wear your watch to sleep tonight."
        )),
        Missing(wait: .notAssessed(.watchWearLow), words: PageWords(
            "Not enough data yet", "The road is dashed until a new night comes in.", "Wear your watch to sleep tonight."
        )),
    ]

    /// The headline names what is missing. "No recovery reading today" was the headline of four of them until the evening of 25 December 2026.
    @Test("Without a reading: what is missing, and what to do about it", arguments: missing)
    func waiting(_ state: Missing) {
        let answer = RecoveryPage.answer(slope: .waiting(state.wait), percent: nil, call: .open)
        #expect(PageWords(answer, .english) == state.words)
        #expect(PageWords.isWholeInChinese(answer))
        #expect(RecoveryPage.answer(slope: .waiting(state.wait), percent: nil, call: .easy(.offDay)) == answer, "what fills it in is asked for on any day")
        let unwell = RecoveryPage.answer(slope: .waiting(state.wait), percent: nil, call: .easy(.unwell))
        #expect(PageWords(unwell, .english) == PageWords(state.words.headline, state.words.line, "You said you're not feeling well. Rest today."))
    }

    /// "Paused while traveling" on the card and "You changed time zones" on the page, or "Last night couldn't be scored" and "Your watch caught
    /// too little of last night", were two reasons for one thing until the night of 25 December 2026.
    @Test("Why there is no reading: the card in Details and the classic entry give the page's own reason", arguments: HazeReason.allCases)
    func why(reason: HazeReason) {
        let page = RecoveryPage.answer(slope: .waiting(.notAssessed(reason)), percent: nil, call: .open)
        #expect(RecoveryPage.why(reason) == page.headline)
        #expect(page.headline.values.isEmpty, "the classic entry shows the key alone (`ReadoutText.slopeWaitReason`)")
    }
}
