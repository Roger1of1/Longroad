import CoreData
import Foundation
import SwiftData
import Testing
@testable import Storage

/// Schema 6.0.0 (the data review's D5; Roger, 9 November 2026: "清理旧记录加索引"): indexes on the event log (kind and recording
/// time, kind and cycle) and on the raw observations (kind and the source's identifier, kind and observation time), with no
/// column changed. These tests pin the layout, the indexes as SwiftData, Core Data and SQLite see them, the hash modifiers that
/// make 6.0.0 a version of its own, the version hashes, the classes and the plan. The migration from 5.0.0 is
/// `SchemaMigrationV6Tests`; the committed 5.0.0 stores migrate in `StoreFixtureTests`.
///
/// Lines start with `schema-v6:`. Serialized like every suite that builds a `ModelContainer` (see `SchemaTests`).
@Suite("Schema V6: indexes on the event log and the raw observations", .serialized)
struct SchemaV6Tests {

    // MARK: - The pinned layout

    /// Column name → Swift type, written out by hand (as `SchemaV4Tests` and `SchemaV5Tests` do): 5.0.0's columns, unchanged.
    private static let v6Layout: [String: [String: String]] = [
        "RawObservation": [
            "kind": "String", "externalID": "String", "payload": "Data",
            "observedAt": "Date", "fetchedAt": "Date", "sourceUpdatedAt": "Date",
        ],
        "EngineStateRecord": [
            "featureKey": "String", "engineVersion": "String", "meanPayload": "Data", "covariancePayload": "Data",
            "degreesOfFreedom": "Double", "scale": "Double", "updatedAt": "Date", "payload": "Data",
        ],
        "EventLogEntry": [
            "recordedAt": "Date", "cycleID": "String", "kind": "String", "detail": "Data",
        ],
        "DailySettlement": [
            "cycleID": "String", "sleepID": "String", "sourceUpdatedAt": "Date", "settledAt": "Date",
            "microlives": "Double", "microlivesLower": "Double", "microlivesUpper": "Double",
            "baselineAgeLower": "Double", "baselineAgeUpper": "Double", "statusTier": "Int",
            "contextLabelsPayload": "Data", "headline": "String", "advice": "String", "dataQuality": "String",
            "isProvisional": "Bool", "ageDelta": "Double", "ageDisplayDelta": "Optional<Int>", "ageIsCalibrating": "Bool",
            "ageLine": "String", "ageWeekIndex": "Int", "statusAdjustmentYears": "Double",
            "microlivesSleepComponent": "Double", "microlivesStepsComponent": "Double", "microlivesIsEvaluable": "Bool",
            "ladderPayload": "Data", "hasSleepRecord": "Bool", "watchWornYesterday": "Bool", "ageEngineVersion": "String",
        ],
        "JournalTag": [
            "cycleStart": "Date", "cycleEnd": "Date", "question": "String", "answeredYes": "Bool", "notes": "String",
        ],
        "SceneSnapshotRecord": [
            "cycleID": "String", "generatedAt": "Date", "reason": "String", "payload": "Data",
        ],
        "FocusSessionRecord": [
            "sessionID": "String", "kind": "String", "start": "Date", "end": "Optional<Date>", "endReason": "Optional<String>",
            "statusTier": "Optional<Int>", "readingMinutes": "Int", "walkingMinutes": "Int", "segmentsPayload": "Data",
            "costPayload": "Optional<Data>", "selfRating": "Optional<Int>", "experimentArm": "Optional<String>",
            "hrCoverage": "Double",
        ],
        "ExperimentUnitRecord": [
            "unitID": "String", "sessionID": "String", "readingIndex": "Int", "cycleID": "String",
            "plannedStart": "Date", "payload": "Data", "updatedAt": "Date",
        ],
    ]

    /// The indexes, each as its properties in order, as `#Index` declares them (`EventLogRecord.swift`,
    /// `RawObservationRecord.swift`). The other six entities have none.
    static let indexes: [String: Set<[String]>] = [
        "EventLogEntry": [["kind", "recordedAt"], ["kind", "cycleID"]],
        "RawObservation": [["kind", "externalID"], ["kind", "observedAt"]],
    ]

    /// The SQLite tables and columns Core Data stores the two indexed entities in (`Z` and the name in capitals).
    static let sqliteIndexes: [String: Set<[String]>] = [
        "ZEVENTLOGENTRY": [["ZKIND", "ZRECORDEDAT"], ["ZKIND", "ZCYCLEID"]],
        "ZRAWOBSERVATION": [["ZKIND", "ZEXTERNALID"], ["ZKIND", "ZOBSERVEDAT"]],
    ]

    /// The entities 6.0.0 changes (new classes with indexes and a hash modifier).
    static let changedEntities: Set<String> = ["EventLogEntry", "RawObservation"]

    /// The hash modifier both changed entities carry on `kind`.
    static let hashModifier = "6.0.0-indexes"

    private static func typeName(of attribute: Schema.Attribute) -> String {
        let name = String(describing: attribute.valueType)
        guard attribute.isOptional, !name.hasPrefix("Optional<") else { return name }
        return "Optional<\(name)>"
    }

    @Test("V6 layout pinned column by column: version 6.0.0, the current schema, the 8 entity names, each column's name and Swift type as in 5.0.0; no @Attribute option, no relationships or uniqueness; two indices on EventLogEntry and on RawObservation, none elsewhere")
    func layoutIsPinned() throws {
        #expect(VitalsSchema.V6.versionIdentifier == Schema.Version(6, 0, 0))
        #expect(VitalsSchema.schema.version == Schema.Version(6, 0, 0))

        let schema = VitalsSchema.schema
        #expect(schema.entities.count == Self.v6Layout.count)
        #expect(Set(schema.entities.map(\.name)) == Set(Self.v6Layout.keys))
        for entity in schema.entities {
            let expected = try #require(Self.v6Layout[entity.name], "unexpected entity \(entity.name)")
            var actual: [String: String] = [:]
            for (name, attribute) in entity.attributesByName {
                actual[name] = Self.typeName(of: attribute)
                let options: [String] = attribute.options.map { String(describing: $0) }
                #expect(options.isEmpty, "\(entity.name).\(name) has @Attribute options \(options)")
                #expect(!attribute.isUnique, "\(entity.name).\(name) is unique")
                #expect(!attribute.isTransient, "\(entity.name).\(name) is transient")
            }
            #expect(actual == expected, "\(entity.name) columns")
            #expect(entity.properties.count == expected.count, "\(entity.name) has properties beyond its columns")
            #expect(entity.relationships.isEmpty, "\(entity.name) has relationships")
            #expect(entity.uniquenessConstraints.isEmpty, "\(entity.name) has uniqueness constraints")
            let indices: [String] = entity.indices.map { String(describing: $0) }
            print("schema-v6: \(entity.name) SwiftData indices \(indices)")
            #expect(entity.indices.count == (Self.indexes[entity.name]?.count ?? 0), "\(entity.name) indices \(indices)")
            #expect(entity.superentityName == nil, "\(entity.name) has a superentity")
        }
    }

    @Test("The Core Data model of V6 holds exactly the four fetch indexes (properties in order), and V5's holds none; the two changed entities carry the hash modifier on kind, and no other property has one")
    func coreDataIndexesAndHashModifiers() throws {
        let made: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: VitalsSchema.V6.models)
        let model = try #require(made)
        #expect(model.entities.count == Self.v6Layout.count)
        for entity in model.entities {
            let name = entity.name ?? "?"
            let found: [[String]] = entity.indexes.map { index in
                index.elements.map { $0.propertyName ?? $0.property?.name ?? "?" }
            }
            print("schema-v6: \(name) Core Data indexes \(found), named \(entity.indexes.map(\.name))")
            #expect(found.count == Set(found).count, "\(name) has a repeated index \(found)")
            #expect(Set(found) == (Self.indexes[name] ?? []), "\(name) indexes \(found)")
            for (property, description) in entity.propertiesByName {
                let modifier: String? = description.versionHashModifier
                let expected: String? = Self.changedEntities.contains(name) && property == "kind" ? Self.hashModifier : nil
                #expect(modifier == expected, "\(name).\(property) hash modifier \(modifier ?? "none")")
            }
        }
        let v5: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: VitalsSchema.V5.models)
        for entity in try #require(v5).entities {
            #expect(entity.indexes.isEmpty, "5.0.0's \(entity.name ?? "?") has indexes")
        }
    }

    // MARK: - Version hashes

    /// The six entities 6.0.0 shares with 5.0.0 are V5's classes, so their hashes are 5.0.0's (`SchemaV5Tests`, pinned from the
    /// Xcode Cloud store checks of 1 November 2026).
    private static let sharedVersionHashes: [String: String] = [
        "DailySettlement": "gzEgjAhun6vASCPdi8ubI3vKYkhsuqehsRZdxAO/DDM=",
        "EngineStateRecord": "QUJRKQ4S5CRCBGHfT+RC7wMub8QjNRILIBSHqfdr47c=",
        "ExperimentUnitRecord": "b05EcTM01G/1+9/r/WOxgbKWdz9maA4TDhyFjdwXLy4=",
        "FocusSessionRecord": "58mgcWibnEGbzAdLbc7OQ9g1v+/eAnMlalNAqzvMNWc=",
        "JournalTag": "Yrc2xoyal53miIr4yav1duM2NkXmlrh+nc4u84G72l4=",
        "SceneSnapshotRecord": "+AR91ai6bD0kYC8C0rSmF0mAFcLuH2NvlLPr0UyCW1A=",
    ]

    /// The 6.0.0 hashes of the two changed entities. Only SwiftData on a Mac can compute them (no SwiftData on Linux), so they
    /// were not pinned when 6.0.0 was written (9 November 2026). **The Mac round fills this:** `versionHashes` then fails with
    /// one line per entity, `schema-v6 PIN NEEDED: "EventLogEntry": "<base64>"` and the same for `"RawObservation"`; copy both
    /// pairs here, and the next round must pass on both Xcode versions in use (as 5.0.0's were pinned from two store checks).
    private static let changedVersionHashes: [String: String] = [:]

    @Test("V6's version hashes: the six shared entities keep their 5.0.0 hashes; EventLogEntry and RawObservation differ from 5.0.0's (the hash modifier reached the model, so a 5.0.0 store is recognised and migrated) and equal their pins, which the Mac round fills")
    func versionHashes() throws {
        let v6: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: VitalsSchema.V6.models)
        let v5: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: VitalsSchema.V5.models)
        let hashes: [String: String] = try #require(v6).entityVersionHashesByName.mapValues { $0.base64EncodedString() }
        let v5Hashes: [String: String] = try #require(v5).entityVersionHashesByName.mapValues { $0.base64EncodedString() }
        let listing: String = hashes.sorted { $0.key < $1.key }.map { "\"\($0.key)\": \"\($0.value)\"" }.joined(separator: ", ")
        print("schema-v6 version hashes: [\(listing)]")

        #expect(Set(hashes.keys) == Set(Self.v6Layout.keys))
        for (entity, pin) in Self.sharedVersionHashes.sorted(by: { $0.key < $1.key }) {
            #expect(hashes[entity] == pin, "\(entity): \(hashes[entity] ?? "none"), pinned \(pin)")
            #expect(hashes[entity] == v5Hashes[entity], "\(entity) is the same class in 5.0.0 and 6.0.0")
        }
        for entity in Self.changedEntities.sorted() {
            let hash = hashes[entity] ?? "none"
            #expect(hash != v5Hashes[entity], "\(entity) hashes as in 5.0.0 (\(hash)): the hash modifier did not reach the model")
            if let pin = Self.changedVersionHashes[entity] {
                #expect(hash == pin, "\(entity): \(hash), pinned \(pin)")
            } else {
                Issue.record("schema-v6 PIN NEEDED: \"\(entity)\": \"\(hash)\" (add it to SchemaV6Tests.changedVersionHashes)")
            }
        }
    }

    // MARK: - Classes, entities, the plan

    @Test("V6's models: the two indexed classes nested in V6 under the 4.0.0 entity names, the two classes of 5.0.0 and the four shared since 4.0.0; the code's aliases name the V6 classes, and the frozen top-level classes name the same entities")
    func modelsAndEntityNames() {
        let expected: [String] = [
            "Storage.VitalsSchema.V6.RawObservation",
            "Storage.VitalsSchema.V5.EngineStateRecord",
            "Storage.VitalsSchema.V6.EventLogEntry",
            "Storage.VitalsSchema.V5.DailySettlement",
            "Storage.JournalTag",
            "Storage.SceneSnapshotRecord",
            "Storage.FocusSessionRecord",
            "Storage.ExperimentUnitRecord",
        ]
        #expect(VitalsSchema.V6.models.map { String(reflecting: $0) } == expected)
        #expect(String(reflecting: EventLogRecord.self) == "Storage.VitalsSchema.V6.EventLogEntry")
        #expect(String(reflecting: RawObservationRecord.self) == "Storage.VitalsSchema.V6.RawObservation")
        #expect(String(reflecting: EventLogEntry.self) == "Storage.EventLogEntry")
        #expect(String(reflecting: RawObservation.self) == "Storage.RawObservation")
        #expect(Schema.entityName(for: VitalsSchema.V6.EventLogEntry.self) == "EventLogEntry")
        #expect(Schema.entityName(for: EventLogEntry.self) == "EventLogEntry")
        #expect(Schema.entityName(for: VitalsSchema.V6.RawObservation.self) == "RawObservation")
        #expect(Schema.entityName(for: RawObservation.self) == "RawObservation")
    }

    @Test("The migration plan is V4 → V4_1 → V5 → V6, its last stage lightweight from V5 to V6; the app's containers carry it and are at 6.0.0")
    func planEndsWithTheLightweightStage() throws {
        let schemas: [ObjectIdentifier] = VitalsSchema.MigrationPlan.schemas.map { ObjectIdentifier($0) }
        let expected: [ObjectIdentifier] = [
            ObjectIdentifier(VitalsSchema.V4.self), ObjectIdentifier(VitalsSchema.V4_1.self),
            ObjectIdentifier(VitalsSchema.V5.self), ObjectIdentifier(VitalsSchema.V6.self),
        ]
        #expect(schemas == expected)
        let stages = VitalsSchema.MigrationPlan.stages
        try #require(stages.count == 3)
        if case .lightweight(let from, let to) = stages[2] {
            #expect(ObjectIdentifier(from) == ObjectIdentifier(VitalsSchema.V5.self))
            #expect(ObjectIdentifier(to) == ObjectIdentifier(VitalsSchema.V6.self))
        } else {
            Issue.record("stage 3 is not the lightweight V5 → V6")
        }
        let container = try VitalsSchema.container(inMemory: true)
        #expect(container.schema.version == Schema.Version(6, 0, 0))
        let plan = try #require(container.migrationPlan)
        #expect(ObjectIdentifier(plan) == ObjectIdentifier(VitalsSchema.MigrationPlan.self))
    }

    // MARK: - The indexes in a store file

    /// Each index on `table` in the store at `storeURL`, as its columns in order (`PRAGMA index_info`), in capitals.
    static func sqliteIndexes(of table: String, in storeURL: URL) throws -> Set<[String]> {
        let file = try SQLiteStoreFile(storeURL)
        let names: [String] = try file.rows("SELECT name FROM sqlite_master WHERE type = 'index' AND tbl_name = '\(table)'")
            .compactMap { $0.first ?? nil }
        var found: Set<[String]> = []
        for name in names {
            let columns: [String] = try file.rows("PRAGMA index_info('\(name)')").compactMap { row in
                row.count > 2 ? row[2]?.uppercased() : nil
            }
            print("schema-v6: \(table) index \(name): \(columns)")
            found.insert(columns)
        }
        return found
    }

    /// The problems with `storeURL`'s indexes: each of `sqliteIndexes` that the file lacks (the file may hold other indexes of
    /// Core Data's own).
    static func missingIndexes(in storeURL: URL) throws -> [String] {
        var missing: [String] = []
        for (table, wanted) in sqliteIndexes.sorted(by: { $0.key < $1.key }) {
            let found = try sqliteIndexes(of: table, in: storeURL)
            for columns in wanted.sorted(by: { $0.joined() < $1.joined() }) where !found.contains(columns) {
                missing.append("\(table) has no index on \(columns) (it has \(found.sorted { $0.joined() < $1.joined() }))")
            }
        }
        return missing
    }

    @Test("A new store at 6.0.0 has the four indexes in its SQLite file: (kind, recordedAt) and (kind, cycleID) on the event log, (kind, externalID) and (kind, observedAt) on the raw observations")
    func newStoreHasTheIndexes() async throws {
        let directory = try StoreFixture.temporaryDirectory("SchemaV6Tests")
        defer { try? FileManager.default.removeItem(at: directory) }
        let storeURL = directory.appendingPathComponent(StoreFixture.storeFileName)
        _ = try StoreFixtureSeed.write(at: storeURL)
        #expect(try await SQLiteStoreFile.waitUntilQuiet(storeURL))
        let missing = try Self.missingIndexes(in: storeURL)
        #expect(missing.isEmpty, "\(missing.joined(separator: " | "))")
    }
}
