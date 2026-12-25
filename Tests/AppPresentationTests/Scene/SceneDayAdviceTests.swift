import ActionEngine
import AppPresentation
import Foundation
import Insights
import Testing
import VitalsCore

/// What stands behind the day's sentence when it is touched (D-UI-25, 25 December 2026; the plan's 3.4 and 3.10 b).
struct SceneDayAdviceTests {

    private static let everyPage: [HomeLayout.Entry] = [.slope, .weather, .energy, .figureAge, .road, .bodyAge]

    private static func slope(_ tier: StatusTier) -> SlopeReadout.State {
        SlopeReadout.make(report: ReadoutFixtures.report(tier: tier), sceneIsDashed: false, firstRun: false)
    }

    private static func action(_ id: ActionID, source: TriggerSource? = nil, parameter: Double? = nil, variant: Int = 0) -> ActionLineFact {
        ActionLineFact(actionKey: id.rawValue, variant: variant, sourceKey: source?.rawValue, parameter: parameter, basisDays: nil)
    }

    private static func advice(
        _ sentence: String, _ action: ActionLineFact?, tier: StatusTier = .steady, steps: Double? = nil, age: Int? = 34,
        pages: [HomeLayout.Entry] = everyPage
    ) -> SceneDayAdvice {
        SceneDayAdvice.make(
            sentence: sentence, action: action, slope: slope(tier), typicalSteps: steps, ageYears: age, pages: pages
        )
    }

    /// The sentence the engine writes for `fact`, in `language`: what Home shows.
    private static func sentence(_ fact: ActionLineFact, _ language: CopyLanguage = .en) throws -> String {
        let id = try #require(ActionID(rawValue: fact.actionKey))
        let value: Int? = fact.parameter.map { Int($0) }
        let parameters = ActionParameters(walkMinutes: value, bedtimeMinuteOfDay: value, extraSleepMinutes: value)
        return try #require(ActionCopy.render(id, parameters: parameters, variant: fact.variant, language: language))
    }

    @Test("A walk opens Steps, an easy day Recovery, the evening's advice You today", arguments: CopyLanguage.allCases, [0, 1])
    func pages(language: CopyLanguage, variant: Int) throws {
        let expected: [(ActionLineFact, HomeLayout.Entry)] = [
            (Self.action(.walk, parameter: 25, variant: variant), .road),
            (Self.action(.easyDay, source: .hrvBelowBand, variant: variant), .slope),
            (Self.action(.bedtime, parameter: 1_350, variant: variant), .figureAge),
            (Self.action(.extraSleep, parameter: 40, variant: variant), .figureAge),
        ]
        for (fact, page) in expected {
            #expect(Self.advice(try Self.sentence(fact, language), fact).page == page, "\(fact.actionKey)")
        }
    }

    @Test("A day that keeps yesterday's up opens the same page, and has no fact of its own")
    func consolidation() throws {
        let hold: ActionLineFact = Self.action(.hold)
        for (target, page) in [(ActionID.walk, HomeLayout.Entry.road), (.easyDay, .slope), (.bedtime, .figureAge), (.extraSleep, .figureAge)] {
            for sentence in ActionConstants.Copy.consolidation[target] ?? [] {
                for language in CopyLanguage.allCases {
                    let advice = Self.advice(sentence.text(language), hold, tier: .recover, steps: 5_600)
                    #expect(advice == SceneDayAdvice(fact: nil, page: page), "\(sentence.text(language))")
                }
            }
        }
    }

    @Test("A page Home does not offer today is not opened: body age off takes You today with it")
    func missingPage() throws {
        let fact: ActionLineFact = Self.action(.bedtime, parameter: 1_350)
        #expect(Self.advice(try Self.sentence(fact), fact, pages: [.slope, .weather, .energy, .road]) == .none)
    }

    @Test("Another sentence has nothing behind it: a state of the system, another day's advice, no advice at all")
    func otherSentences() throws {
        let walk: ActionLineFact = Self.action(.walk, parameter: 25)
        #expect(Self.advice("Last night isn't in yet", walk) == .none)
        #expect(Self.advice(try Self.sentence(Self.action(.walk, parameter: 30)), walk, steps: 5_600) == .none)
        #expect(Self.advice("Take it easy today", nil, tier: .recover) == .none)
        #expect(Self.advice("", walk) == .none)
    }

    // MARK: The facts

    @Test("A walk worked out from the person's own steps says what it makes of the day", arguments: [
        // A gap of 2,400 steps is 24 minutes, said as 25: 5,600 and 2,500 more.
        (5_600.0, 25.0, "That brings today to about 8,100 steps", "走完今天差不多 8,100 步"),
        // A day of 8,000 and more: the shortest walk.
        (8_340, 15, "That brings today to about 9,800 steps", "走完今天差不多 9,800 步"),
        // Far under the mark: the longest one, and the total falls short of it.
        (1_210, 45, "That brings today to about 5,700 steps", "走完今天差不多 5,700 步"),
    ])
    func walks(steps: Double, minutes: Double, english: String, chinese: String) throws {
        let fact: ActionLineFact = Self.action(.walk, parameter: minutes)
        let line = try #require(Self.advice(try Self.sentence(fact), fact, steps: steps).fact)
        #expect(CatalogText.shared.words(line, .english) == english)
        #expect(CatalogText.shared.words(line, .chinese) == chinese)
    }

    @Test("The first months' walk is the same for everyone, so it says nothing of the person's steps")
    func coldStartWalk() throws {
        let fact: ActionLineFact = Self.action(.walk, parameter: Double(ActionConstants.Parameters.walkColdStartMinutes))
        #expect(Self.advice(try Self.sentence(fact), fact, steps: 3_000).fact == nil, "3,000 steps would have asked for 45 minutes")
        #expect(Self.advice(try Self.sentence(fact), fact, steps: nil).fact == nil, "too few days to speak of a usual one")
        #expect(Self.advice(try Self.sentence(fact), fact, steps: 5_600, age: nil).fact == nil, "no age, no goal")
        #expect(Self.advice(try Self.sentence(fact), fact, steps: 5_600, age: 64).fact == nil, "at 64 the goal is 6,000: 15 minutes")
    }

    @Test("An easy day because of recovery shows the hill's own answer", arguments: [TriggerSource.hrvBelowBand, .hrvDailyDrop])
    func easyDays(source: TriggerSource) throws {
        let fact: ActionLineFact = Self.action(.easyDay, source: source)
        let sentence: String = try Self.sentence(fact)
        #expect(Self.advice(sentence, fact, tier: .care).fact == CatalogLine("scene.answer.hill.low"))
        #expect(Self.advice(sentence, fact, tier: .recover).fact == CatalogLine("scene.answer.hill.veryLow"))
        #expect(Self.advice(sentence, fact, tier: .steady).fact == nil, "a normal recovery does not explain an easy day")
        #expect(Self.advice(sentence, fact, tier: .go).fact == nil)
    }

    @Test("An easy day for another reason opens its page at once")
    func easyDayAfterHardDays() throws {
        let fact: ActionLineFact = Self.action(.easyDay, source: .consecutiveHardDays)
        #expect(Self.advice(try Self.sentence(fact), fact, tier: .care) == SceneDayAdvice(fact: nil, page: .slope))
    }

    @Test("What VoiceOver's double tap opens at once is what the second touch opens: the page, or Details where there is none")
    func opening() {
        #expect(SceneDayAdvice(fact: nil, page: .road).opening == .page(.road))
        #expect(SceneDayAdvice.none.opening == .details)
    }
}
