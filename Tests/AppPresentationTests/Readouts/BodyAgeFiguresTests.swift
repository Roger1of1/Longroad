import AgeEngine
import Foundation
import Insights
import Testing
@testable import AppPresentation

/// Body age as it is shown (D-UI-25, 25 December 2026; plan of 24 December, section 3.5): the number, the words beside it in both
/// languages, a number or an early number or what it waits for, and what makes it younger or older.
@Suite("Readouts: body age (BodyAgeFigures, EarlyBodyAgeEstimate)")
struct BodyAgeFiguresTests {

    @Test("The number is the real age plus the shown difference; without a birthday there is only the difference")
    func number() {
        let summary = BodyAgeSummary(displayDelta: -3, interval: -5.4...(-0.6), presentation: .onParWithPeers, weekIndex: 352, lowConfidenceItems: [])
        let figures = BodyAgeFigures.make(summary: summary, actualAge: 36)
        #expect(figures.point == 33 && figures.actualAge == 36 && figures.delta == -3 && figures.weekIndex == 352)
        let unknown = BodyAgeFigures.make(summary: summary, actualAge: nil)
        #expect(unknown.point == nil && unknown.actualAge == nil && unknown.delta == -3)
    }

    /// Until 25 December 2026 four years either way read "on par with your peers", the engine's class: 37 beside a real age of 40.
    @Test("The words follow the shown difference to the year, not the engine's class")
    func comparison() {
        func comparison(_ delta: Int) -> BodyAgeFigures.Comparison { BodyAgeFigures(actualAge: 40, delta: delta, weekIndex: 1).comparison }
        #expect(BodyAgePresentation.classify(displayDelta: -3) == .onParWithPeers, "the class stays as it is in reports")
        #expect(comparison(-3) == .younger(years: 3) && comparison(-1) == .younger(years: 1))
        #expect(comparison(0) == .same)
        #expect(comparison(1) == .older(years: 1) && comparison(6) == .older(years: 6))
    }

    // MARK: - The words

    /// What the screens say for a real age of 36 and one shown difference: the page's and the card's line, and the short one that
    /// leaves the real age out (the classic Home; the card without a birthday).
    struct Said: Sendable, CustomTestStringConvertible {
        let delta: Int
        let english: String
        let englishShort: String
        let chinese: String
        let chineseShort: String

        var testDescription: String { "difference \(delta)" }
    }

    static let said: [Said] = [
        Said(
            delta: -3, english: "3 years younger than your real age, 36", englishShort: "3 years younger than your real age",
            chinese: "比实际的 36 岁小 3 岁", chineseShort: "比实际年龄小 3 岁"
        ),
        Said(
            delta: -1, english: "1 year younger than your real age, 36", englishShort: "1 year younger than your real age",
            chinese: "比实际的 36 岁小 1 岁", chineseShort: "比实际年龄小 1 岁"
        ),
        Said(
            delta: 0, english: "The same as your real age", englishShort: "The same as your real age",
            chinese: "和实际年龄一样", chineseShort: "和实际年龄一样"
        ),
        Said(
            delta: 1, english: "1 year older than your real age, 36", englishShort: "1 year older than your real age",
            chinese: "比实际的 36 岁大 1 岁", chineseShort: "比实际年龄大 1 岁"
        ),
        Said(
            delta: 6, english: "6 years older than your real age, 36", englishShort: "6 years older than your real age",
            chinese: "比实际的 36 岁大 6 岁", chineseShort: "比实际年龄大 6 岁"
        ),
    ]

    /// The catalogue's values, filled in as `ReadoutText.bodyAgeLine` and `bodyAgeTitle` fill them: the years first, then the
    /// real age. Chinese names the real age first, which only positional specifiers can do.
    @Test("The words for three and one year younger, the same, one and six years older, in both languages", arguments: said)
    func words(_ said: Said) throws {
        let figures = BodyAgeFigures(actualAge: 36, delta: said.delta, weekIndex: 1)
        let line: (key: String, short: String, years: Int)
        switch figures.comparison {
        case .younger(let years):
            line = years == 1 ? ("detail.bodyAge.younger.one %lld %lld", "home.bodyAge.younger.one %lld", years)
                : ("detail.bodyAge.younger %lld %lld", "home.bodyAge.younger %lld", years)
        case .older(let years):
            line = years == 1 ? ("detail.bodyAge.older.one %lld %lld", "home.bodyAge.older.one %lld", years)
                : ("detail.bodyAge.older %lld %lld", "home.bodyAge.older %lld", years)
        case .same:
            line = ("home.bodyAge.same", "home.bodyAge.same", 0)
        }
        let catalog = try Catalog.read()
        #expect(try catalog.filled(line.key, "en", [line.years, 36]) == said.english)
        #expect(try catalog.filled(line.short, "en", [line.years]) == said.englishShort)
        #expect(try catalog.filled(line.key, "zh-Hans", [line.years, 36]) == said.chinese)
        #expect(try catalog.filled(line.short, "zh-Hans", [line.years]) == said.chineseShort)
    }

    /// The choice of the key is made in the app's target, which these tests cannot link: its source has to take the singular.
    @Test("ReadoutText says the singular for one year in all four lines")
    func oneYearIsSingular() throws {
        let source: String = try Catalog.text("App/Home/ReadoutText.swift")
        for key in ["home.bodyAge.younger", "home.bodyAge.older", "detail.bodyAge.younger", "detail.bodyAge.older"] {
            #expect(source.contains("years == 1 ? Text(\"\(key).one "), "\(key)")
        }
    }

    @Test("No string about body age speaks of a range, of peers or of par, in either language")
    func noRangeAndNoPeers() throws {
        let catalog = try Catalog.read()
        let about: [String] = catalog.strings.keys.filter { key in key.contains("bodyAge") }.sorted()
        #expect(about.count > 20, "the keys are found")
        for key in about {
            for (language, banned) in [("en", ["range", "peers", "on par", "likely"]), ("zh-Hans", ["区间", "范围", "持平", "同龄人"])] {
                let value: String = try catalog.value(key, language).lowercased()
                #expect(!banned.contains { word in value.contains(word) }, "\(key) \(language): \(value)")
            }
        }
    }

    /// `Shared/Localizable.xcstrings`, read from the repository: a package test has no string catalogue in its bundle.
    private struct Catalog {
        let strings: [String: Any]

        static func text(_ path: String) throws -> String {
            var root = URL(fileURLWithPath: #filePath)
            for _ in 0..<4 { root.deleteLastPathComponent() }
            return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
        }

        static func read() throws -> Catalog {
            let object: Any = try JSONSerialization.jsonObject(with: Data(text("Shared/Localizable.xcstrings").utf8))
            return Catalog(strings: try #require((object as? [String: Any])?["strings"] as? [String: Any]))
        }

        func value(_ key: String, _ language: String) throws -> String {
            let localizations = (strings[key] as? [String: Any])?["localizations"] as? [String: Any]
            let unit = (localizations?[language] as? [String: Any])?["stringUnit"] as? [String: Any]
            return try #require(unit?["value"] as? String, "\(key) \(language)")
        }

        func filled(_ key: String, _ language: String, _ arguments: [Int]) throws -> String {
            String(format: try value(key, language), arguments: arguments.map { number in number as any CVarArg })
        }
    }

    // MARK: - A number, an early number, or what is missing

    @Test("The report's number first; without a report the weekly one, settled or early")
    func numbers() {
        let summary = BodyAgeSummary(displayDelta: 6, interval: 3...9, presentation: .olderThanPeers, weekIndex: 352, lowConfidenceItems: [])
        let settled = ReadoutFixtures.estimate(delta: -6.2, lower: -8.4, upper: -4.1, displayed: -6, weekIndex: 351)
        let calibrating = ReadoutFixtures.estimate(delta: -2.6, lower: -6.1, upper: 0.4, displayed: nil, weekIndex: 350)
        #expect(
            BodyAgeFigures.state(summary: summary, latestEstimate: settled, actualAge: 50)
                == .released(BodyAgeFigures(actualAge: 50, delta: 6, weekIndex: 352))
        )
        #expect(
            BodyAgeFigures.state(summary: nil, latestEstimate: settled, actualAge: 50)
                == .released(BodyAgeFigures(actualAge: 50, delta: -6, weekIndex: 351)),
            "settled, and no report yet: the same week's number"
        )
        #expect(
            BodyAgeFigures.state(summary: nil, latestEstimate: calibrating, actualAge: 40)
                == .early(EarlyBodyAgeEstimate(figures: BodyAgeFigures(actualAge: 40, delta: -3, weekIndex: 350)))
        )
        #expect(
            BodyAgeFigures.state(summary: nil, latestEstimate: calibrating, actualAge: 40, isReadingHistory: true)
                == BodyAgeFigures.state(summary: nil, latestEstimate: calibrating, actualAge: 40),
            "a number in hand is shown while the rest of the history comes in"
        )
    }

    /// An estimate that has no number, and what its person is asked for.
    struct Waiting: Sendable, CustomTestStringConvertible {
        let testDescription: String
        let estimate: BaselineAgeEstimate?
        let wait: BodyAgeFigures.Wait
    }

    /// What the engine works out from the other signals alone is close to the real age for everybody: it is in the estimate
    /// (`delta`, −0.4 here) and must not come out as an early number.
    static let waiting: [Waiting] = [
        Waiting(testDescription: "no estimate yet", estimate: nil, wait: .nights),
        Waiting(
            testDescription: "no cardio fitness reading in 90 days",
            estimate: ReadoutFixtures.estimate(delta: -0.4, lower: -2, upper: 1, displayed: nil, missing: .cardioFitness), wait: .cardioFitness
        ),
        Waiting(
            testDescription: "fewer than seven scored nights",
            estimate: ReadoutFixtures.estimate(delta: -2.6, lower: -6, upper: 1, displayed: nil, missing: .nights), wait: .nights
        ),
        // Stored by AgeEngine 3.7.0 or earlier, which said nothing of what is missing; there until the next settlement.
        Waiting(
            testDescription: "an older estimate in which cardio fitness did not count",
            estimate: ReadoutFixtures.estimate(
                delta: -0.4, lower: -2, upper: 1, displayed: nil,
                contributions: AgeMetric.allCases.map { ReadoutFixtures.contribution($0, years: -0.4, greyed: $0 == .vo2Max) }
            ),
            wait: .cardioFitness
        ),
    ]

    /// Someone whose past nights are still being read must not be told to wear the watch for a week, nor to go for walks.
    @Test("Without a number: what it takes, or not read yet while the history comes in", arguments: waiting)
    func waits(_ person: Waiting) {
        #expect(BodyAgeFigures.state(summary: nil, latestEstimate: person.estimate, actualAge: 40) == .waiting(person.wait))
        #expect(
            BodyAgeFigures.state(summary: nil, latestEstimate: person.estimate, actualAge: 40, isReadingHistory: true) == .waiting(.notRead)
        )
        // Without a birthday or a sex there will never be one, and the reading of the history stands still for the want of them.
        #expect(
            BodyAgeFigures.state(summary: nil, latestEstimate: person.estimate, actualAge: nil, isReadingHistory: true, needsProfile: true)
                == .waiting(.profile)
        )
        // The day's report still has the last number it was made with: that is the number shown.
        let summary = BodyAgeSummary(displayDelta: -2, interval: -4...0, presentation: .onParWithPeers, weekIndex: 352, lowConfidenceItems: [])
        #expect(
            BodyAgeFigures.state(summary: summary, latestEstimate: person.estimate, actualAge: 40)
                == .released(BodyAgeFigures(actualAge: 40, delta: -2, weekIndex: 352))
        )
        #expect(
            BodyAgeFigures.state(summary: summary, latestEstimate: person.estimate, actualAge: nil, needsProfile: true)
                == .released(BodyAgeFigures(actualAge: nil, delta: -2, weekIndex: 352)),
            "a number in hand stays when Health stops giving the birthday"
        )
    }

    /// The three sentences that ask for something, and the plain one while the history is read (`ReadoutText.bodyAgeWait`).
    @Test("Each wait has its sentence in both languages")
    func waitSentences() throws {
        let catalog = try Catalog.read()
        let source: String = try Catalog.text("App/Home/ReadoutText.swift")
        for (wait, key, english, chinese) in [
            (".profile", "home.bodyAge.wait.profile", "birthday and sex", "生日和性别"),
            (".nights", "home.bodyAge.wait.nights", "for a week", "一周"),
            (".cardioFitness", "home.bodyAge.wait.cardioFitness", "Walk fast, run or hike outside", "快走"),
            (".notRead", "home.entry.pending", "", ""),
        ] {
            #expect(source.contains("case \(wait): \"\(key)\""), "\(wait)")
            #expect(try english.isEmpty || catalog.value(key, "en").contains(english), "\(wait)")
            #expect(try chinese.isEmpty || catalog.value(key, "zh-Hans").contains(chinese), "\(wait)")
        }
    }

    @Test("An early number is the difference rounded half away from zero; a settled estimate is not an early one")
    func earlyNumber() throws {
        for (delta, shown) in [(-2.6, -3), (-2.5, -3), (-0.4, 0), (5.5, 6)] {
            let estimate = ReadoutFixtures.estimate(delta: delta, lower: delta - 2, upper: delta + 2, displayed: nil)
            let early = try #require(EarlyBodyAgeEstimate.make(estimate: estimate, actualAge: 30))
            #expect(early.figures == BodyAgeFigures(actualAge: 30, delta: shown, weekIndex: 352), "\(delta)")
        }
        #expect(EarlyBodyAgeEstimate.make(estimate: ReadoutFixtures.estimate(delta: 1, lower: 0, upper: 2, displayed: 1), actualAge: 30) == nil)
        // The engine's floor holds for the early number too (AgeEngine 3.8.0): nobody is shown a body age under 18. Without a birthday
        // there is no age to raise it to.
        let young = ReadoutFixtures.estimate(delta: -2.6, lower: -5, upper: 0, displayed: nil)
        #expect(EarlyBodyAgeEstimate.make(estimate: young, actualAge: 19)?.figures.point == 18)
        #expect(EarlyBodyAgeEstimate.make(estimate: young, actualAge: nil)?.figures.delta == -3)
    }

    // MARK: - What makes it younger or older

    @Test("The biggest effect first, equal ones in the signals' order; what does not count has no row")
    func factors() {
        let contributions = [
            ReadoutFixtures.contribution(.vo2Max, years: -0.8),
            ReadoutFixtures.contribution(.sleepRHR, years: 1.2),
            ReadoutFixtures.contribution(.sleepRegularity, years: -0.8),
            ReadoutFixtures.contribution(.walkingSpeed, years: 0, weight: 0),
        ]
        #expect(BodyAgeFigures.factors(contributions) == [
            BodyAgeFigures.Factor(metric: .sleepRHR, effect: .older),
            BodyAgeFigures.Factor(metric: .vo2Max, effect: .younger),
            BodyAgeFigures.Factor(metric: .sleepRegularity, effect: .younger),
        ])
        let left = [
            ReadoutFixtures.contribution(.vo2Max, years: 0, greyed: true),
            ReadoutFixtures.contribution(.sleepRHR, years: 0),
            ReadoutFixtures.contribution(.walkingSpeed, years: 0.3),
        ]
        #expect(BodyAgeFigures.factors(left) == [BodyAgeFigures.Factor(metric: .walkingSpeed, effect: .older)])
        #expect(BodyAgeFigures.factors([]).isEmpty)
    }
}
