import ActionEngine
import AppPresentation
import Foundation
import Insights
import SceneEngine
import Testing
import VitalsCore

/// When the day asks for an easy one, or for bed, so that no page's box says the opposite of Home, of the look or of the person themselves
/// (`docs/plans/2026-12-25-coast-and-pages.md`, section 4). The order is that of the night of 25 December 2026: a reader had walked every
/// combination and found "A good day for a hard workout" under an old look, and at nine in the evening.
struct DayCallTests {

    private static let calendar = SceneAnswerTests.calendar

    /// `look`: why the person looks old today, or like a kid where `level` says so; `easyAction`: today's report holds the easy day.
    private static func call(
        _ advice: DayAdvice?, source: TriggerSource? = nil, look: DailyFigureAge.Reason? = nil, level: FigureAgeLevel = .old,
        tier: StatusTier? = .steady, mark: UnwellMark? = .off, at hour: Int = 10, _ minute: Int = 0
    ) -> DayCall {
        let action: ActionLineFact? = source.map {
            ActionLineFact(actionKey: ActionID.easyDay.rawValue, variant: 0, sourceKey: $0.rawValue, parameter: nil, basisDays: nil)
        }
        let person: FigureAgeReadout.State = look.map { .reading(FigureAgeReadout(level: level, reason: $0)) } ?? .waiting
        let slope: SlopeReadout.State = tier.map { SlopeReadout.make(report: ReadoutFixtures.report(tier: $0), sceneIsDashed: false, firstRun: false) }
            ?? .waiting(.lastNight)
        return DayCall.make(
            advice: advice, action: action, person: person, slope: slope, mark: mark, at: SceneAnswerTests.at(hour, minute), calendar: calendar
        )
    }

    @Test("Home's easy day, with the reason its report gives, and still in the evening, when Home's sentence is about the night")
    func easyDays() {
        #expect(Self.call(.easyDay, source: .hrvDailyDrop) == .easy(.hardNight))
        #expect(Self.call(.easyDay, source: .consecutiveHardDays) == .easy(.hardDays))
        #expect(Self.call(.easyDay, source: .hrvBelowBand) == .easy(.lowRecovery))
        #expect(Self.call(.easyDay) == .easy(.lowRecovery), "a sentence whose report does not say why")
        #expect(Self.call(nil, source: .consecutiveHardDays, tier: .go, at: 21) == .easy(.hardDays))
        #expect(Self.call(.bedtime(minuteOfDay: 1_365), source: .hrvDailyDrop, at: 21).bedSentence != nil, "but for the hour to be in bed")
        #expect(Self.call(.easyDay, source: .hrvDailyDrop, look: .sleepLength) == .easy(.hardNight), "Home's reason before the look's")
    }

    @Test("An old look asks for an easy day by itself, for its own reason; after a day of few steps it asks for nothing", arguments: [
        (DailyFigureAge.Reason.strain, DayCall.easy(.hardNights)), (.nightHeart, .easy(.hardNight)), (.sleepLength, .easy(.offDay)),
        (.lateBedtime, .easy(.offDay)), (.usual, .easy(.offDay)), (.movement, .open),
    ])
    func oldLooks(reason: DailyFigureAge.Reason, call: DayCall) {
        #expect(Self.call(nil, look: reason, tier: .go) == call)
        #expect(Self.call(.walk(minutes: 25), look: reason, tier: .go) == call)
        // The heart at night before the week; the week before an off day, on which the Steps page may still ask for a walk.
        #expect(Self.call(nil, look: reason, tier: .care) == ([.open, .easy(.offDay)].contains(call) ? .easy(.lowRecovery) : call))
        #expect(Self.call(nil, look: reason, tier: .go, at: 21) == (call == .open ? .evening : call))
    }

    @Test("A low week asks for one too")
    func lowWeeks() {
        #expect(Self.call(nil, tier: .care) == .easy(.lowRecovery) && Self.call(nil, tier: .recover) == .easy(.lowRecovery))
        #expect(Self.call(.walk(minutes: 25), tier: .care) == .easy(.lowRecovery))
        #expect(Self.call(nil, look: .sleepLength, level: .child, tier: .care) == .easy(.lowRecovery))
        #expect(Self.call(nil, tier: .recover, at: 21) == .easy(.lowRecovery))
    }

    // MARK: The person's own mark

    @Test("The mark, once it is on, comes before everything, whatever last night made of the look", arguments: [10, 21, 1])
    func markOn(hour: Int) {
        #expect(Self.call(nil, tier: .go, mark: .on, at: hour) == .easy(.unwell))
        #expect(Self.call(.easyDay, source: .hrvDailyDrop, look: .unwell, mark: .on, at: hour) == .easy(.unwell))
        #expect(Self.call(.bedtime(minuteOfDay: 1_365), look: .sleepLength, level: .child, mark: .on, at: hour) == .easy(.unwell))
    }

    /// Without the mark a look can still be an unwell one: a sick day in an imported journal, and the moment before the mark has been read.
    @Test("The look alone says unwell as long as the person has not said that they feel better")
    func lookAlone() {
        for mark in [UnwellMark?.none, .off] {
            #expect(Self.call(.walk(minutes: 25), look: .unwell, tier: .go, mark: mark) == .easy(.unwell))
            #expect(Self.call(.easyDay, source: .hrvDailyDrop, look: .unwell, mark: mark) == .easy(.unwell))
        }
        #expect(Self.call(nil, look: .unwell, tier: .go, mark: .over) == .easy(.offDay))
        #expect(Self.call(.easyDay, source: .consecutiveHardDays, look: .unwell, mark: .over) == .easy(.hardDays))
        #expect(Self.call(nil, look: .unwell, tier: .go, mark: .over, at: 21) == .easy(.offDay))
        #expect(Self.call(nil, look: .sleepLength, level: .child, tier: .go, mark: .over) == .open, "a mark that is over says nothing of another look")
    }

    @Test("Nothing stands against the pages on an ordinary day, with a walk or with a good look")
    func openDays() {
        #expect(Self.call(nil) == .open && Self.call(.walk(minutes: 25), tier: .go) == .open && Self.call(.carryOn) == .open)
        #expect(Self.call(nil, tier: nil) == .open && Self.call(nil, look: .usual, level: .middle) == .open)
        #expect(Self.call(nil, look: .sleepLength, level: .child) == .open && Self.call(nil, look: .travel, level: .middle) == .open)
        #expect(Self.call(.bedtime(minuteOfDay: 1_365)) == .open, "in the morning the day is still to be spent")
    }

    // MARK: The evening

    /// Until then the box said "Be in bed by 10:45 PM tonight" at eleven, and at two in the morning.
    @Test("In the evening Home's bedtime is what there is to do, or bed at once where it has gone by, on the clock's circle", arguments: [
        (20, 0, 1_365, false), (22, 45, 1_365, false), (22, 46, 1_365, true), (23, 0, 1_365, true), (2, 0, 1_365, true),
        (23, 0, 30, false), (0, 30, 30, false), (1, 0, 30, true), (21, 0, 1_440, false), (0, 10, 1_440, true),
    ])
    func evenings(hour: Int, minute: Int, bedtime: Int, isPast: Bool) throws {
        let line: CatalogLine = try #require(Self.call(.bedtime(minuteOfDay: bedtime), tier: .care, at: hour, minute).bedSentence)
        let clock: (english: String, chinese: String) = switch bedtime {
        case 1_365: ("10:45 PM", "22:45")
        case 30: ("12:30 AM", "0:30")
        default: ("12:00 AM", "0:00")
        }
        #expect(CatalogText.shared.words(line, .english)
            == (isPast ? "It's past \(clock.english). Go to bed now." : "Be in bed by \(clock.english) tonight."))
        #expect(CatalogText.shared.words(line, .chinese)
            == (isPast ? "过了 \(clock.chinese) 了，现在就去睡吧。" : "今晚 \(clock.chinese) 前躺下。"))
    }

    @Test("So much earlier than usual, or nothing asked for: an evening is no time for a hard workout", arguments: [20, 23, 2])
    func otherEvenings(hour: Int) {
        #expect(Self.call(.earlierNight(minutes: 40), at: hour) == .bedEarlier(minutes: 40))
        #expect(Self.call(.earlierNight(minutes: 40), look: .strain, tier: .care, at: hour) == .bedEarlier(minutes: 40))
        #expect(Self.call(nil, tier: .go, at: hour) == .evening && Self.call(nil, tier: nil, at: hour) == .evening)
        #expect(Self.call(.carryOn, look: .sleepLength, level: .child, at: hour) == .evening)
        #expect(Self.call(nil, tier: .go, at: 19) == .open && Self.call(nil, tier: .go, at: 4) == .open)
    }

    @Test("Every call but an open day has its sentence, in both languages", arguments: CatalogText.Language.allCases)
    func sentences(_ language: CatalogText.Language) {
        #expect(DayCall.open.sentence == nil)
        for reason in DayCall.Reason.allCases {
            let words: String? = DayCall.easy(reason).sentence.map { CatalogText.shared.words($0, language) }
            #expect(words?.contains(language == .english ? "today" : "今天") == true, "\(reason): \(words ?? "nil")")
        }
        #expect(DayCall.evening.sentence.map { CatalogText.shared.words($0, language) }
            == (language == .english ? "Go to bed on time tonight to keep it that way." : "今晚按时睡，继续保持。"))
        #expect(DayCall.easy(.offDay).sentence.map { CatalogText.shared.words($0, language) }
            == (language == .english ? "But today may not be your best day, so take it easy." : "不过今天状态可能没那么好，轻松点。"))
        #expect([DayCall.open, .evening, .easy(.offDay)].allSatisfy { $0.bedSentence == nil }, "the hour alone is no call for bed")
    }
}
