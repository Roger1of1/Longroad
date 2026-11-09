import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import Insights

/// Non-finite values never reach the wellness export (TS-5 finding 3, approved by Roger on 3 November 2026). The export is
/// `CanonicalJSON`, whose encoder refuses NaN and ±∞, and the builder passed them on to the monthly summaries, the trends and the
/// coverage, so one such value made the whole export fail, while the CSV left it as an empty cell. Now a non-finite daily value is
/// a missing day in the months, as in the CSV, and a statistic, trend statement or coverage that is not finite is left out, each
/// as `docs/schemas/wellness-export.schema.json` allows. Runs on Linux and on the Mac.
///
/// Exports of finite inputs are unchanged byte for byte: checked on 3 November 2026 against the builder before the change, over
/// 186 exports and their CSVs (docs/progress.md, "TS-5's two export fixes").
@Suite("WellnessExportBuilder: non-finite values are dropped, as in the CSV")
struct WellnessExportNonFiniteTests {

    typealias F = SeriesFixtures

    private static let nonFinite: [Double] = [.nan, .infinity, -.infinity]

    /// Validates against the schema's summaries definition; the encoding itself throws on any non-finite number.
    private static func validate(_ export: WellnessExport) throws -> [JSONSchemaFailure] {
        let schema = try ExportSchemaFiles.schema(ExportSchemaFiles.wellnessExport)
        return try schema.validate(JSONValue(parsing: CanonicalJSON.encode(export)), at: "#/$defs/wellnessExport")
    }

    private static func everyNumberIsFinite(_ export: WellnessExport) -> Bool {
        let statistics = export.monthly.values.flatMap { $0 }.flatMap { [$0.median, $0.lowerQuartile, $0.upperQuartile].compactMap { $0 } }
        let trends = export.trends.flatMap { [$0.change, $0.interval90.lowerBound, $0.interval90.upperBound] }
        return (statistics + trends + Array(export.coverage.values)).allSatisfy(\.isFinite)
    }

    /// The metrics whose daily values `inputs(_:)` replaces.
    private static let replaced: [MetricID] = [.heartRateRecovery, .sleepRegularity, .bodyAge]

    /// The fixture with a one-minute heart rate recovery sample on days 12 and 40, its sleep regularity week and its body age
    /// week replaced by `value` (nil: those days without a value). These three reach the export builder as they are: the series
    /// builder draws no band from their values. (A NaN steps or VO2 max value stops the series builder itself, where a band or an
    /// uncertainty becomes a `ClosedRange` with a NaN bound; the store never holds such a value, its encoder refuses it. TS-5
    /// finding, not changed here.)
    private static func inputs(_ value: Double?, audience: ExportAudience = .personal) -> WellnessExportInputs {
        let base = WellnessExportTests.inputs(audience: audience)
        let series = base.series
        let samples = value.map { value in [F.day(12), F.day(40)].map { SeriesInputs.Sample(day: $0, value: value) } } ?? []
        let replaced = SeriesInputs(
            nights: series.nights, appleDays: series.appleDays, vo2Samples: series.vo2Samples, heartRateRecoverySamples: samples,
            sleepRegularity: value.map { [SeriesInputs.Weekly(day: F.day(6), value: $0)] } ?? [],
            bodyAge: value.map { [SeriesInputs.Weekly(day: F.day(6), value: $0, interval: -4...0)] } ?? [],
            vo2SampleSD: series.vo2SampleSD, userTagged: series.userTagged, reproductivePauses: series.reproductivePauses
        )
        return WellnessExportInputs(
            generatedAt: base.generatedAt, days: base.days, audience: base.audience, series: replaced, trends: base.trends,
            loadAlertDays: base.loadAlertDays, bodyAgeOptedOut: base.bodyAgeOptedOut
        )
    }

    @Test("The reason: CanonicalJSON refuses a non-finite number, so a single one would stop the whole export")
    func canonicalJSONRefusesNonFiniteNumbers() {
        for value in Self.nonFinite {
            #expect(throws: (any Error).self) {
                _ = try CanonicalJSON.encode(MonthSummary(year: 2026, month: 1, median: value, lowerQuartile: 1, upperQuartile: 2, validDays: 3, sources: []))
            }
        }
    }

    @Test("Monthly summaries: a NaN or an infinite daily value is a missing day, as in the CSV; the export encodes and validates")
    func nonFiniteDailyValuesAreMissingDays() throws {
        for audience in ExportAudience.allCases {
            let missing = WellnessExportBuilder.build(Self.inputs(nil, audience: audience))
            let missingCSV = ExportCSV.text(
                rows: WellnessExportBuilder.csvRows(Self.inputs(nil, audience: audience)),
                metrics: WellnessExportBuilder.csvMetrics(Self.inputs(nil, audience: audience))
            )
            for value in Self.nonFinite {
                let inputs = Self.inputs(value, audience: audience)
                let export = WellnessExportBuilder.build(inputs)
                let failures = try Self.validate(export)
                #expect(failures.isEmpty, "\(audience) \(value): \(failures)")
                #expect(Self.everyNumberIsFinite(export), "\(audience) \(value)")
                // The months are those of the same days without a value: not counted, not summarized.
                for metric in MetricID.allCases {
                    #expect(export.monthly[metric] == missing.monthly[metric], "\(audience) \(value) \(metric)")
                }
                for metric in Self.replaced {
                    #expect(export.monthly[metric]?.allSatisfy { $0.validDays == 0 && $0.median == nil && $0.sources.isEmpty } ?? (metric == .bodyAge))
                }
                #expect(export.monthly[.heartRateRecovery]?.count == 3, "January to March, each without a value")
                // The CSV leaves the same cells empty.
                let csv = ExportCSV.text(rows: WellnessExportBuilder.csvRows(inputs), metrics: WellnessExportBuilder.csvMetrics(inputs))
                #expect(csv == missingCSV, "\(audience) \(value)")
            }
        }
    }

    @Test("Monthly summaries: a statistic that overflows from finite values is left absent, and the export still encodes")
    func overflowingStatisticsAreAbsent() throws {
        // The median of 1e308 and 1.7e308 is their sum over 2, which overflows; the quartiles interpolate and stay finite.
        let series = F.inputs(
            nights: F.nights(2), appleDays: [F.appleDay(0, steps: 1.0e308), F.appleDay(1, steps: 1.7e308)]
        )
        let inputs = WellnessExportInputs(
            generatedAt: Date(timeIntervalSince1970: 1_800_000_000), days: F.range(0, 1), audience: .personal, series: series
        )
        let export = WellnessExportBuilder.build(inputs)
        let steps = try #require(export.monthly[.steps]?.first)
        #expect(steps.validDays == 2 && steps.median == nil)
        #expect(steps.lowerQuartile == 1.0e308 + 0.25 * (1.7e308 - 1.0e308))
        #expect(steps.upperQuartile == 1.0e308 + 0.75 * (1.7e308 - 1.0e308))
        #expect(try Self.validate(export).isEmpty)
        // Spread over the whole range, the quartiles overflow and the median stays.
        let wide = WellnessExportBuilder.build(WellnessExportInputs(
            generatedAt: inputs.generatedAt, days: inputs.days, audience: .personal,
            series: F.inputs(nights: F.nights(2), appleDays: [F.appleDay(0, steps: -1.7e308), F.appleDay(1, steps: 1.7e308)])
        ))
        let spread = try #require(wide.monthly[.steps]?.first)
        #expect(spread.median == 0 && spread.lowerQuartile == nil && spread.upperQuartile == nil)
        #expect(try Self.validate(wide).isEmpty)
    }

    @Test("Trends: a statement with a NaN or infinite change or interval end is left out; the others stay, in order")
    func nonFiniteTrendsAreLeftOut() throws {
        func trend(_ metric: MetricID, change: Double, interval: ClosedRange<Double>) -> TrendStatement {
            TrendStatement(metric: metric, kind: .longTerm, direction: .higher, change: change, interval90: interval, unit: .percent, weeks: 8)
        }
        let kept = [trend(.hrv, change: -6.5, interval: -11.25...(-1.75)), trend(.steps, change: 900, interval: 100...1_700)]
        // A NaN cannot be a bound of the interval: `ClosedRange` checks lower ≤ upper (in a debug build even for unchecked
        // bounds), so the guard meets NaN only in the change, and ±∞ in either.
        var dropped: [TrendStatement] = Self.nonFinite.map { trend(.sleepingHeartRate, change: $0, interval: -1...1) }
        dropped.append(trend(.respiratoryRate, change: 0.5, interval: -Double.infinity...1))
        dropped.append(trend(.walkingSpeed, change: 0.5, interval: 0...Double.infinity))
        dropped.append(trend(.bedtime, change: .infinity, interval: -Double.infinity...Double.infinity))
        var interleaved: [TrendStatement] = [dropped[0], kept[0]]
        interleaved.append(contentsOf: dropped.dropFirst())
        interleaved.append(kept[1])
        let mixed = WellnessExportBuilder.build(WellnessExportTests.inputs(audience: .personal, trends: interleaved))
        #expect(mixed.trends == kept)
        #expect(mixed.methodNotes.contains("export.note.trends"))
        #expect(try Self.validate(mixed).isEmpty)
        #expect(Self.everyNumberIsFinite(mixed))
        // Only non-finite statements: no trend, and no note about trends.
        let none = WellnessExportBuilder.build(WellnessExportTests.inputs(audience: .doctor, trends: dropped))
        #expect(none.trends.isEmpty && !none.methodNotes.contains("export.note.trends"))
        #expect(try Self.validate(none).isEmpty)
        // Finite statements pass the guard unchanged.
        #expect(kept.allSatisfy(WellnessExportBuilder.isFinite) && dropped.allSatisfy { !WellnessExportBuilder.isFinite($0) })
    }

    @Test("Coverage: a NaN or infinite coverage leaves the metric out of the map; finite ones are untouched")
    func nonFiniteCoverageIsLeftOut() throws {
        let coverage: [MetricID: Double] = [.hrv: .nan, .steps: .infinity, .bedtime: -.infinity, .sleepDuration: 0.5, .bodyAge: 0, .bloodOxygen: 1]
        let finite = WellnessExportBuilder.finiteCoverage(coverage)
        #expect(finite == [.sleepDuration: 0.5, .bodyAge: 0, .bloodOxygen: 1])
        let export = WellnessExport(
            generatedAt: Date(timeIntervalSince1970: 1_800_000_000), days: F.range(0, 1), audience: .personal, monthly: [:], trends: [],
            episodes: [], coverage: finite, methodNotes: [ReportCopy.exportDisclaimerKey], excludesBodyAge: false
        )
        #expect(try Self.validate(export).isEmpty)
        // The builder's coverage is a count of days over the window, finite and in [0, 1] even with non-finite daily values.
        for value in Self.nonFinite {
            let built = WellnessExportBuilder.build(Self.inputs(value))
            #expect(built.coverage.values.allSatisfy { $0.isFinite && (0...1).contains($0) })
            #expect(Set(built.coverage.keys) == Set(WellnessExportBuilder.csvMetrics(Self.inputs(value))))
        }
        let unchanged: [MetricID: Double] = [.hrv: 1, .steps: 2.0 / 3.0, .bedtime: 0]
        #expect(WellnessExportBuilder.finiteCoverage(unchanged) == unchanged)
    }
}
