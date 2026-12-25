import Foundation
import Testing
import VitalsCore
@testable import AppCore

/// Which night the words wait for before the first one has settled (25 December 2026, D-UI-25). Pure: it runs on Linux too; what the
/// scene service makes of it is in `SceneServiceTests`.
@Suite("The words before the first settled night")
struct AwaitedNightTests {

    private typealias Awaited = SubtitleComposer.AwaitedNight

    private static let seattle: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? .gmt
        return calendar
    }()

    private static func at(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12) -> Date {
        seattle.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute)) ?? .distantPast
    }

    private static func awaited(
        at now: Date, fromWhoop: Bool = false, hasThisMornings: Bool = false
    ) -> (now: SubtitleComposer.AwaitedNight, tonightFrom: Date?) {
        Awaited.beforeTheFirst(fromWhoop: fromWhoop, hasThisMornings: hasThisMornings, at: now, calendar: seattle)
    }

    @Test("Last night's until 14:00, tonight's from then until the scene's day ends at 04:00")
    func overTheDay() {
        for (hour, minute) in [(4, 0), (9, 30), (13, 59)] {
            let morning = Self.awaited(at: Self.at(25, hour, minute))
            #expect(morning.now == .health && morning.tonightFrom == Self.at(25, 14), "\(hour):\(minute)")
        }
        for (day, hour, minute) in [(25, 14, 0), (25, 20, 0), (26, 0, 30), (26, 3, 59)] {
            let evening = Self.awaited(at: Self.at(day, hour, minute))
            #expect(evening.now == .tonight && evening.tonightFrom == nil, "\(day) \(hour):\(minute)")
        }
        // The day the clocks go back, 1 November 2026, has its 14:00 on the clock.
        #expect(Self.awaited(at: Self.at(1, 9, month: 11)).tonightFrom == Self.at(1, 14, month: 11))
    }

    @Test("A sleep of this morning's on record is waited for all day: it only has to settle")
    func thisMorningsSleep() {
        for hour in [8, 15, 22] {
            let awaited = Self.awaited(at: Self.at(25, hour), hasThisMornings: true)
            #expect(awaited.now == .health && awaited.tonightFrom == nil, "\(hour)")
        }
    }

    @Test("WHOOP is named to somebody whose nights come from it, and to nobody else")
    func whoop() {
        for hour in [8, 15] {
            let awaited = Self.awaited(at: Self.at(25, hour), fromWhoop: true)
            #expect(awaited.now == .whoop && awaited.tonightFrom == nil, "\(hour)")
        }
        for language in CopyLanguage.allCases {
            for awaited in Awaited.allCases {
                let sentence: String? = SubtitleComposer.systemState(isProvisional: true, needsReauth: false, awaited: awaited, language: language)
                #expect(sentence?.contains("WHOOP") == (awaited == .whoop), "\(awaited) \(language)")
            }
        }
    }

    /// The painted small widget cuts a longer line (`SceneWidgetCaption`), and the drawn one sets it smaller.
    @Test("Every sentence about the system fits the small widget's line, in both languages")
    func lengths() {
        for entry in SubtitleComposer.catalog {
            for language in CopyLanguage.allCases {
                #expect(CopyBudget.subtitleSmall.fits(entry.copy.text(language), language), "\(entry.copy.text(language))")
            }
        }
    }
}
