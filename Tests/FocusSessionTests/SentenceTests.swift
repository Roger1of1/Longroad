import Foundation
import Testing
import VitalsCore
@testable import FocusSession

/// "You focused for 1h 35m": the end sheet, the Lock Screen's card and the Shortcuts reply say it (plan of 25 December 2026, section 4.8; D-UI-28).
/// Before it they said what the session had cost ("Sat 95 min, HR a bit high, fast drop after walks"), which nobody could read.
@Suite("The sentence a focus session ends with (spec 10.5)")
struct SentenceTests {

    /// A session that ended after `minutes`.
    static func ended(_ kind: FocusKind, after minutes: Double) -> FocusSessionState {
        var state = kind == .reading ? FocusFixture.reading() : FocusFixture.exercise()
        FocusSessionMachine.end(&state, at: FocusFixture.at(minutes), reason: .user)
        return state
    }

    static func cost(seated: Int, elevation: Double? = nil, slope: Double? = nil, recovery: Double? = nil, coverage: Double = 0) -> FocusCost {
        FocusCost(elevationBPM: elevation, slopePer10Min: slope, recoveryMinutes: recovery, seatedMinutes: seated, hrCoverage: coverage)
    }

    static func reading(seated: Int, _ language: CopyLanguage) -> String {
        FocusCostCalculator.sentence(session: ended(.reading, after: 120), cost: cost(seated: seated), language: language)
    }

    static func exercise(after minutes: Double, _ language: CopyLanguage) -> String {
        FocusCostCalculator.sentence(session: ended(.exercise, after: minutes), cost: cost(seated: 0), language: language)
    }

    @Test("Reading: the reading minutes, not the 105 minutes the session lasted with its walks; a workout: from start to end")
    func bothKinds() {
        let session = Self.ended(.reading, after: 105)
        let cost = Self.cost(seated: 95)
        #expect(FocusCostCalculator.sentence(session: session, cost: cost, language: .en) == "You focused for 1h\u{00A0}35m")
        #expect(FocusCostCalculator.sentence(session: session, cost: cost, language: .zhHans) == "专注了 1\u{00A0}小时\u{00A0}35\u{00A0}分")
        #expect(Self.exercise(after: 45, .en) == "You worked out for 45\u{00A0}min")
        #expect(Self.exercise(after: 45, .zhHans) == "运动了 45\u{00A0}分钟")
    }

    @Test("Lengths: minutes alone under an hour, whole hours alone, else both; only no-break spaces inside one")
    func lengths() {
        let table: [(minutes: Int, english: String, chinese: String)] = [
            (1, "1 min", "1 分钟"),
            (59, "59 min", "59 分钟"),
            (60, "1h", "1 小时"),
            (61, "1h 1m", "1 小时 1 分"),
            (95, "1h 35m", "1 小时 35 分"),
            (120, "2h", "2 小时"),
            (240, "4h", "4 小时"),
        ]
        for row in table {
            let english = FocusCostCalculator.length(minutes: row.minutes, language: .en)
            let chinese = FocusCostCalculator.length(minutes: row.minutes, language: .zhHans)
            #expect(english == row.english.replacingOccurrences(of: " ", with: "\u{00A0}"))
            #expect(chinese == row.chinese.replacingOccurrences(of: " ", with: "\u{00A0}"))
        }
    }

    @Test("A workout is rounded to whole minutes")
    func workoutIsRounded() {
        #expect(Self.exercise(after: 44.4, .en) == "You worked out for 44\u{00A0}min")
        #expect(Self.exercise(after: 59.6, .en) == "You worked out for 1h")
    }

    @Test("No sentence for a session of under a minute, and none before it has ended")
    func nothingToSay() {
        for language in CopyLanguage.allCases {
            #expect(Self.reading(seated: 0, language).isEmpty)
            #expect(!Self.reading(seated: 1, language).isEmpty)
            for kind in FocusKind.allCases {
                // 54 seconds, which round to a minute, and one minute.
                let short = Self.ended(kind, after: 0.9), minute = Self.ended(kind, after: 1)
                #expect(FocusCostCalculator.sentence(session: short, cost: Self.cost(seated: 1), language: language).isEmpty)
                #expect(!FocusCostCalculator.sentence(session: minute, cost: Self.cost(seated: 1), language: language).isEmpty)
            }
            for running in [FocusFixture.reading(), FocusFixture.exercise()] {
                #expect(FocusCostCalculator.sentence(session: running, cost: Self.cost(seated: 20), language: language).isEmpty)
            }
        }
    }

    @Test("Nothing about the heart or the walks: whatever the measures say, the sentence is the same")
    func heartRateIsNotInIt() {
        for kind in FocusKind.allCases {
            let session = Self.ended(kind, after: 105)
            for language in CopyLanguage.allCases {
                let plain = FocusCostCalculator.sentence(session: session, cost: Self.cost(seated: 95), language: language)
                for elevation in [0.0, 10, 20] {
                    for recovery in [nil, 3.0, 8, 12] {
                        let measured = Self.cost(seated: 95, elevation: elevation, slope: 5, recovery: recovery, coverage: 1)
                        #expect(FocusCostCalculator.sentence(session: session, cost: measured, language: language) == plain)
                    }
                }
            }
        }
    }

    @Test("措辞目录：两种语言齐全、占位符配对、无禁用词；数字只来自占位符")
    func wordingCatalog() {
        let catalog = FocusConstants.EndSentence.catalog
        #expect(CopyRules.translationIssues(catalog).isEmpty, "\(CopyRules.translationIssues(catalog))")
        for entry in catalog {
            for language in CopyLanguage.allCases {
                let text = entry.copy.text(language)
                #expect(CopyRules.forbiddenHits(in: text, language: language, lists: CopyRules.allLists).isEmpty, "\(text)")
                #expect(!CopyRules.containsDigitsOutsidePlaceholders(text), "\(text)")
            }
        }
    }
}
