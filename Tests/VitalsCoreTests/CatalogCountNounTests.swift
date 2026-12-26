import Foundation
import Testing

/// A count before a plural noun ("%lld nights") reads wrong when the count is 1 ("1 nights"). Since 3 November 2026 every such
/// English value in `Shared/Localizable.xcstrings` either has plural forms (`variations.plural`, one and other), or is listed
/// here with the reason its count is never 1: an engine constant of 2 or more, or a call site that says the singular itself.
/// A new value of that shape fails until it is given plural forms or a reason; a listed key that no longer has the shape fails
/// too, so the list keeps no dead entries.
@Suite("Catalog: counts before plural nouns have plural forms or a reason")
struct CatalogCountNounTests {

    static let catalog = "Shared/Localizable.xcstrings"

    /// A count placeholder, a space, then a plural noun ("7-night" and "%lld min" are not plural nouns). The placeholder is `%lld`,
    /// or `%@` for a count formatted at the call site ("%@ steps", "6,240 steps"; outside review A-23, 20 November 2026).
    static let pattern = #"%(?:\d+\$)?(?:lld|@) (?:nights|weeks|days|hours|minutes|stretches|years|times|answers|walks|sessions|steps)\b"#

    /// Keys whose count is never 1, and why.
    static let neverOne: [String: String] = [
        "detail.bodyAge.chart.a11y %lld": "ReadoutConstants.bodyAgeChartWeeks (12)",
        "detail.bodyAge.chart.title %lld": "ReadoutConstants.bodyAgeChartWeeks (12)",
        "detail.bodyAge.older %lld %lld": "ReadoutText.bodyAgeLine says the .one key (\"%lld year older\") for one",
        "detail.bodyAge.younger %lld %lld": "ReadoutText.bodyAgeLine says the .one key (\"%lld year younger\") for one",
        "detail.energy.how %lld": "SceneConstants.Scene.CurrentEnergy.validity in hours (3)",
        "detail.figureAge.line.steps %@ %@": "YouPage says it in words alone for one",
        "detail.road.answer %@": "StepsPage says detail.road.answer.one (\"One step so far\", \"到现在一步\") for one",
        "detail.road.do.walk.adds %lld %@": "the steps of a walk of 15 to 45 minutes (ActionConstants), a hundred a minute",
        "detail.road.how %lld": "ReadoutConstants.shortSleepHours (6)",
        "detail.road.walk.closer %lld %@ %@": "a walk of 15 to 45 minutes (ActionConstants); the steps are a day's, to the hundred",
        "detail.road.walk.closes %lld %@ %@": "a walk of 15 to 45 minutes (ActionConstants); the steps are a day's, to the hundred",
        "detail.slope.chart.a11y %lld": "one point per night of the chart's range, 7, 28 or 90 (ChartRange; MetricSeriesBuilder fills every day)",
        "detail.scrub.steps %@": "ReadoutText.steps says detail.scrub.oneStep (\"One step\", \"一步\") for one",
        "detail.slope.chart.partial %lld %lld": "the count before the noun is the chart's range: 7, 28 or 90 (ChartRange)",
        "detail.slope.chart.reading %lld": "the range that needs the longer series: 90 (ChartRange.quarter)",
        "detail.slope.chart.unavailable %lld %lld": "the count before the noun is the range that needs the longer series: 90 (ChartRange.quarter)",
        "detail.slope.chart.title %lld": "the chart's range, 7, 28 or 90 (ChartRange), or ReadoutConstants.rollingNights (7)",
        "detail.slope.drawing.a11y %lld %lld": "ReadoutConstants.rollingNights (7) and usualWeeks (4)",
        "detail.slope.drawing.weeks %lld": "ReadoutConstants.usualWeeks (4)",
        "detail.slope.how %lld %lld": "ReadoutConstants.rollingNights (7) and usualWeeks (4)",
        "detail.slope.line.good %lld": "InsightsConstants.Series.rolling7Days (7)",
        "detail.slope.line.low %lld": "InsightsConstants.Series.rolling7Days (7)",
        "detail.slope.line.nights %lld": "InsightsConstants.Series.rolling7Days (7)",
        "detail.slope.line.normal %lld": "InsightsConstants.Series.rolling7Days (7)",
        "detail.slope.line.veryLow %lld": "InsightsConstants.Series.rolling7Days (7)",
        "focus.endSheet.stretches %lld": "SessionFactsRow says focus.endSheet.oneStretch (\"One stretch\", \"一段\") for one",
        "home.bodyAge.older %lld": "ReadoutText.bodyAgeTitle says the .one key (\"%lld year older\") for one",
        "home.bodyAge.younger %lld": "ReadoutText.bodyAgeTitle says the .one key (\"%lld year younger\") for one",
        "home.notebook.tab.week %lld": "NotebookWeek.dayCount (7)",
        "home.notebook.week.empty %lld": "NotebookWeek.dayCount (7)",
        "home.notebook.when.nights %lld": "ReadoutConstants.rollingNights (7)",
        "methods.experiment.options %lld %lld": "the experiment's two option lengths, in minutes, both above 1",
        "methods.experiment.rule %lld %lld": "ExperimentConstants.Analysis.minimumClaimDays (56)",
        "methods.forecastScorecard.note %lld %@": "SceneConstants.Forecast.Calibration.intervalWeeks (4)",
        "onboarding.finale.history.read %lld": "the backfill's window, BackfillPlanner.windowDays (90)",
        "onboarding.finale.history.reading %lld": "the backfill's window, BackfillPlanner.windowDays (90)",
        "onboarding.finale.month.stamp %lld": "EngineParameters.SWC.establishmentWindowCycles (28)",
        "paywall.terms.after %lld": "the trial's length in days (14)",
        "paywall.terms.length %lld": "the trial's length in days (14)",
        "scene.answer.fact.heart %lld": "InsightsConstants.Series.rolling7Days (7)",
        "scene.answer.fact.week.above %lld %lld": "InsightsConstants.Series.rolling7Days (7) nights; the first number is a percent",
        "scene.answer.fact.week.below %lld %lld": "InsightsConstants.Series.rolling7Days (7) nights; the first number is a percent",
        "scene.answer.fact.week.usual %lld": "InsightsConstants.Series.rolling7Days (7)",
        "scene.answer.fact.steps %@": "a typical day's steps with a walk of at least 15 minutes in them, to the hundred (SceneDayAdvice)",
    ]

    /// Key → English value, for values without plural forms (those with plural forms pass as they are).
    static func singleEnglishValues() throws -> [String: String] {
        let data = try Data(contentsOf: RepositorySources.root.appendingPathComponent(catalog))
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let strings = try #require(object["strings"] as? [String: Any])
        var values: [String: String] = [:]
        for (key, entry) in strings {
            let localizations = (entry as? [String: Any])?["localizations"] as? [String: Any]
            let english = localizations?["en"] as? [String: Any]
            guard let unit = english?["stringUnit"] as? [String: Any], let value = unit["value"] as? String else { continue }
            values[key] = value
        }
        return values
    }

    static func countsPluralNoun(_ value: String) -> Bool {
        value.range(of: pattern, options: .regularExpression) != nil
    }

    @Test("Every English count before a plural noun has plural forms or a listed reason")
    func countsBeforePluralNounsAreCovered() throws {
        let values = try Self.singleEnglishValues()
        #expect(!values.isEmpty)
        let uncovered = values.filter { key, value in Self.countsPluralNoun(value) && Self.neverOne[key] == nil }.keys.sorted()
        #expect(uncovered.isEmpty, "Give these plural forms (one, other) in the catalog, or list why the count is never 1: \(uncovered)")
    }

    @Test("Every listed key still puts a count before a plural noun")
    func listedKeysAreLive() throws {
        let values = try Self.singleEnglishValues()
        for key in Self.neverOne.keys.sorted() {
            #expect(values[key].map(Self.countsPluralNoun) == true, "\(key) no longer counts a plural noun: drop it from the list")
        }
    }
}
