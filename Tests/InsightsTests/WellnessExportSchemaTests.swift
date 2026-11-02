import Foundation
import Testing
import TestSupport
import VitalsCore
@testable import Insights

/// The wellness export against its Longroad-owned schema, `docs/schemas/wellness-export.schema.json`, and the daily CSV against
/// its column contract, `docs/schemas/wellness-export-csv.md` (TS-5). Runs on Linux and on the Mac.
///
/// `WellnessExportFile`, the three-member wrapper, lives in AppCore (Mac only): here the summaries (`WellnessExport`, Insights)
/// are encoded with the production coder (`CanonicalJSON`) and validated against the schema's `wellnessExport` definition, and
/// the committed sample's `export` member is decoded with the production decoder. `ExportFormatContractTests` (AppCoreTests,
/// Mac) validates the real wrapper, its envelope and the sample through `WellnessExportFile.decode`.
@Suite("Export schemas: the wellness export and its CSV")
struct WellnessExportSchemaTests {

    static let exportPointer = "#/$defs/wellnessExport"

    private static func schema() throws -> JSONSchemaDocument {
        try ExportSchemaFiles.schema(ExportSchemaFiles.wellnessExport)
    }

    private static func encoded(_ export: WellnessExport) throws -> JSONValue {
        try JSONValue(parsing: CanonicalJSON.encode(export))
    }

    /// The builder's own output for every audience, with trends, a paused cycle and body age turned off.
    private static func builderExports() -> [WellnessExport] {
        let trend = TrendStatement(
            metric: .hrv, kind: .longTerm, direction: .lower, change: -6.5, interval90: -11.25...(-1.75), unit: .percent, weeks: 8
        )
        return ExportAudience.allCases.flatMap { audience in
            [
                WellnessExportBuilder.build(WellnessExportTests.inputs(audience: audience)),
                WellnessExportBuilder.build(WellnessExportTests.inputs(
                    audience: audience, optedOut: true, pauses: [SeriesFixtures.day(30)...SeriesFixtures.day(45)], trends: [trend]
                )),
            ]
        }
    }

    @Test("The schema loads (every keyword implemented), has an $id, and documents every member")
    func schemaIsCompleteAndDocumented() throws {
        let schema = try Self.schema()
        #expect(schema.id == "urn:longroad:schema:wellness-export:1")
        #expect(schema.undocumentedProperties().isEmpty, "\(schema.undocumentedProperties())")
    }

    @Test("The builder's exports for every audience, and the hand-built ones, encode to JSON the schema accepts")
    func exportsValidate() throws {
        let schema = try Self.schema()
        for export in Self.builderExports() + WellnessExportSamples.everyCase() {
            let failures = try schema.validate(Self.encoded(export), at: Self.exportPointer)
            #expect(failures.isEmpty, "\(export.audience): \(failures)")
        }
    }

    @Test("Together they exercise every member of the summaries (present and, if optional, absent) and every closed-set value")
    func everyMemberAndValueIsExercised() throws {
        let schema = try Self.schema()
        var coverage = JSONSchemaCoverage()
        for export in Self.builderExports() + WellnessExportSamples.everyCase() {
            _ = try schema.validate(Self.encoded(export), at: Self.exportPointer, coverage: &coverage)
        }
        let uncovered = schema.uncovered(by: coverage, from: Self.exportPointer)
        #expect(uncovered.isEmpty, "\(uncovered.joined(separator: "\n"))")
    }

    @Test("The schema's closed sets are the production ones")
    func closedSetsMatchTheProductionTypes() throws {
        let schema = try Self.schema()
        func strings(_ pointer: String) throws -> [String] {
            try #require(schema.resolve(pointer)?.objectValue?["enum"]?.arrayValue, "no enum at \(pointer)").compactMap(\.stringValue)
        }
        #expect(try strings("#/$defs/metricID") == MetricID.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/sourceDevice") == SourceDevice.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/metricUnit") == MetricUnit.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/trendStatement/properties/kind") == TrendKind.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/trendStatement/properties/direction") == ChangeVerdict.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/episodeSummary/properties/kind") == EpisodeKind.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/wellnessExport/properties/audience") == ExportAudience.allCases.map(\.rawValue))
        #expect(try strings("#/$defs/wellnessExport/properties/methodNotes/items") == ReportCopy.exportNotes.map(\.key))
    }

    @Test("The committed sample validates, and its summaries decode with CanonicalJSON to exactly what it was written from")
    func committedSampleDecodesAndValidates() throws {
        let data = try ExportSchemaFiles.data(ExportSchemaFiles.Sample.wellnessFormatVersion1)
        let schema = try Self.schema()
        let failures = try schema.validate(JSONValue(parsing: data))
        #expect(failures.isEmpty, "\(failures)")
        let file = try CanonicalJSON.decode(WellnessExportSamples.FileShape.self, from: data)
        #expect(file.formatVersion == 1)
        #expect(file.export == WellnessExportSamples.formatVersion1Sample())
        #expect(file.csv == WellnessExportSamples.formatVersion1CSV)
        #expect(try JSONValue(parsing: CanonicalJSON.encode(file)).isSchemaEqual(to: JSONValue(parsing: data)), "the sample does not round-trip")
    }

    @Test("The schema rejects the changes that would break an old export or its reader")
    func schemaRejectsBreakingChanges() throws {
        let schema = try Self.schema()
        let base = try Self.encoded(WellnessExportSamples.formatVersion1Sample())
        func member(_ name: String, _ value: JSONValue) throws -> JSONValue {
            try base.editing { members in members.map { $0.key == name ? JSONObject.Member(key: name, value: value) : $0 } }
        }
        let mutations: [(name: String, value: JSONValue, expected: String)] = try [
            ("a WHOOP score as a metric", member("coverage", .object(JSONObject(members: [.init(key: "recovery", value: .number(JSONNumber(1)))]))), "recovery"),
            ("an unknown audience", member("audience", .string("patient")), "audience"),
            ("a coverage above 1", member("coverage", .object(JSONObject(members: [.init(key: "hrv", value: .number(JSONNumber(2)))]))), "coverage"),
            ("an unknown method note", member("methodNotes", .array([.string("export.note.new")])), "methodNotes"),
            ("a one-day window as one item", member("days", .array([.object(JSONObject(members: [
                .init(key: "day", value: .number(JSONNumber(1))), .init(key: "month", value: .number(JSONNumber(10))),
                .init(key: "year", value: .number(JSONNumber(2026))),
            ]))])), "days"),
            ("a member dropped", base.editing { $0.filter { $0.key != "excludesBodyAge" } }, "excludesBodyAge"),
            ("a member added", base.editing { $0 + [.init(key: "microlives", value: .array([]))] }, "microlives"),
        ]
        #expect(try schema.validate(base, at: Self.exportPointer).isEmpty)
        for mutation in mutations {
            let failures = try schema.validate(mutation.value, at: Self.exportPointer)
            #expect(!failures.isEmpty, "\(mutation.name) was accepted")
            #expect(failures.contains { $0.description.contains(mutation.expected) }, "\(mutation.name): \(failures)")
        }
    }

    // MARK: - The CSV's column contract

    /// The column table of `docs/schemas/wellness-export-csv.md`: rows whose first cell is a backticked column name, with the
    /// unit and cadence cells (backticked, or a dash for the date).
    private static func documentedColumns() throws -> [(column: String, unit: String, cadence: String)] {
        let text = try String(decoding: ExportSchemaFiles.data("wellness-export-csv.md"), as: UTF8.self)
        return text.split(separator: "\n").compactMap { line -> (String, String, String)? in
            let cells = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            guard cells.count >= 5, cells[1].hasPrefix("`"), cells[1].hasSuffix("`") else { return nil }
            func bare(_ cell: String) -> String { cell.trimmingCharacters(in: CharacterSet(charactersIn: "`")) }
            return (bare(cells[1]), bare(cells[2]), bare(cells[3]))
        }
    }

    @Test("The CSV contract lists date and then every metric in MetricID order, each with its storage unit and cadence")
    func csvContractMatchesTheMetrics() throws {
        let columns = try Self.documentedColumns()
        #expect(columns.map(\.column) == [InsightsConstants.Export.csvDateColumn] + MetricID.allCases.map(\.rawValue))
        for (column, unit, cadence) in columns.dropFirst() {
            let style = try MetricStyleCatalog.style(for: #require(MetricID(rawValue: column)))
            #expect(unit == style.unit.rawValue, "\(column): the contract says \(unit), the catalog \(style.unit.rawValue)")
            #expect(cadence == style.cadence.rawValue, "\(column): the contract says \(cadence), the catalog \(style.cadence.rawValue)")
        }
    }

    @Test("The CSV the builder writes follows the contract: the header, one line per day, YYYY-MM-DD, empty cells, LF")
    func csvFollowsTheContract() throws {
        let documented = try Self.documentedColumns().map(\.column)
        for audience in ExportAudience.allCases {
            let inputs = WellnessExportTests.inputs(audience: audience)
            let text = ExportCSV.text(rows: WellnessExportBuilder.csvRows(inputs), metrics: WellnessExportBuilder.csvMetrics(inputs))
            #expect(text.hasSuffix("\n") && !text.contains("\r"))
            let lines = text.split(separator: "\n", omittingEmptySubsequences: false).dropLast()
            let header = try #require(lines.first).split(separator: ",").map(String.init)
            // The columns are the contract's, in its order, with body age left out when the export excludes it.
            #expect(header == documented.filter { $0 != MetricID.bodyAge.rawValue || audience != .doctor })
            #expect(lines.count == 1 + 70)
            for line in lines.dropFirst() {
                let cells = line.split(separator: ",", omittingEmptySubsequences: false)
                #expect(cells.count == header.count)
                #expect(Self.isDate(cells[0]), "\(cells[0])")
                for cell in cells.dropFirst() where !cell.isEmpty {
                    #expect(Self.isValue(cell), "\(cell)")
                }
            }
        }
    }

    /// `YYYY-MM-DD`.
    private static func isDate(_ cell: Substring) -> Bool {
        let parts = cell.split(separator: "-", omittingEmptySubsequences: false)
        return parts.map(\.count) == [4, 2, 2] && parts.allSatisfy { $0.allSatisfy(Self.isDigit) }
    }

    /// A number with at most four decimals and no trailing zero after the point, with an optional minus sign.
    private static func isValue(_ cell: Substring) -> Bool {
        let unsigned = cell.hasPrefix("-") ? cell.dropFirst() : cell
        let parts = unsigned.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count <= 2, let whole = parts.first, !whole.isEmpty, whole.allSatisfy(Self.isDigit) else { return false }
        guard parts.count == 2 else { return true }
        let fraction = parts[1]
        return (1...4).contains(fraction.count) && fraction.allSatisfy(Self.isDigit) && fraction.last != "0"
    }

    private static func isDigit(_ character: Character) -> Bool {
        character.isASCII && character.isNumber
    }

    @Test("The sample's CSV matches the CSV the builder's formatter writes for its rows")
    func sampleCSVIsTheFormattersOutput() {
        let rows = [
            ExportCSVRow(day: LocalDay(year: 2026, month: 10, day: 30), values: [.hrv: 51, .sleepingHeartRate: 57]),
            ExportCSVRow(day: LocalDay(year: 2026, month: 10, day: 31), values: [.hrv: 54, .sleepingHeartRate: 59]),
            ExportCSVRow(day: LocalDay(year: 2026, month: 11, day: 1), values: [.hrv: 49, .sleepingHeartRate: nil]),
        ]
        #expect(ExportCSV.text(rows: rows, metrics: [.sleepingHeartRate, .hrv]) == WellnessExportSamples.formatVersion1CSV)
    }
}

extension JSONValue {
    /// This object with its members changed by `edit` (test helper).
    fileprivate func editing(_ edit: ([JSONObject.Member]) throws -> [JSONObject.Member]) throws -> JSONValue {
        guard let object = objectValue else { throw JSONParseError(offset: 0, reason: "not an object") }
        return .object(JSONObject(members: try edit(object.members)))
    }
}

/// Wellness exports for the schema tests (TS-5).
enum WellnessExportSamples {
    /// The three members of `WellnessExportFile` (AppCore, Mac only), so the sample can be decoded here with the production
    /// decoder for the summaries; `ExportFormatContractTests` (Mac) checks the same sample through the real type.
    struct FileShape: Codable, Equatable {
        let formatVersion: Int
        let export: WellnessExport
        let csv: String
    }

    static func day(_ year: Int, _ month: Int, _ day: Int) -> LocalDay {
        LocalDay(year: year, month: month, day: day)
    }

    /// Every metric, source device, unit, trend kind, direction, episode kind, method note and audience at least once; months
    /// with and without a value; body age included and excluded.
    static func everyCase() -> [WellnessExport] {
        let metrics = MetricID.allCases
        let devices = SourceDevice.allCases
        var monthly: [MetricID: [MonthSummary]] = [:]
        var coverage: [MetricID: Double] = [:]
        for (index, metric) in metrics.enumerated() {
            monthly[metric] = [
                MonthSummary(
                    year: 2026, month: 9, median: Double(index) + 0.5, lowerQuartile: Double(index), upperQuartile: Double(index) + 1.25,
                    validDays: 30, sources: [devices[index % devices.count]]
                ),
                MonthSummary(year: 2026, month: 10, median: nil, lowerQuartile: nil, upperQuartile: nil, validDays: 0, sources: []),
            ]
            coverage[metric] = Double(index) / Double(metrics.count)
        }
        let trends = MetricUnit.allCases.enumerated().map { index, unit in
            TrendStatement(
                metric: metrics[index % metrics.count], kind: TrendKind.allCases[index % TrendKind.allCases.count],
                direction: ChangeVerdict.allCases[index % ChangeVerdict.allCases.count], change: Double(index) - 3,
                interval90: (Double(index) - 4.5)...(Double(index) - 1.5), unit: unit, weeks: index % 2 == 0 ? 8 : 52
            )
        }
        let episodes = EpisodeKind.allCases.enumerated().map { EpisodeSummary(kind: $1, count: $0 + 1, days: $0 + 2) }
        return ExportAudience.allCases.map { audience in
            WellnessExport(
                generatedAt: Date(timeIntervalSince1970: 1_793_664_000.5), days: day(2026, 9, 1)...day(2026, 10, 31), audience: audience,
                monthly: monthly, trends: trends, episodes: episodes, coverage: coverage,
                methodNotes: ReportCopy.exportNotes.map(\.key), excludesBodyAge: audience == .doctor
            )
        }
    }

    // MARK: - The committed format version 1 sample

    /// The CSV of `docs/schemas/examples/wellness-export.formatVersion-1.json`.
    static let formatVersion1CSV = "date,hrv,sleepingHeartRate\n2026-10-30,51,57\n2026-10-31,54,59\n2026-11-01,49,\n"

    /// What the sample's `export` member must decode to (written on 2 November 2026 from this value with `CanonicalJSON`): a
    /// doctor's export of three days across two months. Never regenerate it: it stands for the exports people already sent.
    static func formatVersion1Sample() -> WellnessExport {
        WellnessExport(
            generatedAt: Date(timeIntervalSince1970: 1_793_664_123.5), days: day(2026, 10, 30)...day(2026, 11, 1), audience: .doctor,
            monthly: [
                .hrv: [
                    MonthSummary(year: 2026, month: 10, median: 52.5, lowerQuartile: 51.75, upperQuartile: 53.25, validDays: 2, sources: [.appleWatch]),
                    MonthSummary(year: 2026, month: 11, median: 49, lowerQuartile: 49, upperQuartile: 49, validDays: 1, sources: [.appleWatch]),
                ],
                .sleepingHeartRate: [
                    MonthSummary(year: 2026, month: 10, median: 58, lowerQuartile: 57.5, upperQuartile: 58.5, validDays: 2, sources: [.appleWatch]),
                    MonthSummary(year: 2026, month: 11, median: nil, lowerQuartile: nil, upperQuartile: nil, validDays: 0, sources: []),
                ],
            ],
            trends: [
                TrendStatement(metric: .hrv, kind: .longTerm, direction: .lower, change: -6.5, interval90: -11.25...(-1.75), unit: .percent, weeks: 8),
            ],
            episodes: [EpisodeSummary(kind: .travel, count: 1, days: 2)],
            coverage: [.hrv: 1, .sleepingHeartRate: 2.0 / 3.0],
            methodNotes: [
                "export.disclaimer", "export.note.summaries", "export.note.noFilling", "export.note.devices", "export.note.hrvScale",
                "export.note.trends", "export.note.bodyAgeExcluded",
            ],
            excludesBodyAge: true
        )
    }
}
