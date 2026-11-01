import CoreData
import Foundation
import SwiftData
@testable import Storage

/// ST-2 groundwork (`docs/research/2026-11-01-backend-and-prediction-research.md`, "Decide the SwiftData array columns before
/// any user store exists"): fixture stores across toolchains.
///
/// A fixture is a small V4 store written by one toolchain (Xcode and SDK, and the OS runtime whose SwiftData maps the schema),
/// checkpointed into a single `default.store` (no `-wal`, no `-shm`), beside a JSON sidecar, `fixture.json`: who wrote it, the
/// store's metadata and version hashes, how that toolchain mapped the three array columns (`DailySettlement.contextLabels`,
/// `EngineStateRecord.mean`, `.covariance`) and what bytes it stored for them, and every value of every row, exactly.
/// `StoreFixtureTests` writes one on request and opens every committed one with the current toolchain: equal version hashes
/// are necessary, not sufficient, so it also decodes every value and compares it bit for bit.
/// How to make one: `Tests/StorageTests/Fixtures/README.md`.
enum StoreFixture {
    static let storeFileName = VitalsStoreLocation.storeFileName
    static let sidecarFileName = "fixture.json"
    /// The sidecar's format. A later format only adds fields; a reader refuses a sidecar newer than itself.
    static let formatVersion = 1
    /// Larger than this is not a small fixture (the seed below writes 13 rows).
    static let maximumStoreBytes = 1_048_576

    /// The committed fixtures: one directory each under `Tests/StorageTests/Fixtures/StoreFixtures/`.
    static let committedDirectory: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("Fixtures", isDirectory: true)
        .appendingPathComponent("StoreFixtures", isDirectory: true)

    /// The three columns SwiftData stores as arrays, the subject of ST-1.
    static let arrayColumns: [(entity: String, attribute: String)] = [
        (entity: "DailySettlement", attribute: "contextLabels"),
        (entity: "EngineStateRecord", attribute: "mean"),
        (entity: "EngineStateRecord", attribute: "covariance"),
    ]

    /// The directories under `committedDirectory`, by name (none yet: the directory itself may be missing).
    static func committedFixtures() -> [URL] {
        let names: [String] = (try? FileManager.default.contentsOfDirectory(atPath: committedDirectory.path)) ?? []
        var found: [URL] = []
        for name in names.sorted() where !name.hasPrefix(".") {
            let url = committedDirectory.appendingPathComponent(name, isDirectory: true)
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue {
                found.append(url)
            }
        }
        return found
    }

    /// A new, empty temporary directory (one per store: SwiftData 27 releases a store file a little after its container goes).
    static func temporaryDirectory(_ prefix: String) throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    // MARK: - Core Data's view of a store and of the current model

    /// The current schema's Core Data model, as SwiftData builds it (V4, the floor; a later schema points this at itself).
    static func currentModel() -> NSManagedObjectModel? {
        let made: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: VitalsSchema.V4.models)
        return made
    }

    /// The store's metadata, read by Core Data without opening the store. A plain connection stays open meanwhile: a WAL store
    /// whose last close removed `-wal` and `-shm` cannot be opened read-only (`InspectStoreLoader`), and the metadata read may
    /// use such a connection.
    static func metadata(of storeURL: URL) throws -> [String: Any] {
        let primer = try SQLiteStoreFile(storeURL)
        _ = try primer.integer("SELECT count(*) FROM sqlite_master")
        let metadata: [String: Any] = try NSPersistentStoreCoordinator.metadataForPersistentStore(
            type: .sqlite, at: storeURL, options: nil
        )
        withExtendedLifetime(primer) {}
        return metadata
    }

    /// Entity → the version hash a store recorded (`NSStoreModelVersionHashes`), base64.
    static func versionHashes(in metadata: [String: Any]) -> [String: String] {
        guard let hashes = metadata[NSStoreModelVersionHashesKey] as? [String: Data] else { return [:] }
        return hashes.mapValues { $0.base64EncodedString() }
    }

    /// The store's other metadata, as text (diagnostic: the framework version and identifiers that wrote it).
    static func otherMetadata(in metadata: [String: Any]) -> [String: String] {
        var described: [String: String] = [:]
        for (key, value) in metadata where key != NSStoreModelVersionHashesKey {
            let text = String(describing: value).replacingOccurrences(of: "\n", with: " ")
            described[key] = text.count > 200 ? String(text.prefix(200)) + "…" : text
        }
        return described
    }

    /// "Entity.column" → how `model` maps each array column: attribute type, value transformer and value class.
    static func arrayColumnModel(_ model: NSManagedObjectModel) -> [String: String] {
        var described: [String: String] = [:]
        for column in arrayColumns {
            let key = "\(column.entity).\(column.attribute)"
            guard let attribute = model.entitiesByName[column.entity]?.attributesByName[column.attribute] else {
                described[key] = "not in the model"
                continue
            }
            let transformer: String = attribute.valueTransformerName ?? "none"
            let valueClass: String = attribute.attributeValueClassName ?? "none"
            described[key] = "attributeType \(attribute.attributeType.rawValue) transformer \(transformer) class \(valueClass)"
        }
        return described
    }

    /// "Entity.column" → the bytes SQLite holds for each row's array column, in row order (`SQLiteStoreFile.describeBytes`):
    /// how the writing toolchain encoded them.
    static func arrayColumnBytes(of storeURL: URL) throws -> [String: [String]] {
        let file = try SQLiteStoreFile(storeURL)
        var described: [String: [String]] = [:]
        for column in arrayColumns {
            let key = "\(column.entity).\(column.attribute)"
            let table = "Z" + column.entity.uppercased()
            let wanted = "Z" + column.attribute.uppercased()
            let names: [String] = try file.columnNames(table)
            guard let name = names.first(where: { $0.uppercased() == wanted }) else {
                described[key] = ["no column \(wanted) in \(table) (columns: \(names.joined(separator: ", ")))"]
                continue
            }
            described[key] = try file.blobs(table: table, column: name).map { SQLiteStoreFile.describeBytes($0) }
        }
        return described
    }

    /// The SQLite library's version, through `connection`.
    static func sqliteVersion(_ connection: SQLiteStoreFile) -> String {
        let found: [[String?]] = (try? connection.rows("SELECT sqlite_version()")) ?? []
        return found.first.flatMap { row in row.first ?? nil } ?? "unknown"
    }
}

/// The result of writing or reading a fixture: lines to print, and the problems that fail the test.
struct StoreFixtureCheck {
    var lines: [String] = []
    var problems: [String] = []

    mutating func note(_ line: String) {
        lines.append(line)
    }

    mutating func fail(_ problem: String) {
        problems.append(problem)
        lines.append("PROBLEM: \(problem)")
    }

    mutating func merge(_ other: StoreFixtureCheck) {
        lines += other.lines
        problems += other.problems
    }
}

// MARK: - The sidecar

/// One row as a sidecar holds it: column name → `StoredValue` encoding.
typealias StoredRow = [String: [String]]

/// `fixture.json`.
struct StoreFixtureSidecar: Codable, Equatable {
    var formatVersion: Int
    /// The schema the store was written with ("4.0.0").
    var schemaVersion: String
    var toolchain: StoreFixtureToolchain
    /// Entity → the version hash the store recorded, base64.
    var storeVersionHashes: [String: String]
    /// The store's other metadata as text (not compared).
    var storeMetadata: [String: String]
    /// "Entity.column" → the writing toolchain's mapping of the array column (not compared).
    var arrayColumnModel: [String: String]
    /// "Entity.column" → the bytes stored for it, row by row (not compared).
    var arrayColumnBytes: [String: [String]]
    /// Entity → its rows.
    var rows: [String: [StoredRow]]
}

/// The toolchain that wrote or reads a fixture. Inside a test there is no `xcodebuild -version`: the label is what the person
/// running the generator passes in `LONGROAD_STORE_FIXTURE_TOOLCHAIN`; the rest is read at run time.
struct StoreFixtureToolchain: Codable, Equatable {
    /// Free text from `LONGROAD_STORE_FIXTURE_TOOLCHAIN` (for example the output of `xcodebuild -version`), or empty.
    var label: String
    /// `ProcessInfo.operatingSystemVersionString`: the OS whose SwiftData and Core Data ran.
    var operatingSystem: String
    /// The Swift compiler that built the test (`#if compiler`).
    var swiftCompiler: String
    /// The SwiftData and Core Data frameworks loaded at run time (bundle short version and build).
    var swiftData: String
    var coreData: String
    var sqlite: String

    static let labelVariable = "LONGROAD_STORE_FIXTURE_TOOLCHAIN"

    static func current(sqlite: String) -> StoreFixtureToolchain {
        StoreFixtureToolchain(
            label: ProcessInfo.processInfo.environment[labelVariable] ?? "",
            operatingSystem: ProcessInfo.processInfo.operatingSystemVersionString,
            swiftCompiler: swiftCompilerVersion,
            swiftData: frameworkVersion("com.apple.SwiftData"),
            coreData: frameworkVersion("com.apple.CoreData"),
            sqlite: sqlite
        )
    }

    var summary: String {
        let named = label.isEmpty ? "" : "\(label); "
        return "\(named)OS \(operatingSystem); Swift \(swiftCompiler); SwiftData \(swiftData); Core Data \(coreData); SQLite \(sqlite)"
    }

    /// A directory name for a fixture written here: the OS version and the Swift compiler, for example `macos-15.7.1-swift-6.2`.
    static var defaultFixtureName: String {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        let name = "macos-\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)-swift-\(swiftCompilerVersion)"
        return sanitized(name)
    }

    /// Letters, digits, `.`, `_`, `+` and `-`; anything else becomes `-`.
    static func sanitized(_ name: String) -> String {
        let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._+-")
        return String(name.map { allowed.contains($0) ? $0 : "-" })
    }

    static var swiftCompilerVersion: String {
        #if compiler(>=6.5)
        return "6.5+"
        #elseif compiler(>=6.4)
        return "6.4"
        #elseif compiler(>=6.3)
        return "6.3"
        #elseif compiler(>=6.2)
        return "6.2"
        #else
        return "6.1-"
        #endif
    }

    static func frameworkVersion(_ identifier: String) -> String {
        guard let bundle = Bundle(identifier: identifier) else { return "unknown" }
        let short: String = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build: String = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "\(short) (\(build))"
    }
}

/// How a sidecar writes one value, exact across toolchains: a type tag, then the value. Floating-point values and dates are bit
/// patterns (`0x` and 16 hex digits; a date is its `timeIntervalSinceReferenceDate`, as Core Data stores it), so equal means
/// bit for bit equal; data is base64; a nil optional is `["nil"]`.
enum StoredValue {
    static func string(_ value: String) -> [String] { ["String", value] }
    static func int(_ value: Int) -> [String] { ["Int", String(value)] }
    static func bool(_ value: Bool) -> [String] { ["Bool", value ? "true" : "false"] }
    static func double(_ value: Double) -> [String] { ["Double", hex(value.bitPattern)] }
    static func date(_ value: Date) -> [String] { ["Date", hex(value.timeIntervalSinceReferenceDate.bitPattern)] }
    static func data(_ value: Data) -> [String] { ["Data", value.base64EncodedString()] }
    static func strings(_ value: [String]) -> [String] { ["Array<String>"] + value }
    static func doubles(_ value: [Double]) -> [String] { ["Array<Double>"] + value.map { hex($0.bitPattern) } }
    static let null: [String] = ["nil"]

    static func hex(_ bits: UInt64) -> String {
        let digits = String(bits, radix: 16)
        return "0x" + String(repeating: "0", count: max(0, 16 - digits.count)) + digits
    }

    /// The value for a message: bit patterns are shown with the number or date they hold.
    static func describe(_ value: [String]?) -> String {
        guard let value, let tag = value.first else { return "nothing" }
        let rest = Array(value.dropFirst())
        let shown: [String]
        switch tag {
        case "Double", "Array<Double>":
            shown = rest.map { bits in "\(numberText(bits)) (\(bits))" }
        case "Date":
            shown = rest.map { bits in "\(dateText(bits)) (\(bits))" }
        default:
            shown = rest
        }
        return tag + " [" + shown.joined(separator: ", ") + "]"
    }

    private static func numberText(_ bits: String) -> String {
        guard let parsed = number(fromHex: bits) else { return "?" }
        return String(describing: parsed)
    }

    private static func dateText(_ bits: String) -> String {
        guard let seconds = number(fromHex: bits) else { return "?" }
        return String(describing: Date(timeIntervalSinceReferenceDate: seconds))
    }

    private static func number(fromHex text: String) -> Double? {
        guard text.hasPrefix("0x"), let bits = UInt64(text.dropFirst(2), radix: 16) else { return nil }
        return Double(bitPattern: bits)
    }
}

// MARK: - Rows as the sidecar holds them

/// Each V4 model's columns as `StoredRow`s, every column by name. `StoreFixtureReader` checks the column names against the
/// current model, so a column left out here fails the check instead of going uncompared.
enum StoredRows {
    /// The column whose value tells a fixture's rows apart, per entity.
    static let keyColumns: [String: String] = [
        "RawObservation": "externalID", "EngineStateRecord": "featureKey", "EventLogEntry": "kind",
        "DailySettlement": "cycleID", "JournalTag": "question", "SceneSnapshotRecord": "generatedAt",
        "FocusSessionRecord": "sessionID", "ExperimentUnitRecord": "unitID",
    ]

    static func of(_ model: RawObservation) -> StoredRow {
        var row: StoredRow = [:]
        row["kind"] = StoredValue.string(model.kind)
        row["externalID"] = StoredValue.string(model.externalID)
        row["payload"] = StoredValue.data(model.payload)
        row["observedAt"] = StoredValue.date(model.observedAt)
        row["fetchedAt"] = StoredValue.date(model.fetchedAt)
        row["sourceUpdatedAt"] = StoredValue.date(model.sourceUpdatedAt)
        return row
    }

    static func of(_ model: EngineStateRecord) -> StoredRow {
        var row: StoredRow = [:]
        row["featureKey"] = StoredValue.string(model.featureKey)
        row["engineVersion"] = StoredValue.string(model.engineVersion)
        row["mean"] = StoredValue.doubles(model.mean)
        row["covariance"] = StoredValue.doubles(model.covariance)
        row["degreesOfFreedom"] = StoredValue.double(model.degreesOfFreedom)
        row["scale"] = StoredValue.double(model.scale)
        row["updatedAt"] = StoredValue.date(model.updatedAt)
        row["payload"] = StoredValue.data(model.payload)
        return row
    }

    static func of(_ model: EventLogEntry) -> StoredRow {
        var row: StoredRow = [:]
        row["recordedAt"] = StoredValue.date(model.recordedAt)
        row["cycleID"] = StoredValue.string(model.cycleID)
        row["kind"] = StoredValue.string(model.kind)
        row["detail"] = StoredValue.data(model.detail)
        return row
    }

    static func of(_ model: DailySettlement) -> StoredRow {
        var row: StoredRow = [:]
        row["cycleID"] = StoredValue.string(model.cycleID)
        row["sleepID"] = StoredValue.string(model.sleepID)
        row["sourceUpdatedAt"] = StoredValue.date(model.sourceUpdatedAt)
        row["settledAt"] = StoredValue.date(model.settledAt)
        row["microlives"] = StoredValue.double(model.microlives)
        row["microlivesLower"] = StoredValue.double(model.microlivesLower)
        row["microlivesUpper"] = StoredValue.double(model.microlivesUpper)
        row["baselineAgeLower"] = StoredValue.double(model.baselineAgeLower)
        row["baselineAgeUpper"] = StoredValue.double(model.baselineAgeUpper)
        row["statusTier"] = StoredValue.int(model.statusTier)
        row["contextLabels"] = StoredValue.strings(model.contextLabels)
        row["headline"] = StoredValue.string(model.headline)
        row["advice"] = StoredValue.string(model.advice)
        row["dataQuality"] = StoredValue.string(model.dataQuality)
        row["isProvisional"] = StoredValue.bool(model.isProvisional)
        row["ageDelta"] = StoredValue.double(model.ageDelta)
        row["ageDisplayDelta"] = model.ageDisplayDelta.map { StoredValue.int($0) } ?? StoredValue.null
        row["ageIsCalibrating"] = StoredValue.bool(model.ageIsCalibrating)
        row["ageLine"] = StoredValue.string(model.ageLine)
        row["ageWeekIndex"] = StoredValue.int(model.ageWeekIndex)
        row["statusAdjustmentYears"] = StoredValue.double(model.statusAdjustmentYears)
        row["microlivesSleepComponent"] = StoredValue.double(model.microlivesSleepComponent)
        row["microlivesStepsComponent"] = StoredValue.double(model.microlivesStepsComponent)
        row["microlivesIsEvaluable"] = StoredValue.bool(model.microlivesIsEvaluable)
        row["ladderPayload"] = StoredValue.data(model.ladderPayload)
        row["hasSleepRecord"] = StoredValue.bool(model.hasSleepRecord)
        row["watchWornYesterday"] = StoredValue.bool(model.watchWornYesterday)
        row["ageEngineVersion"] = StoredValue.string(model.ageEngineVersion)
        return row
    }

    static func of(_ model: JournalTag) -> StoredRow {
        var row: StoredRow = [:]
        row["cycleStart"] = StoredValue.date(model.cycleStart)
        row["cycleEnd"] = StoredValue.date(model.cycleEnd)
        row["question"] = StoredValue.string(model.question)
        row["answeredYes"] = StoredValue.bool(model.answeredYes)
        row["notes"] = StoredValue.string(model.notes)
        return row
    }

    static func of(_ model: SceneSnapshotRecord) -> StoredRow {
        var row: StoredRow = [:]
        row["cycleID"] = StoredValue.string(model.cycleID)
        row["generatedAt"] = StoredValue.date(model.generatedAt)
        row["reason"] = StoredValue.string(model.reason)
        row["payload"] = StoredValue.data(model.payload)
        return row
    }

    static func of(_ model: FocusSessionRecord) -> StoredRow {
        var row: StoredRow = [:]
        row["sessionID"] = StoredValue.string(model.sessionID)
        row["kind"] = StoredValue.string(model.kind)
        row["start"] = StoredValue.date(model.start)
        row["end"] = model.end.map { StoredValue.date($0) } ?? StoredValue.null
        row["endReason"] = model.endReason.map { StoredValue.string($0) } ?? StoredValue.null
        row["statusTier"] = model.statusTier.map { StoredValue.int($0) } ?? StoredValue.null
        row["readingMinutes"] = StoredValue.int(model.readingMinutes)
        row["walkingMinutes"] = StoredValue.int(model.walkingMinutes)
        row["segmentsPayload"] = StoredValue.data(model.segmentsPayload)
        row["costPayload"] = model.costPayload.map { StoredValue.data($0) } ?? StoredValue.null
        row["selfRating"] = model.selfRating.map { StoredValue.int($0) } ?? StoredValue.null
        row["experimentArm"] = model.experimentArm.map { StoredValue.string($0) } ?? StoredValue.null
        row["hrCoverage"] = StoredValue.double(model.hrCoverage)
        return row
    }

    static func of(_ model: ExperimentUnitRecord) -> StoredRow {
        var row: StoredRow = [:]
        row["unitID"] = StoredValue.string(model.unitID)
        row["sessionID"] = StoredValue.string(model.sessionID)
        row["readingIndex"] = StoredValue.int(model.readingIndex)
        row["cycleID"] = StoredValue.string(model.cycleID)
        row["plannedStart"] = StoredValue.date(model.plannedStart)
        row["payload"] = StoredValue.data(model.payload)
        row["updatedAt"] = StoredValue.date(model.updatedAt)
        return row
    }

    /// Every row of the eight V4 tables in `context`, by entity name.
    static func all(in context: ModelContext) throws -> [String: [StoredRow]] {
        var rows: [String: [StoredRow]] = [:]
        rows["RawObservation"] = try context.fetch(FetchDescriptor<RawObservation>()).map { of($0) }
        rows["EngineStateRecord"] = try context.fetch(FetchDescriptor<EngineStateRecord>()).map { of($0) }
        rows["EventLogEntry"] = try context.fetch(FetchDescriptor<EventLogEntry>()).map { of($0) }
        rows["DailySettlement"] = try context.fetch(FetchDescriptor<DailySettlement>()).map { of($0) }
        rows["JournalTag"] = try context.fetch(FetchDescriptor<JournalTag>()).map { of($0) }
        rows["SceneSnapshotRecord"] = try context.fetch(FetchDescriptor<SceneSnapshotRecord>()).map { of($0) }
        rows["FocusSessionRecord"] = try context.fetch(FetchDescriptor<FocusSessionRecord>()).map { of($0) }
        rows["ExperimentUnitRecord"] = try context.fetch(FetchDescriptor<ExperimentUnitRecord>()).map { of($0) }
        return rows
    }

    /// One line per difference between the sidecar's rows and the store's ("Entity [key].column: expected …, found …").
    /// Rows are matched by `keyColumns`, so the order SwiftData returns them in does not matter.
    static func differences(expected: [String: [StoredRow]], actual: [String: [StoredRow]]) -> [String] {
        var found: [String] = []
        for entity in Set(expected.keys).union(actual.keys).sorted() {
            let wanted: [StoredRow] = expected[entity] ?? []
            let got: [StoredRow] = actual[entity] ?? []
            if wanted.count != got.count {
                found.append("\(entity): \(wanted.count) rows expected, \(got.count) found")
            }
            let keyColumn = keyColumns[entity] ?? ""
            let wantedByKey = keyed(wanted, by: keyColumn)
            let gotByKey = keyed(got, by: keyColumn)
            for key in Set(wantedByKey.keys).union(gotByKey.keys).sorted() {
                guard let expectedRow = wantedByKey[key] else {
                    found.append("\(entity) [\(key)]: a row the sidecar does not hold")
                    continue
                }
                guard let actualRow = gotByKey[key] else {
                    found.append("\(entity) [\(key)]: missing from the store")
                    continue
                }
                for column in Set(expectedRow.keys).union(actualRow.keys).sorted() where expectedRow[column] != actualRow[column] {
                    let wantedValue = StoredValue.describe(expectedRow[column])
                    let gotValue = StoredValue.describe(actualRow[column])
                    found.append("\(entity) [\(key)].\(column): expected \(wantedValue), found \(gotValue)")
                }
            }
        }
        return found
    }

    /// Rows by their key column's value; a repeated key gets its position appended, so no row is lost.
    private static func keyed(_ rows: [StoredRow], by column: String) -> [String: StoredRow] {
        var byKey: [String: StoredRow] = [:]
        for (index, row) in rows.enumerated() {
            var key: String = (row[column] ?? ["?"]).dropFirst().joined(separator: ",")
            if byKey[key] != nil {
                key += " #\(index)"
            }
            byKey[key] = row
        }
        return byKey
    }

    /// Problems when `rows` do not cover the current model exactly: an entity without rows, a model column a row lacks, or
    /// a column the model does not have.
    static func coverageProblems(_ rows: [String: [StoredRow]], model: NSManagedObjectModel) -> [String] {
        var problems: [String] = []
        let entities: [String: NSEntityDescription] = model.entitiesByName
        for name in entities.keys.sorted() {
            guard let entity = entities[name] else { continue }
            let columns = Set(entity.attributesByName.keys)
            let entityRows: [StoredRow] = rows[name] ?? []
            if entityRows.isEmpty {
                problems.append("\(name): the sidecar holds no row")
            }
            for row in entityRows {
                let held = Set(row.keys)
                if held != columns {
                    let missing = columns.subtracting(held).sorted().joined(separator: ", ")
                    let extra = held.subtracting(columns).sorted().joined(separator: ", ")
                    problems.append("\(name): columns not compared [\(missing)], columns not in the model [\(extra)]")
                    break
                }
            }
        }
        for name in Set(rows.keys).subtracting(entities.keys).sorted() {
            problems.append("\(name): in the sidecar, not in the model")
        }
        return problems
    }
}

// MARK: - The seed

/// The fixture's rows: 13 rows over the eight tables, every column off its default in at least one row, and the cases that
/// matter for ST-1. The array columns hold values with full 53-bit mantissas (π, 1/3), so a lossy encoding cannot pass, and
/// empty arrays (the snapshot row, as production writes it; a settlement with no labels). Optionals appear both set and nil.
/// Dates have fractional seconds.
enum StoreFixtureSeed {
    private static func date(_ seconds: Double) -> Date {
        Date(timeIntervalSinceReferenceDate: seconds)
    }

    static func observations() -> [RawObservation] {
        [
            RawObservation(
                kind: ObservationKind.appleNight.rawValue, externalID: "aw-2026-10-26",
                payload: Data(#"{"main":{"start":815000000.25},"rmssd":41.25}"#.utf8),
                observedAt: date(815_000_000.25), fetchedAt: date(815_030_000.5), sourceUpdatedAt: date(815_029_999.75)
            ),
            RawObservation(
                kind: ObservationKind.cycle.rawValue, externalID: "93845",
                payload: Data(#"{"cycle_id":93845,"strain":11.5}"#.utf8),
                observedAt: date(815_100_000.125), fetchedAt: date(815_100_500.375), sourceUpdatedAt: date(815_100_400.0625)
            ),
        ]
    }

    static func engineStates() -> [EngineStateRecord] {
        [
            EngineStateRecord(
                featureKey: EngineStateRecord.snapshotFeatureKey, engineVersion: "2.19.0",
                mean: [], covariance: [], degreesOfFreedom: 0, scale: 0,
                updatedAt: date(815_000_000.25), payload: Data(#"{"snapshot":true}"#.utf8)
            ),
            EngineStateRecord(
                featureKey: "lnRMSSD", engineVersion: "1.0.0",
                mean: [3.9, 4.1, Double.pi], covariance: [0.25, 1.0 / 3.0, 1.0 / 3.0, -2.5e-8],
                degreesOfFreedom: 12.5, scale: 0.0225,
                updatedAt: date(780_000_000.5), payload: Data([0x00, 0x01, 0xFE, 0xFF])
            ),
        ]
    }

    static func events() -> [EventLogEntry] {
        [
            EventLogEntry(recordedAt: date(815_030_000.5), cycleID: "93845", kind: "engineRun", detail: Data(#"{"tier":2}"#.utf8)),
            EventLogEntry(
                recordedAt: date(815_030_001.0), cycleID: "", kind: EventLogEntry.nightSourceSwitchKind,
                detail: Data(#"{"to":"appleWatch"}"#.utf8)
            ),
        ]
    }

    static func settlements() -> [DailySettlement] {
        [
            DailySettlement(
                cycleID: "93845", sleepID: "s1",
                sourceUpdatedAt: date(815_029_999.75), settledAt: date(815_030_000.5),
                microlives: 1.5, microlivesLower: 1.0 / 3.0, microlivesUpper: 2.5,
                baselineAgeLower: 35, baselineAgeUpper: 39,
                statusTier: 2, contextLabels: ["TRAVEL", "WEEKEND", "LUTEAL"],
                headline: "Steady", advice: "A walk after lunch",
                dataQuality: DataQuality.partial.rawValue, isProvisional: true,
                ageDelta: -3.2, ageDisplayDelta: -3, ageIsCalibrating: false,
                ageLine: "比实际 −3 岁 (32–36)", ageWeekIndex: 138,
                statusAdjustmentYears: -0.2, microlivesSleepComponent: 0.8,
                microlivesStepsComponent: 0.7, microlivesIsEvaluable: false,
                ladderPayload: Data(#"{"rungs":[0.5,1.5]}"#.utf8),
                hasSleepRecord: true, watchWornYesterday: true, ageEngineVersion: "3.6.0"
            ),
            DailySettlement(
                cycleID: "93846", sleepID: "s2",
                sourceUpdatedAt: date(815_116_399.5), settledAt: date(815_116_400.25),
                statusTier: 1, contextLabels: [],
                dataQuality: DataQuality.complete.rawValue
            ),
        ]
    }

    static func journalTags() -> [JournalTag] {
        [
            JournalTag(
                cycleStart: date(815_000_000.25), cycleEnd: date(815_086_400.25),
                question: "Have any alcoholic drinks?", answeredYes: true, notes: "n"
            ),
        ]
    }

    static func sceneSnapshots() -> [SceneSnapshotRecord] {
        [
            SceneSnapshotRecord(
                cycleID: "93845", generatedAt: date(815_030_002.5), reason: "settlement",
                payload: Data(#"{"scene":1}"#.utf8)
            ),
        ]
    }

    static func focusSessions() -> [FocusSessionRecord] {
        [
            FocusSessionRecord(
                sessionID: "session-1", kind: "reading", start: date(815_040_000.5),
                end: date(815_041_800.75), endReason: "user", statusTier: 2,
                readingMinutes: 40, walkingMinutes: 5, segmentsPayload: Data("[1,2]".utf8),
                costPayload: Data(#"{"cost":0.5}"#.utf8), selfRating: 4, experimentArm: "treatment", hrCoverage: 0.75
            ),
            FocusSessionRecord(
                sessionID: "session-2", kind: "exercise", start: date(815_050_000.0),
                end: nil, endReason: nil, statusTier: nil,
                readingMinutes: 25, walkingMinutes: 5, segmentsPayload: Data("[]".utf8),
                costPayload: nil, selfRating: nil, experimentArm: nil, hrCoverage: 0
            ),
        ]
    }

    static func experimentUnits() -> [ExperimentUnitRecord] {
        [
            ExperimentUnitRecord(
                unitID: "session-1#0", sessionID: "session-1", readingIndex: 0, cycleID: "93845",
                plannedStart: date(815_040_000.5), payload: Data(#"{"arm":"treatment"}"#.utf8),
                updatedAt: date(815_041_900.0)
            ),
        ]
    }

    /// Writes the rows through the production factory in one save and returns them as the sidecar holds them, taken from the
    /// objects written, not read back. The container is released on return (SwiftData has no explicit close).
    static func write(at storeURL: URL) throws -> [String: [StoredRow]] {
        let container = try VitalsSchema.container(at: storeURL)
        let context = ModelContext(container)
        let observations = Self.observations()
        let engineStates = Self.engineStates()
        let events = Self.events()
        let settlements = Self.settlements()
        let journalTags = Self.journalTags()
        let sceneSnapshots = Self.sceneSnapshots()
        let focusSessions = Self.focusSessions()
        let experimentUnits = Self.experimentUnits()
        for model in observations { context.insert(model) }
        for model in engineStates { context.insert(model) }
        for model in events { context.insert(model) }
        for model in settlements { context.insert(model) }
        for model in journalTags { context.insert(model) }
        for model in sceneSnapshots { context.insert(model) }
        for model in focusSessions { context.insert(model) }
        for model in experimentUnits { context.insert(model) }
        try context.save()

        var rows: [String: [StoredRow]] = [:]
        rows["RawObservation"] = observations.map { StoredRows.of($0) }
        rows["EngineStateRecord"] = engineStates.map { StoredRows.of($0) }
        rows["EventLogEntry"] = events.map { StoredRows.of($0) }
        rows["DailySettlement"] = settlements.map { StoredRows.of($0) }
        rows["JournalTag"] = journalTags.map { StoredRows.of($0) }
        rows["SceneSnapshotRecord"] = sceneSnapshots.map { StoredRows.of($0) }
        rows["FocusSessionRecord"] = focusSessions.map { StoredRows.of($0) }
        rows["ExperimentUnitRecord"] = experimentUnits.map { StoredRows.of($0) }
        return rows
    }
}

// MARK: - Writing and reading a fixture

enum StoreFixtureWriter {
    /// Writes the fixture `name` into `parent` (`parent/name/default.store` and `fixture.json`), then reads it back with
    /// `StoreFixtureReader`. A directory that already exists is never replaced: committed fixtures are kept for good.
    static func write(named name: String, into parent: URL) async throws -> StoreFixtureCheck {
        var check = StoreFixtureCheck()
        let fixtureDirectory = parent.appendingPathComponent(name, isDirectory: true)
        guard !FileManager.default.fileExists(atPath: fixtureDirectory.path) else {
            check.fail("\(fixtureDirectory.path) exists already, and a fixture is never replaced: choose another name")
            return check
        }
        let work = try StoreFixture.temporaryDirectory("StoreFixtureWriter")
        defer { try? FileManager.default.removeItem(at: work) }
        let storeURL = work.appendingPathComponent(StoreFixture.storeFileName)

        let rows = try StoreFixtureSeed.write(at: storeURL)
        guard try await SQLiteStoreFile.waitUntilQuiet(storeURL) else {
            check.fail("the new store stayed busy for 5 s after its container was released")
            return check
        }
        guard let model = StoreFixture.currentModel() else {
            check.fail("SwiftData built no Core Data model for the V4 schema")
            return check
        }
        let metadata = try StoreFixture.metadata(of: storeURL)
        let arrayBytes = try StoreFixture.arrayColumnBytes(of: storeURL)
        let sqlite = try StoreFixture.sqliteVersion(SQLiteStoreFile(storeURL))
        let version = VitalsSchema.schema.version
        let sidecar = StoreFixtureSidecar(
            formatVersion: StoreFixture.formatVersion,
            schemaVersion: "\(version.major).\(version.minor).\(version.patch)",
            toolchain: StoreFixtureToolchain.current(sqlite: sqlite),
            storeVersionHashes: StoreFixture.versionHashes(in: metadata),
            storeMetadata: StoreFixture.otherMetadata(in: metadata),
            arrayColumnModel: StoreFixture.arrayColumnModel(model),
            arrayColumnBytes: arrayBytes,
            rows: rows
        )

        // Once a checkpoint has emptied the log, the main file holds every row and nothing else writes: copy it alone.
        guard try await SQLiteStoreFile.waitUntilQuiet(storeURL) else {
            check.fail("the store's log could not be emptied before the copy")
            return check
        }
        try FileManager.default.createDirectory(at: fixtureDirectory, withIntermediateDirectories: true)
        let fixtureStore = fixtureDirectory.appendingPathComponent(StoreFixture.storeFileName)
        try FileManager.default.copyItem(at: storeURL, to: fixtureStore)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(sidecar).write(to: fixtureDirectory.appendingPathComponent(StoreFixture.sidecarFileName))

        let bytes: Int = (try? fixtureStore.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        let counts: String = rows.keys.sorted().map { "\($0) \(rows[$0]?.count ?? 0)" }.joined(separator: ", ")
        check.note("\(name): wrote \(fixtureStore.path) (\(bytes) bytes) and \(StoreFixture.sidecarFileName); rows: \(counts)")
        if bytes > StoreFixture.maximumStoreBytes {
            check.fail("\(name): the store is \(bytes) bytes, more than \(StoreFixture.maximumStoreBytes): not a small fixture")
        }
        check.merge(try StoreFixtureReader.check(fixtureAt: fixtureDirectory))
        return check
    }
}

enum StoreFixtureReader {
    /// Reads the fixture in `directory` with the current toolchain, on a copy in a new directory (the fixture is never
    /// changed): its integrity; its metadata, read without opening the store, against the current model
    /// (`isConfiguration(withName:compatibleWithStoreMetadata:)` and each entity's version hash); then the store opened through
    /// the production factory (`VitalsSchema.container(at:)`) and every value of every row compared with the sidecar, bit for
    /// bit. Every finding is a line; every mismatch is a problem.
    static func check(fixtureAt directory: URL) throws -> StoreFixtureCheck {
        var check = StoreFixtureCheck()
        let name = directory.lastPathComponent
        let source = directory.appendingPathComponent(StoreFixture.storeFileName)
        let sidecarURL = directory.appendingPathComponent(StoreFixture.sidecarFileName)
        let manager = FileManager.default
        guard manager.fileExists(atPath: source.path), manager.fileExists(atPath: sidecarURL.path) else {
            check.fail("\(name): a fixture directory holds \(StoreFixture.storeFileName) and \(StoreFixture.sidecarFileName)")
            return check
        }
        for suffix in ["-wal", "-shm"] where manager.fileExists(atPath: source.path + suffix) {
            check.fail("\(name): \(StoreFixture.storeFileName)\(suffix) beside the store; a fixture is one checkpointed file")
        }
        let sidecar = try JSONDecoder().decode(StoreFixtureSidecar.self, from: Data(contentsOf: sidecarURL))
        guard sidecar.formatVersion <= StoreFixture.formatVersion else {
            check.fail("\(name): sidecar format \(sidecar.formatVersion) is newer than this reader's \(StoreFixture.formatVersion)")
            return check
        }

        let work = try StoreFixture.temporaryDirectory("StoreFixtureReader")
        defer { try? manager.removeItem(at: work) }
        let copy = work.appendingPathComponent(StoreFixture.storeFileName)
        try manager.copyItem(at: source, to: copy)

        let integrity: String
        let sqlite: String
        do {
            let connection = try SQLiteStoreFile(copy)
            integrity = try connection.integrityCheck()
            sqlite = StoreFixture.sqliteVersion(connection)
        }
        check.note("\(name): schema \(sidecar.schemaVersion), written by \(sidecar.toolchain.summary)")
        check.note("\(name): read by \(StoreFixtureToolchain.current(sqlite: sqlite).summary)")
        if integrity != "ok" {
            check.fail("\(name): SQLite integrity check: \(integrity)")
        }

        guard let model = StoreFixture.currentModel() else {
            check.fail("SwiftData built no Core Data model for the current schema")
            return check
        }
        let currentArrays = StoreFixture.arrayColumnModel(model)
        for column in StoreFixture.arrayColumns {
            let key = "\(column.entity).\(column.attribute)"
            check.note("\(name): \(key): writer's model \(sidecar.arrayColumnModel[key] ?? "?"); this model \(currentArrays[key] ?? "?")")
            for (index, bytes) in (sidecar.arrayColumnBytes[key] ?? []).enumerated() {
                check.note("\(name): \(key) row \(index) as stored: \(bytes)")
            }
        }

        // 1. The metadata, without opening the store.
        let metadata: [String: Any]
        do {
            metadata = try StoreFixture.metadata(of: copy)
        } catch {
            check.fail("\(name): Core Data could not read the store's metadata: \(error)")
            return check
        }
        for (key, value) in StoreFixture.otherMetadata(in: metadata).sorted(by: { $0.key < $1.key }) {
            check.note("\(name): metadata \(key) = \(value)")
        }
        let compatible = model.isConfiguration(withName: nil, compatibleWithStoreMetadata: metadata)
        check.note("\(name): compatible with this toolchain's model: \(compatible)")
        if !compatible {
            check.fail("\(name): the current model is not compatible with the store's metadata (isConfiguration)")
        }
        let storeHashes = StoreFixture.versionHashes(in: metadata)
        let modelHashes: [String: String] = model.entityVersionHashesByName.mapValues { $0.base64EncodedString() }
        for entity in Set(storeHashes.keys).union(modelHashes.keys).sorted() {
            let stored = storeHashes[entity] ?? "none"
            let current = modelHashes[entity] ?? "none"
            if stored == current {
                check.note("\(name): \(entity) version hash \(stored), same as this model's")
            } else {
                check.fail("\(name): \(entity) version hash: the store has \(stored), this model \(current)")
            }
        }
        if storeHashes != sidecar.storeVersionHashes {
            check.fail("\(name): the store's version hashes differ from its sidecar's: the two files do not belong together")
        }

        // 2. Opened the app's way, every value compared bit for bit.
        for problem in StoredRows.coverageProblems(sidecar.rows, model: model) {
            check.fail("\(name): \(problem)")
        }
        do {
            let container = try VitalsSchema.container(at: copy)
            let context = ModelContext(container)
            let actual = try StoredRows.all(in: context)
            let differences = StoredRows.differences(expected: sidecar.rows, actual: actual)
            for difference in differences {
                check.fail("\(name): \(difference)")
            }
            if differences.isEmpty {
                let total = sidecar.rows.values.reduce(0) { $0 + $1.count }
                check.note("\(name): opened through VitalsSchema.container(at:); all \(total) rows decode bit for bit as the sidecar holds them")
            }
        } catch {
            check.fail("\(name): the production factory could not open it: \(error)")
        }
        return check
    }
}
