import CoreData
import Foundation
import SwiftData
@testable import Storage

/// ST-2 groundwork (`docs/research/2026-11-01-backend-and-prediction-research.md`, "Decide the SwiftData array columns before
/// any user store exists"): fixture stores across toolchains.
///
/// A fixture is a small store written by one toolchain (Xcode and SDK, and the OS runtime whose SwiftData maps the schema),
/// checkpointed into a single `default.store` (no `-wal`, no `-shm`), beside a JSON sidecar, `fixture.json`: who wrote it, the
/// schema it was written with, the store's metadata and version hashes, how that toolchain mapped the three columns of ST-1
/// and what bytes it stored for them, and every value of every row, exactly. The fixtures committed before 1 November 2026 are
/// 4.0.0 stores, whose three columns are Swift arrays (`DailySettlement.contextLabels`, `EngineStateRecord.mean`,
/// `.covariance`); from 5.0.0 the writer writes stores at the current schema (5.0.0, then 6.0.0 from 9 November 2026, which
/// adds indexes only), whose three columns are the `Data` that replaced them (`contextLabelsPayload`, `meanPayload`,
/// `covariancePayload`). Rows are held under the 4.0.0 column names in all, so a 4.0.0 or 5.0.0 sidecar is compared directly
/// with the rows of the current store it migrates into.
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

    /// The 4.0.0 fixtures committed on 1 November 2026, which must stay (`StoreFixtureTests.v4FixturesAreKept`).
    static let keptV4Fixtures: [String] = ["xcode-26.3-macos-15.6", "xcode-27.1-macos-27.0.1"]

    /// The 5.0.0 fixtures committed on 1 November 2026, which must stay too (`StoreFixtureTests.v5FixturesAreKept`): since 6.0.0
    /// they are the real stores the `V5 → V6` stage is checked on.
    static let keptV5Fixtures: [String] = ["xcode-26.3-macos-15.6-schema5", "xcode-27.1-macos-27.0.1-schema5"]

    /// The three columns 4.0.0 stores as Swift arrays, the subject of ST-1.
    static let arrayColumns: [(entity: String, attribute: String)] = [
        (entity: "DailySettlement", attribute: "contextLabels"),
        (entity: "EngineStateRecord", attribute: "mean"),
        (entity: "EngineStateRecord", attribute: "covariance"),
    ]

    /// The three `Data` columns 5.0.0 stores instead, in the same order: each replaces the array column at its index.
    static let dataColumns: [(entity: String, attribute: String)] = [
        (entity: "DailySettlement", attribute: "contextLabelsPayload"),
        (entity: "EngineStateRecord", attribute: "meanPayload"),
        (entity: "EngineStateRecord", attribute: "covariancePayload"),
    ]

    /// `version` as a sidecar writes it ("5.0.0").
    static func text(_ version: Schema.Version) -> String {
        "\(version.major).\(version.minor).\(version.patch)"
    }

    /// The schema the writer writes and the reader migrates every fixture into: the current one.
    static var currentSchemaVersion: String { text(VitalsSchema.schema.version) }

    /// The models of a schema a fixture can hold: the frozen 4.0.0 and 5.0.0, and the current 6.0.0. (4.1.0 is a migration step,
    /// never a store's resting state, and no fixture is written with it.) A later schema adds its line here.
    static func models(forSchemaVersion version: String) -> [any PersistentModel.Type]? {
        switch version {
        case "4.0.0": VitalsSchema.V4.models
        case "5.0.0": VitalsSchema.V5.models
        case "6.0.0": VitalsSchema.V6.models
        default: nil
        }
    }

    /// The Core Data model SwiftData builds for that schema, on this toolchain.
    static func model(forSchemaVersion version: String) -> NSManagedObjectModel? {
        guard let models = models(forSchemaVersion: version) else { return nil }
        let made: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: models)
        return made
    }

    /// The three ST-1 columns of that schema: arrays in 4.0.0, `Data` from 5.0.0.
    static func storedColumns(forSchemaVersion version: String) -> [(entity: String, attribute: String)] {
        version == "4.0.0" ? arrayColumns : dataColumns
    }

    /// The directory name of a fixture written with the current schema: the toolchain's name, then `-schema` and the schema's
    /// major from 5 on (`xcode-27.1-macos-27.0.1-schema5`), so it never collides with the 4.0.0 fixture of the same toolchain
    /// (whose names carry no suffix) and the log extraction can never overwrite one.
    static func directoryName(_ name: String) -> String {
        let major = VitalsSchema.schema.version.major
        guard major >= 5 else { return name }
        let suffix = "-schema\(major)"
        return name.hasSuffix(suffix) ? name : name + suffix
    }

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

    // MARK: - Core Data's view of a store and of a model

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

    /// "Entity.column" → how `model` maps each of `columns`: attribute type, value transformer and value class.
    static func columnModel(_ model: NSManagedObjectModel, columns: [(entity: String, attribute: String)]) -> [String: String] {
        var described: [String: String] = [:]
        for column in columns {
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

    /// "Entity.column" → the bytes SQLite holds for each row's column, for each of `columns`, in row order
    /// (`SQLiteStoreFile.describeBytes`): how the writing toolchain encoded them.
    static func columnBytes(of storeURL: URL, columns: [(entity: String, attribute: String)]) throws -> [String: [String]] {
        let file = try SQLiteStoreFile(storeURL)
        var described: [String: [String]] = [:]
        for column in columns {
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

    // MARK: - The Data columns of a 5.0.0 store, read with SQLite

    /// How each `Data` column is checked: its table, the column that tells the rows apart, the 4.0.0 column it replaces, and
    /// the bytes `ArrayColumnCoding` writes for a row's value as the sidecar holds it (nil = the sidecar's value is not an array).
    private struct DataColumnCheck: Sendable {
        let entity: String
        let keyColumn: String
        let arrayColumn: String
        let dataColumn: String
        let encode: @Sendable ([String]?) -> Data?
    }

    private static let dataColumnChecks: [DataColumnCheck] = [
        DataColumnCheck(
            entity: "DailySettlement", keyColumn: "cycleID", arrayColumn: "contextLabels", dataColumn: "contextLabelsPayload",
            encode: { value in StoredValue.strings(in: value).map { ArrayColumnCoding.data(fromStrings: $0) } }
        ),
        DataColumnCheck(
            entity: "EngineStateRecord", keyColumn: "featureKey", arrayColumn: "mean", dataColumn: "meanPayload",
            encode: { value in StoredValue.doubles(in: value).map { ArrayColumnCoding.data(fromDoubles: $0) } }
        ),
        DataColumnCheck(
            entity: "EngineStateRecord", keyColumn: "featureKey", arrayColumn: "covariance", dataColumn: "covariancePayload",
            encode: { value in StoredValue.doubles(in: value).map { ArrayColumnCoding.data(fromDoubles: $0) } }
        ),
    ]

    /// Problems when the 5.0.0 store at `storeURL` does not hold, row by row, exactly the bytes `ArrayColumnCoding` writes for
    /// the array values of `expected` (a sidecar's rows, under the 4.0.0 column names). Read with SQLite, not SwiftData, so it
    /// shows what is on disk. Rows are matched by their key column (`cycleID`, `featureKey`); an empty value may be stored as a
    /// zero-length blob or as NULL, and both read back as empty. A 4.0.0 array column that Core Data's migration left in the
    /// SQLite table is reported in `notes`, not as a problem: no model has it any more (`SchemaV5Tests`), so nothing reads it.
    static func dataColumnProblems(storeURL: URL, expected: [String: [StoredRow]]) throws -> [String] {
        try dataColumnFindings(storeURL: storeURL, expected: expected).problems
    }

    /// `dataColumnProblems`, with the notes.
    static func dataColumnFindings(
        storeURL: URL, expected: [String: [StoredRow]]
    ) throws -> (problems: [String], notes: [String]) {
        let file = try SQLiteStoreFile(storeURL)
        var problems: [String] = []
        var notes: [String] = []
        for check in dataColumnChecks {
            let table = "Z" + check.entity.uppercased()
            let names: [String] = try file.columnNames(table)
            func column(_ attribute: String) -> String? {
                names.first { $0.uppercased() == "Z" + attribute.uppercased() }
            }
            if let old = column(check.arrayColumn) {
                notes.append("\(table) still has the 4.0.0 column \(old) on disk (in no model, so never read)")
            } else {
                notes.append("\(table) has no 4.0.0 column \("Z" + check.arrayColumn.uppercased()) on disk")
            }
            guard let dataColumn = column(check.dataColumn), let keyColumn = column(check.keyColumn) else {
                problems.append("\(table) has no column for \(check.dataColumn) or \(check.keyColumn) (columns: \(names.joined(separator: ", ")))")
                continue
            }
            var stored: [String: [Data?]] = [:]
            for row in try file.keyedBlobs(table: table, keyColumn: keyColumn, column: dataColumn) {
                stored[row.key ?? "NULL", default: []].append(row.bytes)
            }
            for row in expected[check.entity] ?? [] {
                let key: String = (row[check.keyColumn] ?? []).dropFirst().joined(separator: ",")
                let label = "\(check.entity) [\(key)].\(check.dataColumn)"
                guard let wanted = check.encode(row[check.arrayColumn]) else {
                    problems.append("\(label): the sidecar's \(check.arrayColumn) is not an array: \(StoredValue.describe(row[check.arrayColumn]))")
                    continue
                }
                guard var candidates = stored[key], !candidates.isEmpty else {
                    problems.append("\(label): no row with this key in \(table)")
                    continue
                }
                let found: Data? = candidates.removeFirst()
                stored[key] = candidates
                let matches = found == wanted || (found == nil && wanted.isEmpty)
                if !matches {
                    problems.append(
                        "\(label): expected \(SQLiteStoreFile.describeBytes(wanted, limit: 48)), found \(SQLiteStoreFile.describeBytes(found, limit: 48))"
                    )
                }
            }
        }
        return (problems: problems, notes: notes)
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
    /// The schema the store was written with ("4.0.0", "5.0.0").
    var schemaVersion: String
    var toolchain: StoreFixtureToolchain
    /// Entity → the version hash the store recorded, base64.
    var storeVersionHashes: [String: String]
    /// The store's other metadata as text (not compared).
    var storeMetadata: [String: String]
    /// "Entity.column" → the writing toolchain's mapping of the three ST-1 columns (not compared): the array columns in a
    /// 4.0.0 fixture, the `Data` columns that replaced them in a 5.0.0 one (`StoreFixture.storedColumns`).
    var arrayColumnModel: [String: String]
    /// "Entity.column" → the bytes stored for those columns, row by row (not compared; the reader checks a 5.0.0 store's
    /// `Data` columns in full, `StoreFixture.dataColumnProblems`).
    var arrayColumnBytes: [String: [String]]
    /// Entity → its rows, under the 4.0.0 column names (`StoredRows`).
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

    /// The strings an `Array<String>` value holds; nil for any other value.
    static func strings(in value: [String]?) -> [String]? {
        guard let value, value.first == "Array<String>" else { return nil }
        return Array(value.dropFirst())
    }

    /// The doubles an `Array<Double>` value holds, bit for bit; nil for any other value or a malformed bit pattern.
    static func doubles(in value: [String]?) -> [Double]? {
        guard let value, value.first == "Array<Double>" else { return nil }
        var doubles: [Double] = []
        for bits in value.dropFirst() {
            guard let parsed = number(fromHex: bits) else { return nil }
            doubles.append(parsed)
        }
        return doubles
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

// MARK: - The two models whose layout changed in 5.0.0, as one shape

/// A settlement's 28 columns under their 4.0.0 names, as the frozen 4.0.0 class (`VitalsSchema.V3.DailySettlement`), the
/// 4.1.0 bridge class and the 5.0.0 class all expose them; in 5.0.0, `contextLabels` is the typed accessor of
/// `contextLabelsPayload`. One seed and one row mapping serve the three.
protocol SettlementColumns: AnyObject {
    var cycleID: String { get set }
    var sleepID: String { get set }
    var sourceUpdatedAt: Date { get set }
    var settledAt: Date { get set }
    var microlives: Double { get set }
    var microlivesLower: Double { get set }
    var microlivesUpper: Double { get set }
    var baselineAgeLower: Double { get set }
    var baselineAgeUpper: Double { get set }
    var statusTier: Int { get set }
    var contextLabels: [String] { get set }
    var headline: String { get set }
    var advice: String { get set }
    var dataQuality: String { get set }
    var isProvisional: Bool { get set }
    var ageDelta: Double { get set }
    var ageDisplayDelta: Int? { get set }
    var ageIsCalibrating: Bool { get set }
    var ageLine: String { get set }
    var ageWeekIndex: Int { get set }
    var statusAdjustmentYears: Double { get set }
    var microlivesSleepComponent: Double { get set }
    var microlivesStepsComponent: Double { get set }
    var microlivesIsEvaluable: Bool { get set }
    var ladderPayload: Data { get set }
    var hasSleepRecord: Bool { get set }
    var watchWornYesterday: Bool { get set }
    var ageEngineVersion: String { get set }
}

/// An engine-state row's 8 columns under their 4.0.0 names, as the 4.0.0, 4.1.0 and 5.0.0 classes expose them (in 5.0.0,
/// `mean` and `covariance` are the typed accessors of `meanPayload` and `covariancePayload`).
protocol EngineStateColumns: AnyObject {
    var featureKey: String { get set }
    var engineVersion: String { get set }
    var mean: [Double] { get set }
    var covariance: [Double] { get set }
    var degreesOfFreedom: Double { get set }
    var scale: Double { get set }
    var updatedAt: Date { get set }
    var payload: Data { get set }
}

/// A raw observation's 6 columns, as the frozen 4.0.0–5.0.0 class (`RawObservation`) and the 6.0.0 class
/// (`VitalsSchema.V6.RawObservation`, with indexes) expose them.
protocol ObservationColumns: AnyObject {
    var kind: String { get set }
    var externalID: String { get set }
    var payload: Data { get set }
    var observedAt: Date { get set }
    var fetchedAt: Date { get set }
    var sourceUpdatedAt: Date { get set }
}

/// An event's 4 columns, as the frozen 4.0.0–5.0.0 class (`EventLogEntry`) and the 6.0.0 class (`VitalsSchema.V6.EventLogEntry`,
/// with indexes) expose them.
protocol EventColumns: AnyObject {
    var recordedAt: Date { get set }
    var cycleID: String { get set }
    var kind: String { get set }
    var detail: Data { get set }
}

extension VitalsSchema.V3.DailySettlement: SettlementColumns {}
extension VitalsSchema.V4_1.DailySettlement: SettlementColumns {}
extension VitalsSchema.V5.DailySettlement: SettlementColumns {}
extension VitalsSchema.V2.EngineStateRecord: EngineStateColumns {}
extension VitalsSchema.V4_1.EngineStateRecord: EngineStateColumns {}
extension VitalsSchema.V5.EngineStateRecord: EngineStateColumns {}
extension RawObservation: ObservationColumns {}
extension VitalsSchema.V6.RawObservation: ObservationColumns {}
extension EventLogEntry: EventColumns {}
extension VitalsSchema.V6.EventLogEntry: EventColumns {}

// MARK: - Rows as the sidecar holds them

/// Each model's columns as `StoredRow`s, every column by its 4.0.0 name, in every schema: a 5.0.0 `Data` column is held as
/// the value its accessor decodes (`contextLabelsPayload` as `contextLabels`, an `Array<String>`), so a 4.0.0 sidecar and the
/// 5.0.0 store it migrates into compare directly. `StoreFixtureReader` checks the column names against the fixture's model
/// (`logicalColumn`), so a column left out here fails the check instead of going uncompared.
enum StoredRows {
    /// A 5.0.0 `Data` column → the 4.0.0 column it replaced, under whose name rows hold its value.
    static let logicalColumns: [String: String] = [
        "DailySettlement.contextLabelsPayload": "contextLabels",
        "EngineStateRecord.meanPayload": "mean",
        "EngineStateRecord.covariancePayload": "covariance",
    ]

    /// The name under which a row holds `attribute` of `entity`.
    static func logicalColumn(entity: String, attribute: String) -> String {
        logicalColumns["\(entity).\(attribute)"] ?? attribute
    }

    /// The column whose value tells a fixture's rows apart, per entity.
    static let keyColumns: [String: String] = [
        "RawObservation": "externalID", "EngineStateRecord": "featureKey", "EventLogEntry": "kind",
        "DailySettlement": "cycleID", "JournalTag": "question", "SceneSnapshotRecord": "generatedAt",
        "FocusSessionRecord": "sessionID", "ExperimentUnitRecord": "unitID",
    ]

    static func of<Row: ObservationColumns>(_ model: Row) -> StoredRow {
        var row: StoredRow = [:]
        row["kind"] = StoredValue.string(model.kind)
        row["externalID"] = StoredValue.string(model.externalID)
        row["payload"] = StoredValue.data(model.payload)
        row["observedAt"] = StoredValue.date(model.observedAt)
        row["fetchedAt"] = StoredValue.date(model.fetchedAt)
        row["sourceUpdatedAt"] = StoredValue.date(model.sourceUpdatedAt)
        return row
    }

    static func of<Row: EngineStateColumns>(_ model: Row) -> StoredRow {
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

    static func of<Row: EventColumns>(_ model: Row) -> StoredRow {
        var row: StoredRow = [:]
        row["recordedAt"] = StoredValue.date(model.recordedAt)
        row["cycleID"] = StoredValue.string(model.cycleID)
        row["kind"] = StoredValue.string(model.kind)
        row["detail"] = StoredValue.data(model.detail)
        return row
    }

    static func of<Row: SettlementColumns>(_ model: Row) -> StoredRow {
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

    /// Every row of the eight tables in `context`, a context on the current schema, by entity name.
    static func all(in context: ModelContext) throws -> [String: [StoredRow]] {
        var rows: [String: [StoredRow]] = [:]
        rows["RawObservation"] = try context.fetch(FetchDescriptor<RawObservationRecord>()).map { of($0) }
        rows["EngineStateRecord"] = try context.fetch(FetchDescriptor<EngineStateRecord>()).map { of($0) }
        rows["EventLogEntry"] = try context.fetch(FetchDescriptor<EventLogRecord>()).map { of($0) }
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

    /// Problems when `rows` do not cover `model` exactly: an entity without rows, a model column a row lacks, or a column the
    /// model does not have (a 5.0.0 `Data` column counts under its 4.0.0 name, `logicalColumn`).
    static func coverageProblems(_ rows: [String: [StoredRow]], model: NSManagedObjectModel) -> [String] {
        var problems: [String] = []
        let entities: [String: NSEntityDescription] = model.entitiesByName
        for name in entities.keys.sorted() {
            guard let entity = entities[name] else { continue }
            let columns = Set(entity.attributesByName.keys.map { logicalColumn(entity: name, attribute: $0) })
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

    /// The raw observations, as instances of the class `make` creates (the frozen 4.0.0–5.0.0 class or the 6.0.0 one; call it
    /// only once a container whose schema holds that class exists).
    static func observations<Row: ObservationColumns>(_ make: () -> Row) -> [Row] {
        let night = make()
        night.kind = ObservationKind.appleNight.rawValue
        night.externalID = "aw-2026-10-26"
        night.payload = Data(#"{"main":{"start":815000000.25},"rmssd":41.25}"#.utf8)
        night.observedAt = date(815_000_000.25)
        night.fetchedAt = date(815_030_000.5)
        night.sourceUpdatedAt = date(815_029_999.75)

        let cycle = make()
        cycle.kind = ObservationKind.cycle.rawValue
        cycle.externalID = "93845"
        cycle.payload = Data(#"{"cycle_id":93845,"strain":11.5}"#.utf8)
        cycle.observedAt = date(815_100_000.125)
        cycle.fetchedAt = date(815_100_500.375)
        cycle.sourceUpdatedAt = date(815_100_400.0625)
        return [night, cycle]
    }

    /// The engine-state rows, as instances of the class `make` creates (4.0.0, 4.1.0 or 5.0.0; call it only once a container
    /// whose schema holds that class exists).
    static func engineStates<Row: EngineStateColumns>(_ make: () -> Row) -> [Row] {
        let snapshot = make()
        snapshot.featureKey = EngineStateRecord.snapshotFeatureKey
        snapshot.engineVersion = "2.19.0"
        snapshot.mean = []
        snapshot.covariance = []
        snapshot.degreesOfFreedom = 0
        snapshot.scale = 0
        snapshot.updatedAt = date(815_000_000.25)
        snapshot.payload = Data(#"{"snapshot":true}"#.utf8)

        let legacy = make()
        legacy.featureKey = "lnRMSSD"
        legacy.engineVersion = "1.0.0"
        legacy.mean = [3.9, 4.1, Double.pi]
        legacy.covariance = [0.25, 1.0 / 3.0, 1.0 / 3.0, -2.5e-8]
        legacy.degreesOfFreedom = 12.5
        legacy.scale = 0.0225
        legacy.updatedAt = date(780_000_000.5)
        legacy.payload = Data([0x00, 0x01, 0xFE, 0xFF])
        return [snapshot, legacy]
    }

    /// The events, as instances of the class `make` creates (the frozen 4.0.0–5.0.0 class or the 6.0.0 one; call it only once a
    /// container whose schema holds that class exists).
    static func events<Row: EventColumns>(_ make: () -> Row) -> [Row] {
        let run = make()
        run.recordedAt = date(815_030_000.5)
        run.cycleID = "93845"
        run.kind = "engineRun"
        run.detail = Data(#"{"tier":2}"#.utf8)

        let change = make()
        change.recordedAt = date(815_030_001.0)
        change.cycleID = ""
        change.kind = EventLogEntry.nightSourceSwitchKind
        change.detail = Data(#"{"to":"appleWatch"}"#.utf8)
        return [run, change]
    }

    /// The settlement rows, as instances of the class `make` creates (4.0.0, 4.1.0 or 5.0.0; call it only once a container
    /// whose schema holds that class exists). The second row keeps every column `make` left at its default, except those set.
    static func settlements<Row: SettlementColumns>(_ make: () -> Row) -> [Row] {
        let full = make()
        full.cycleID = "93845"
        full.sleepID = "s1"
        full.sourceUpdatedAt = date(815_029_999.75)
        full.settledAt = date(815_030_000.5)
        full.microlives = 1.5
        full.microlivesLower = 1.0 / 3.0
        full.microlivesUpper = 2.5
        full.baselineAgeLower = 35
        full.baselineAgeUpper = 39
        full.statusTier = 2
        full.contextLabels = ["TRAVEL", "WEEKEND", "LUTEAL"]
        full.headline = "Steady"
        full.advice = "A walk after lunch"
        full.dataQuality = DataQuality.partial.rawValue
        full.isProvisional = true
        full.ageDelta = -3.2
        full.ageDisplayDelta = -3
        full.ageIsCalibrating = false
        full.ageLine = "比实际 −3 岁 (32–36)"
        full.ageWeekIndex = 138
        full.statusAdjustmentYears = -0.2
        full.microlivesSleepComponent = 0.8
        full.microlivesStepsComponent = 0.7
        full.microlivesIsEvaluable = false
        full.ladderPayload = Data(#"{"rungs":[0.5,1.5]}"#.utf8)
        full.hasSleepRecord = true
        full.watchWornYesterday = true
        full.ageEngineVersion = "3.6.0"

        let sparse = make()
        sparse.cycleID = "93846"
        sparse.sleepID = "s2"
        sparse.sourceUpdatedAt = date(815_116_399.5)
        sparse.settledAt = date(815_116_400.25)
        sparse.statusTier = 1
        sparse.contextLabels = []
        sparse.dataQuality = DataQuality.complete.rawValue
        return [full, sparse]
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

    /// Writes the rows as a store at the current schema (6.0.0) through the production factory (`VitalsSchema.container(at:)`)
    /// in one save and returns them as the sidecar holds them, taken from the objects written, not read back. The container is
    /// released on return (SwiftData has no explicit close).
    static func write(at storeURL: URL) throws -> [String: [StoredRow]] {
        let container = try VitalsSchema.container(at: storeURL)
        let context = ModelContext(container)
        let rows = insert(
            observations: Self.observations { VitalsSchema.V6.RawObservation() },
            engineStates: Self.engineStates { VitalsSchema.V5.EngineStateRecord() },
            events: Self.events { VitalsSchema.V6.EventLogEntry() },
            settlements: Self.settlements { VitalsSchema.V5.DailySettlement() },
            into: context
        )
        try context.save()
        return rows
    }

    /// Writes the same rows as a 5.0.0 store, the way a build before 6.0.0 wrote them: with the bare V5 schema, no migration
    /// plan and no schema marker, the two classes that 6.0.0 indexes as their frozen 4.0.0–5.0.0 copies (the top-level
    /// `RawObservation` and `EventLogEntry`). Returns them as the sidecar holds them.
    static func writeV5(at storeURL: URL) throws -> [String: [StoredRow]] {
        let schema = Schema(versionedSchema: VitalsSchema.V5.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        let rows = insert(
            observations: Self.observations { RawObservation() },
            engineStates: Self.engineStates { VitalsSchema.V5.EngineStateRecord() },
            events: Self.events { EventLogEntry() },
            settlements: Self.settlements { VitalsSchema.V5.DailySettlement() },
            into: context
        )
        try context.save()
        return rows
    }

    /// Writes the same rows as a 4.0.0 store, the way a build before 5.0.0 wrote them: with the bare V4 schema, no migration
    /// plan and no schema marker, every class as its frozen 4.0.0 copy (`VitalsSchema.V3.DailySettlement`,
    /// `VitalsSchema.V2.EngineStateRecord`, the top-level `RawObservation` and `EventLogEntry`). Returns them as the sidecar
    /// holds them.
    static func writeV4(at storeURL: URL) throws -> [String: [StoredRow]] {
        let schema = Schema(versionedSchema: VitalsSchema.V4.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        let rows = insert(
            observations: Self.observations { RawObservation() },
            engineStates: Self.engineStates { VitalsSchema.V2.EngineStateRecord() },
            events: Self.events { EventLogEntry() },
            settlements: Self.settlements { VitalsSchema.V3.DailySettlement() },
            into: context
        )
        try context.save()
        return rows
    }

    /// What the 4.1.0 bridge's `Data` columns hold in a store a migration left at 4.1.0.
    enum BridgeState: String, CaseIterable, Sendable {
        /// Empty, as step 1 (`V4 → V4_1`, lightweight) leaves them: the process died before step 2 began.
        case afterAddingColumns
        /// The arrays' bytes, as step 2's `willMigrate` saves them: the process died before the arrays were dropped.
        case afterCopying
        /// Bytes that are not the arrays' (no step writes them): the arrays, the source while they exist, must win.
        case staleBytes
    }

    /// Writes the same rows as a store left at 4.1.0 in `state`, with the bare bridge schema and no migration plan. Returns
    /// them as the sidecar holds them, with the arrays' values: what the store must hold once it reaches 5.0.0.
    static func writeBridge(at storeURL: URL, state: BridgeState) throws -> [String: [StoredRow]] {
        let schema = Schema(versionedSchema: VitalsSchema.V4_1.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        let settlements = Self.settlements { VitalsSchema.V4_1.DailySettlement() }
        let engineStates = Self.engineStates { VitalsSchema.V4_1.EngineStateRecord() }
        for row in settlements {
            switch state {
            case .afterAddingColumns: row.contextLabelsPayload = Data()
            case .afterCopying: row.contextLabelsPayload = ArrayColumnCoding.data(fromStrings: row.contextLabels)
            case .staleBytes: row.contextLabelsPayload = ArrayColumnCoding.data(fromStrings: ["STALE"])
            }
        }
        for row in engineStates {
            switch state {
            case .afterAddingColumns:
                row.meanPayload = Data()
                row.covariancePayload = Data()
            case .afterCopying:
                row.meanPayload = ArrayColumnCoding.data(fromDoubles: row.mean)
                row.covariancePayload = ArrayColumnCoding.data(fromDoubles: row.covariance)
            case .staleBytes:
                row.meanPayload = ArrayColumnCoding.data(fromDoubles: [-1])
                row.covariancePayload = Data([0x01, 0x02, 0x03])
            }
        }
        let rows = insert(
            observations: Self.observations { RawObservation() }, engineStates: engineStates,
            events: Self.events { EventLogEntry() }, settlements: settlements, into: context
        )
        try context.save()
        return rows
    }

    /// Inserts the seed's rows into `context`, the four models whose class depends on the schema from that schema's own classes
    /// and the four others (the same classes in every schema) created here, and returns them as the sidecar holds them. The
    /// caller saves.
    private static func insert<
        Observation: ObservationColumns & PersistentModel, EngineState: EngineStateColumns & PersistentModel,
        Event: EventColumns & PersistentModel, Settlement: SettlementColumns & PersistentModel
    >(
        observations: [Observation], engineStates: [EngineState], events: [Event], settlements: [Settlement],
        into context: ModelContext
    ) -> [String: [StoredRow]] {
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
    /// Writes the fixture `name` into `parent` (`parent/name/default.store` and `fixture.json`), a store at the current schema
    /// (6.0.0), then reads it back with `StoreFixtureReader`. A directory that already exists is never replaced: committed
    /// fixtures are kept for good. (The caller names a kept fixture with `StoreFixture.directoryName`.)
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
        let version = StoreFixture.currentSchemaVersion
        guard let model = StoreFixture.model(forSchemaVersion: version) else {
            check.fail("SwiftData built no Core Data model for the \(version) schema")
            return check
        }
        let columns = StoreFixture.storedColumns(forSchemaVersion: version)
        let metadata = try StoreFixture.metadata(of: storeURL)
        let columnBytes = try StoreFixture.columnBytes(of: storeURL, columns: columns)
        let sqlite = try StoreFixture.sqliteVersion(SQLiteStoreFile(storeURL))
        let sidecar = StoreFixtureSidecar(
            formatVersion: StoreFixture.formatVersion,
            schemaVersion: version,
            toolchain: StoreFixtureToolchain.current(sqlite: sqlite),
            storeVersionHashes: StoreFixture.versionHashes(in: metadata),
            storeMetadata: StoreFixture.otherMetadata(in: metadata),
            arrayColumnModel: StoreFixture.columnModel(model, columns: columns),
            arrayColumnBytes: columnBytes,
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
        check.merge(try await StoreFixtureReader.check(fixtureAt: fixtureDirectory))
        return check
    }
}

enum StoreFixtureReader {
    /// Reads the fixture in `directory` with the current toolchain, on a copy in a new directory (the fixture is never
    /// changed):
    /// 1. its integrity, and its metadata, read without opening the store, against the model of the schema it was written
    ///    with (`sidecar.schemaVersion`: a 4.0.0 fixture against the frozen V4 model; `isConfiguration(withName:
    ///    compatibleWithStoreMetadata:)` and each entity's version hash);
    /// 2. the store opened through the production factory (`VitalsSchema.container(at:)`), which migrates a 4.0.0 fixture to
    ///    the current schema, and every value of every row compared with the sidecar, bit for bit;
    /// 3. once that container is gone, the opened store: now at the current schema by its metadata and its schema marker, and
    ///    every `Data` column holding exactly `ArrayColumnCoding`'s bytes for the sidecar's values
    ///    (`StoreFixture.dataColumnFindings`, read with SQLite).
    /// Every finding is a line; every mismatch is a problem.
    static func check(fixtureAt directory: URL) async throws -> StoreFixtureCheck {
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

        let written = sidecar.schemaVersion
        let current = StoreFixture.currentSchemaVersion
        guard let model = StoreFixture.model(forSchemaVersion: written) else {
            check.fail("\(name): written with schema \(written), which this build cannot open (it knows 4.0.0, 5.0.0 and \(current))")
            return check
        }
        guard let currentModel = StoreFixture.model(forSchemaVersion: current) else {
            check.fail("SwiftData built no Core Data model for the current schema \(current)")
            return check
        }
        let columns = StoreFixture.storedColumns(forSchemaVersion: written)
        let mapped = StoreFixture.columnModel(model, columns: columns)
        for column in columns {
            let key = "\(column.entity).\(column.attribute)"
            check.note("\(name): \(key): writer's model \(sidecar.arrayColumnModel[key] ?? "?"); this toolchain's \(written) model \(mapped[key] ?? "?")")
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
        check.note("\(name): compatible with this toolchain's \(written) model: \(compatible)")
        if !compatible {
            check.fail("\(name): this toolchain's \(written) model is not compatible with the store's metadata (isConfiguration)")
        }
        let storeHashes = StoreFixture.versionHashes(in: metadata)
        for line in hashComparison(storeHashes, model: model, label: "this \(written) model") {
            if line.isProblem { check.fail("\(name): \(line.text)") } else { check.note("\(name): \(line.text)") }
        }
        if storeHashes != sidecar.storeVersionHashes {
            check.fail("\(name): the store's version hashes differ from its sidecar's: the two files do not belong together")
        }

        // 2. Opened the app's way (migrated if it is older), every value compared bit for bit.
        for problem in StoredRows.coverageProblems(sidecar.rows, model: model) {
            check.fail("\(name): \(problem)")
        }
        let opening = written == current ? "opened through VitalsSchema.container(at:)" : "migrated from \(written) to \(current) by VitalsSchema.container(at:)"
        do {
            let container = try VitalsSchema.container(at: copy)
            let context = ModelContext(container)
            let actual = try StoredRows.all(in: context)
            let differences = StoredRows.differences(expected: sidecar.rows, actual: actual)
            for difference in differences {
                check.fail("\(name): after being \(opening): \(difference)")
            }
            if differences.isEmpty {
                let total = sidecar.rows.values.reduce(0) { $0 + $1.count }
                check.note("\(name): \(opening); all \(total) rows decode bit for bit as the sidecar holds them")
            }
        } catch {
            check.fail("\(name): the production factory could not open it (\(opening)): \(error)")
            return check
        }

        // 3. The opened store, once its container is gone: the current schema on disk, the Data columns byte for byte.
        guard try await SQLiteStoreFile.waitUntilQuiet(copy) else {
            check.fail("\(name): the opened store stayed busy for 5 s after its container was released")
            return check
        }
        let after: [String: Any]
        do {
            after = try StoreFixture.metadata(of: copy)
        } catch {
            check.fail("\(name): Core Data could not read the opened store's metadata: \(error)")
            return check
        }
        if !currentModel.isConfiguration(withName: nil, compatibleWithStoreMetadata: after) {
            check.fail("\(name): once opened, the store is not compatible with the current \(current) model")
        }
        for line in hashComparison(StoreFixture.versionHashes(in: after), model: currentModel, label: "the \(current) model") where line.isProblem {
            check.fail("\(name): once opened: \(line.text)")
        }
        let marker = try? VitalsStoreLocation.readSchemaMarker(inStoreDirectory: work)
        if marker != VitalsSchema.schema.version {
            check.fail("\(name): once opened, the schema marker is \(marker.map { StoreFixture.text($0) } ?? "missing"), not \(current)")
        }
        let findings = try StoreFixture.dataColumnFindings(storeURL: copy, expected: sidecar.rows)
        for note in findings.notes {
            check.note("\(name): once opened: \(note)")
        }
        for problem in findings.problems {
            check.fail("\(name): once opened: \(problem)")
        }
        if findings.problems.isEmpty {
            check.note("\(name): once opened, the store is at \(current) (metadata, version hashes, marker), and its Data columns hold ArrayColumnCoding's bytes for every row")
        }
        return check
    }

    /// One line per entity: the version hash `storeHashes` records against `model`'s, a problem when they differ.
    private static func hashComparison(
        _ storeHashes: [String: String], model: NSManagedObjectModel, label: String
    ) -> [(text: String, isProblem: Bool)] {
        let modelHashes: [String: String] = model.entityVersionHashesByName.mapValues { $0.base64EncodedString() }
        var lines: [(text: String, isProblem: Bool)] = []
        for entity in Set(storeHashes.keys).union(modelHashes.keys).sorted() {
            let stored = storeHashes[entity] ?? "none"
            let expected = modelHashes[entity] ?? "none"
            if stored == expected {
                lines.append((text: "\(entity) version hash \(stored), same as \(label)'s", isProblem: false))
            } else {
                lines.append((text: "\(entity) version hash: the store has \(stored), \(label) \(expected)", isProblem: true))
            }
        }
        return lines
    }
}
