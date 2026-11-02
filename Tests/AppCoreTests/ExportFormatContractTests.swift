import AppCore
import Foundation
import Insights
import Storage
import Testing
import TestSupport
import VitalsCore

/// The formats AppCore owns against their contracts in docs/schemas/ (TS-5). **Mac only** (AppCore needs the Apple SDKs).
///
/// - The wellness export file (`WellnessExportFile`) against `wellness-export.schema.json`, and its envelope against
///   `backup-envelope.schema.json`; the committed sample through the real type. The summaries' every case and the sample's
///   exact value are checked on Linux too, by `WellnessExportSchemaTests` (InsightsTests).
/// - WHOOP's `journal_entries.csv` against `journal-entries-csv.md`: the column table and the example.
@Suite("Export schemas: the wellness export file and the journal CSV contract (Mac)")
struct ExportFormatContractTests {

    private static func export() -> WellnessExport {
        let october = LocalDay(year: 2026, month: 10, day: 1)
        return WellnessExport(
            generatedAt: Date(timeIntervalSince1970: 1_793_664_000.5), days: october...LocalDay(year: 2026, month: 10, day: 31),
            audience: .coach,
            monthly: [.steps: [MonthSummary(year: 2026, month: 10, median: 8_412, lowerQuartile: 6_000, upperQuartile: 10_250.5, validDays: 31, sources: [.appleWatch])]],
            trends: [], episodes: [EpisodeSummary(kind: .loadAlert, count: 2, days: 1)], coverage: [.steps: 1],
            methodNotes: [ReportCopy.exportDisclaimerKey, "export.note.summaries"], excludesBodyAge: false
        )
    }

    @Test("A wellness export file validates, and so does the envelope it travels in")
    func wellnessFileAndEnvelopeValidate() throws {
        let wellness = try ExportSchemaFiles.schema(ExportSchemaFiles.wellnessExport)
        let backup = try ExportSchemaFiles.schema(ExportSchemaFiles.backupEnvelope)
        let file = WellnessExportFile(export: Self.export(), csv: "date,steps\n2026-10-01,8412\n")
        let fileJSON = try JSONValue(parsing: CanonicalJSON.encode(file))
        #expect(try wellness.validate(fileJSON).isEmpty)
        #expect(fileJSON.objectValue?.keys == ["csv", "export", "formatVersion"], "the members WellnessExportSchemaTests.FileShape mirrors")

        let envelope = try file.envelope()
        #expect(envelope.engineVersion == WellnessExportFile.envelopeMarker && envelope.schemaVersion == VitalsSchema.schema.version.major)
        #expect(envelope.events.map(\.kind) == [WellnessExportFile.eventKind] && envelope.events.first?.cycleID == "")
        let envelopeFailures = try backup.validate(JSONValue(parsing: BackupArchiveJSON.encoder().encode(envelope)))
        #expect(envelopeFailures.isEmpty, "\(envelopeFailures)")
        let detail = try #require(envelope.events.first?.detail)
        #expect(try wellness.validate(JSONValue(parsing: detail)).isEmpty)
    }

    @Test("The schemas name the wellness file's constants: format version 1, the marker and the event kind")
    func wellnessConstantsMatchTheSchemas() throws {
        let wellness = try ExportSchemaFiles.schema(ExportSchemaFiles.wellnessExport)
        let backup = try ExportSchemaFiles.schema(ExportSchemaFiles.backupEnvelope)
        let version = try #require(wellness.resolve("#/properties/formatVersion")?.objectValue?["const"]?.numberValue)
        #expect(version.value == Double(WellnessExportFile.currentFormatVersion))
        let pattern = try #require(backup.resolve("#/properties/engineVersion")?.objectValue?["pattern"]?.stringValue)
        #expect(pattern.contains(WellnessExportFile.envelopeMarker))
        let kinds = try #require(backup.resolve("#/$defs/event/properties/kind")?.objectValue?["description"]?.stringValue)
        #expect(kinds.contains(WellnessExportFile.eventKind))
    }

    @Test("The committed wellness sample decodes through WellnessExportFile, and nothing is lost on the way in")
    func committedWellnessSampleDecodes() throws {
        let data = try ExportSchemaFiles.data(ExportSchemaFiles.Sample.wellnessFormatVersion1)
        let envelope = ExportEnvelope(
            schemaVersion: 5, engineVersion: WellnessExportFile.envelopeMarker, exportedAt: Date(timeIntervalSince1970: 1_793_664_123.5),
            observations: [], settlements: [],
            events: [ExportEnvelope.Event(recordedAt: Date(timeIntervalSince1970: 1_793_664_123.5), cycleID: "", kind: WellnessExportFile.eventKind, detail: data)],
            journalTags: []
        )
        let file = try #require(WellnessExportFile.decode(envelope))
        #expect(file.formatVersion == 1 && file.export.audience == .doctor && file.export.excludesBodyAge)
        #expect(try JSONValue(parsing: CanonicalJSON.encode(file)).isSchemaEqual(to: JSONValue(parsing: data)))
    }

    // MARK: - journal_entries.csv

    private static func journalContract() throws -> String {
        try String(decoding: ExportSchemaFiles.data("journal-entries-csv.md"), as: UTF8.self)
    }

    @Test("The journal CSV contract's column table is the parser's columns, with the parser's required set")
    func journalColumnsMatchTheParser() throws {
        let rows = try Self.journalContract().split(separator: "\n").compactMap { line -> (String, Bool)? in
            let cells = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            guard cells.count >= 4, cells[1].hasPrefix("`"), cells[1].hasSuffix("`") else { return nil }
            return (cells[1].trimmingCharacters(in: CharacterSet(charactersIn: "`")), cells[2].hasPrefix("yes"))
        }
        typealias Column = JournalEntriesCSV.Column
        #expect(rows.map(\.0) == [Column.cycleStart, Column.cycleEnd, Column.timezone, Column.question, Column.answeredYes, Column.notes])
        #expect(rows.filter(\.1).map(\.0) == Column.required)
    }

    @Test("The journal CSV contract's example parses as it says: two tags, one unmapped row")
    func journalExampleParses() throws {
        let text = try Self.journalContract()
        let start = try #require(text.range(of: "```csv\n"))
        let end = try #require(text.range(of: "```", range: start.upperBound..<text.endIndex))
        let parse = try JournalEntriesCSV.parse(String(text[start.upperBound..<end.lowerBound]))
        #expect(parse.tags.count == 2 && parse.skippedUnmapped == 1 && parse.skippedMalformed == 0)
        #expect(parse.tags.map(\.answeredYes) == [true, false])
        #expect(parse.tags.first?.notes == "two glasses, with dinner")
        // 23:10 at UTC+08:00 is 15:10 UTC.
        #expect(parse.tags.first?.cycleStart == Date(timeIntervalSince1970: 1_793_373_000))
    }
}
