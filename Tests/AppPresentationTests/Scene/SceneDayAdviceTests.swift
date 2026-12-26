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
        _ sentence: String, _ action: ActionLineFact?, tier: StatusTier = .steady, road: RoadReadout.State = .waiting,
        typical: Double? = nil, pages: [HomeLayout.Entry] = everyPage
    ) -> SceneDayAdvice {
        SceneDayAdvice.make(
            sentence: sentence, action: action, slope: slope(tier), road: road, typicalSteps: typical, pages: pages
        )
    }

    /// Today's steps so far and where they are heading by bedtime, as the Steps page has them.
    private static func today(_ steps: Int, heading: Int?) -> RoadReadout.State {
        .reading(RoadReadout(position: 0.4, steps: steps, heading: heading))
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
                    let advice = Self.advice(sentence.text(language), hold, tier: .recover, typical: 5_600)
                    #expect(advice == SceneDayAdvice(fact: nil, page: page), "\(sentence.text(language))")
                }
            }
        }
    }

    @Test("Only the sentences that keep yesterday's walk up are read as that, in either language", arguments: CopyLanguage.allCases)
    func keepsUpTheWalk(language: CopyLanguage) throws {
        let walks = try #require(ActionConstants.Copy.consolidation[.walk])
        #expect(!walks.isEmpty)
        for sentence in walks {
            #expect(SceneDayAdvice.keepsUpTheWalk(sentence.text(language)), "\(sentence.text(language))")
        }
        for (action, sentences) in ActionConstants.Copy.consolidation where action != .walk {
            for sentence in sentences {
                #expect(!SceneDayAdvice.keepsUpTheWalk(sentence.text(language)), "\(sentence.text(language))")
            }
        }
        let walk: String = try Self.sentence(Self.action(.walk, parameter: 25), language)
        for sentence in [walk, "", "Last night isn't in yet"] {
            #expect(!SceneDayAdvice.keepsUpTheWalk(sentence), "\(sentence)")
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
        #expect(Self.advice(try Self.sentence(Self.action(.walk, parameter: 30)), walk, typical: 5_600) == .none)
        #expect(Self.advice("Take it easy today", nil, tier: .recover) == .none)
        #expect(Self.advice("", walk) == .none)
    }

    // MARK: The facts

    /// Until later on 25 December 2026 the sum was always a typical day's, and only where that day had given the walk its length: a
    /// sentence about today that did not count today's steps.
    @Test("A walk says what it makes of today: the steps by bedtime, as the Steps page gives them, and 100 for each minute", arguments: [
        // The sample's day: 2,610 so far, about 5,800 by bedtime.
        (2_610, 5_800, 25.0, "That brings today to about 8,300 steps", "走完今天差不多 8,300 步"),
        // 6 PM on a long day. A typical day of 5,800 would have said 8,300: fewer than there are already.
        (9_400, 10_000, 25, "That brings today to about 12,500 steps", "走完今天差不多 12,500 步"),
        // A quiet day heads for less than a typical one, and the walk is counted from there.
        (900, 3_100, 45, "That brings today to about 7,600 steps", "走完今天差不多 7,600 步"),
        // The pace leads no further than the steps so far, which are then the day's own number.
        (9_120, 9_120, 15, "That brings today to about 10,600 steps", "走完今天差不多 10,600 步"),
    ])
    func walks(steps: Int, heading: Int, minutes: Double, english: String, chinese: String) throws {
        let fact: ActionLineFact = Self.action(.walk, parameter: minutes)
        let advice = Self.advice(try Self.sentence(fact), fact, road: Self.today(steps, heading: heading), typical: 5_800)
        let line = try #require(advice.fact)
        #expect(CatalogText.shared.words(line, .english) == english)
        #expect(CatalogText.shared.words(line, .chinese) == chinese)
    }

    @Test("Without a number for bedtime the typical day stands in, never with fewer steps than there are; without either, nothing is said")
    func walksWithoutAPace() throws {
        let fact: ActionLineFact = Self.action(.walk, parameter: 25)
        let sentence: String = try Self.sentence(fact)
        let about: (Int) -> CatalogLine = { CatalogLine("scene.answer.fact.steps \(CatalogLine.text)", .count($0)) }
        #expect(Self.advice(sentence, fact, road: .waiting, typical: 5_640).fact == about(8_100), "no steps today yet")
        #expect(Self.advice(sentence, fact, road: Self.today(520, heading: nil), typical: 5_640).fact == about(8_100), "no usual bedtime")
        #expect(Self.advice(sentence, fact, road: Self.today(9_400, heading: nil), typical: 5_800).fact == about(11_900), "late at night")
        #expect(Self.advice(sentence, fact, road: .waiting, typical: nil) == SceneDayAdvice(fact: nil, page: .road))
        #expect(Self.advice(sentence, fact, road: Self.today(520, heading: nil), typical: nil).fact == nil, "520 so far is no day's number")
    }

    /// The Steps page says it with the walk ("Take a 25-min walk. That brings today to about 8,300 steps.").
    @Test("The sum by itself, from the same rule")
    func stepsWithTheWalk() {
        #expect(SceneDayAdvice.stepsWithWalk(minutes: 25, road: Self.today(2_610, heading: 5_800), typicalSteps: nil) == 8_300)
        #expect(SceneDayAdvice.stepsWithWalk(minutes: 25, road: .waiting, typicalSteps: nil) == nil)
        #expect(SceneDayAdvice.stepsWithWalk(minutes: .nan, road: Self.today(2_610, heading: 5_800), typicalSteps: nil) == nil)
    }

    @Test("The first months' walk is as long for everyone; its sum is today's all the same")
    func coldStartWalk() throws {
        let fact: ActionLineFact = Self.action(.walk, parameter: Double(ActionConstants.Parameters.walkColdStartMinutes))
        let advice = Self.advice(try Self.sentence(fact), fact, road: Self.today(1_400, heading: 4_000), typical: nil)
        let minutes: Int = ActionConstants.Parameters.walkColdStartMinutes
        #expect(advice.fact == CatalogLine("scene.answer.fact.steps \(CatalogLine.text)", .count(4_000 + 100 * minutes)))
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
