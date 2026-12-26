import ActionEngine
import AppPresentation
import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore

/// When Home asks for an easy day, or for bed, so that no page's box says the opposite (`docs/plans/2026-12-25-coast-and-pages.md`, section 4).
struct DayCallTests {

    private static let calendar = SceneAnswerTests.calendar

    private static func call(
        _ advice: DayAdvice?, source: TriggerSource? = nil, person: DailyFigureAge.Reason? = nil, tier: StatusTier? = .steady, hour: Int = 10
    ) -> DayCall {
        let action: ActionLineFact? = source.map {
            ActionLineFact(actionKey: ActionID.easyDay.rawValue, variant: 0, sourceKey: $0.rawValue, parameter: nil, basisDays: nil)
        }
        let look: FigureAgeReadout.State = person.map { .reading(FigureAgeReadout(level: .old, reason: $0)) } ?? .waiting
        let slope: SlopeReadout.State = tier.map { SlopeReadout.make(report: ReadoutFixtures.report(tier: $0), sceneIsDashed: false, firstRun: false) }
            ?? .waiting(.lastNight)
        return DayCall.make(advice: advice, action: action, person: look, slope: slope, at: SceneAnswerTests.at(hour), calendar: calendar)
    }

    @Test("Home's easy day, with the reason its report gives")
    func easyDays() {
        #expect(Self.call(.easyDay, source: .hrvDailyDrop) == .easy(.hardNight))
        #expect(Self.call(.easyDay, source: .consecutiveHardDays) == .easy(.hardDays))
        #expect(Self.call(.easyDay, source: .hrvBelowBand) == .easy(.lowRecovery))
        #expect(Self.call(.easyDay) == .easy(.lowRecovery), "a sentence whose report does not say why")
    }

    @Test("A low week, a strained heart and the person's own mark ask for one without Home's sentence")
    func readingsOfTheirOwn() {
        #expect(Self.call(nil, tier: .care) == .easy(.lowRecovery) && Self.call(nil, tier: .recover) == .easy(.lowRecovery))
        #expect(Self.call(.walk(minutes: 25), tier: .care) == .easy(.lowRecovery))
        #expect(Self.call(nil, person: .strain) == .easy(.hardNights))
        #expect(Self.call(.walk(minutes: 25), person: .unwell, tier: .go) == .easy(.unwell))
        #expect(Self.call(.easyDay, source: .hrvDailyDrop, person: .unwell) == .easy(.unwell), "their own mark comes first")
    }

    @Test("Nothing stands against the pages on an ordinary day, with a walk or with an old look")
    func openDays() {
        #expect(Self.call(nil) == .open && Self.call(.walk(minutes: 25), tier: .go) == .open && Self.call(.carryOn) == .open)
        #expect(Self.call(nil, person: .sleepLength) == .open && Self.call(nil, tier: nil) == .open)
        #expect(Self.call(.bedtime(minuteOfDay: 1_365)) == .open, "in the morning the day is still to be spent")
    }

    @Test("In the evening the day is over, and Home's bedtime is what there is to do", arguments: [20, 23, 2])
    func evenings(hour: Int) {
        let text = CatalogText.shared
        #expect(Self.call(.bedtime(minuteOfDay: 1_365), hour: hour).sentence.map { text.words($0, .english) } == "Be in bed by 10:45 PM tonight.")
        #expect(Self.call(.bedtime(minuteOfDay: 1_365), hour: hour).sentence.map { text.words($0, .chinese) } == "今晚 22:45 前躺下。")
        #expect(Self.call(.earlierNight(minutes: 40), hour: hour) == .bedEarlier(minutes: 40))
        #expect(Self.call(.earlierNight(minutes: 40), tier: .care, hour: hour) == .bedEarlier(minutes: 40))
    }

    @Test("Every call but an open day has its sentence, in both languages", arguments: CatalogText.Language.allCases)
    func sentences(_ language: CatalogText.Language) {
        #expect(DayCall.open.sentence == nil)
        for reason in DayCall.Reason.allCases {
            let words: String? = DayCall.easy(reason).sentence.map { CatalogText.shared.words($0, language) }
            #expect(words?.contains(language == .english ? "today" : "今天") == true, "\(reason): \(words ?? "nil")")
        }
    }
}
