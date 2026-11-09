import CoreData
import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

/// Schema 4.0.0 is the floor (the history is in `VitalsSchema`). These tests replace the V1 → V2, V2 → V3 and V3 → V4
/// migration tests, removed with V1–V3 on 27 October 2026: they pin the frozen 4.0.0 layout and prove that a store written at
/// 4.0.0, like the one on Roger's phone, opens through the production factory with every row intact (migrated to 5.0.0 since
/// 1 November 2026; the migration's own tests are `SchemaMigrationV5Tests`).
///
/// Serialized like every suite that builds a `ModelContainer` (see `SchemaTests`); on-disk stores live in temporary
/// directories.
@Suite("Schema V4: the floor", .serialized)
struct SchemaV4Tests {

    // MARK: - The pinned layout

    /// Column name → Swift type (`String(describing:)` of the attribute's value type, optionals as `Optional<…>`), written
    /// out by hand from the eight 4.0.0 `@Model` classes (the two frozen copies `VitalsSchema.V2.EngineStateRecord` and
    /// `VitalsSchema.V3.DailySettlement`, and the six shared ones), whose layout has not changed since 24 September 2026. A
    /// failure here means the layout of the 4.0.0 store would change, which would leave every 4.0.0 store without a model to
    /// migrate from: put the change in the current schema instead (`SchemaV5Tests`).
    private static let rawObservationColumns: [String: String] = [
        "kind": "String", "externalID": "String", "payload": "Data",
        "observedAt": "Date", "fetchedAt": "Date", "sourceUpdatedAt": "Date",
    ]
    private static let engineStateColumns: [String: String] = [
        "featureKey": "String", "engineVersion": "String", "mean": "Array<Double>", "covariance": "Array<Double>",
        "degreesOfFreedom": "Double", "scale": "Double", "updatedAt": "Date", "payload": "Data",
    ]
    private static let eventLogColumns: [String: String] = [
        "recordedAt": "Date", "cycleID": "String", "kind": "String", "detail": "Data",
    ]
    private static let settlementColumns: [String: String] = [
        "cycleID": "String", "sleepID": "String", "sourceUpdatedAt": "Date", "settledAt": "Date",
        "microlives": "Double", "microlivesLower": "Double", "microlivesUpper": "Double",
        "baselineAgeLower": "Double", "baselineAgeUpper": "Double", "statusTier": "Int",
        "contextLabels": "Array<String>", "headline": "String", "advice": "String", "dataQuality": "String",
        "isProvisional": "Bool", "ageDelta": "Double", "ageDisplayDelta": "Optional<Int>", "ageIsCalibrating": "Bool",
        "ageLine": "String", "ageWeekIndex": "Int", "statusAdjustmentYears": "Double",
        "microlivesSleepComponent": "Double", "microlivesStepsComponent": "Double", "microlivesIsEvaluable": "Bool",
        "ladderPayload": "Data", "hasSleepRecord": "Bool", "watchWornYesterday": "Bool", "ageEngineVersion": "String",
    ]
    private static let journalTagColumns: [String: String] = [
        "cycleStart": "Date", "cycleEnd": "Date", "question": "String", "answeredYes": "Bool", "notes": "String",
    ]
    private static let sceneSnapshotColumns: [String: String] = [
        "cycleID": "String", "generatedAt": "Date", "reason": "String", "payload": "Data",
    ]
    private static let focusSessionColumns: [String: String] = [
        "sessionID": "String", "kind": "String", "start": "Date", "end": "Optional<Date>", "endReason": "Optional<String>",
        "statusTier": "Optional<Int>", "readingMinutes": "Int", "walkingMinutes": "Int", "segmentsPayload": "Data",
        "costPayload": "Optional<Data>", "selfRating": "Optional<Int>", "experimentArm": "Optional<String>",
        "hrCoverage": "Double",
    ]
    private static let experimentUnitColumns: [String: String] = [
        "unitID": "String", "sessionID": "String", "readingIndex": "Int", "cycleID": "String",
        "plannedStart": "Date", "payload": "Data", "updatedAt": "Date",
    ]
    private static let v4Layout: [String: [String: String]] = [
        "RawObservation": rawObservationColumns,
        "EngineStateRecord": engineStateColumns,
        "EventLogEntry": eventLogColumns,
        "DailySettlement": settlementColumns,
        "JournalTag": journalTagColumns,
        "SceneSnapshotRecord": sceneSnapshotColumns,
        "FocusSessionRecord": focusSessionColumns,
        "ExperimentUnitRecord": experimentUnitColumns,
    ]

    /// The attribute's Swift type as written in `v4Layout`. Optionality is folded in from `isOptional` as well, so the
    /// pin holds whether SwiftData reports an optional's wrapped type or the optional itself.
    private static func typeName(of attribute: Schema.Attribute) -> String {
        let name = String(describing: attribute.valueType)
        guard attribute.isOptional, !name.hasPrefix("Optional<") else { return name }
        return "Optional<\(name)>"
    }

    // MARK: - The store's version hashes

    /// Core Data opens a store file with a model only if each entity's version hash matches the hash the store recorded
    /// (`NSStoreModelVersionHashes`). Xcode 27.1's SwiftData reports the three array columns (`DailySettlement.contextLabels`,
    /// `EngineStateRecord.mean`, `EngineStateRecord.covariance`) as transformable with `NSSecureUnarchiveFromData`, where
    /// Xcode 26.3 reported no option (Xcode Cloud builds 1 and 2, 1 November 2026). The hashes tell a change in what SwiftData
    /// reports from a change in the file: pinned from one Xcode, this passes on the other only if stores written by apps built
    /// with either open with both.
    /// Pinned from Xcode Cloud build 3 (Xcode 27.1, macOS SDK 27, 1 November 2026); the Mac on Xcode 26.3 checks them next.
    private static let pinnedVersionHashes: [String: String] = [
        "DailySettlement": "EplPyO4AI5GRzAE/QSzCqGpYjJ3TAO3cO14IHyerWMo=",
        "EngineStateRecord": "a9ceXtyK2DOQB4c4VGieUE9MPMFRZDMA3keODfhbcTQ=",
        "EventLogEntry": "L01hi6Cv9fxTbtWynkTQ39kZ0LJHnWgJt5FmEWeb+p4=",
        "ExperimentUnitRecord": "b05EcTM01G/1+9/r/WOxgbKWdz9maA4TDhyFjdwXLy4=",
        "FocusSessionRecord": "58mgcWibnEGbzAdLbc7OQ9g1v+/eAnMlalNAqzvMNWc=",
        "JournalTag": "Yrc2xoyal53miIr4yav1duM2NkXmlrh+nc4u84G72l4=",
        "RawObservation": "DWBFAq0Cuzt07qu9f9ekbTaC3trRAV2QFq1XXuSgDn8=",
        "SceneSnapshotRecord": "+AR91ai6bD0kYC8C0rSmF0mAFcLuH2NvlLPr0UyCW1A=",
    ]

    @Test("The V4 entities' Core Data version hashes are pinned, so a store written by an app built with one Xcode opens with the other")
    func versionHashesArePinned() throws {
        let made: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: VitalsSchema.V4.models)
        let model = try #require(made)
        var hashes: [String: String] = [:]
        for entity in model.entities {
            guard let name = entity.name else { continue }
            hashes[name] = entity.versionHash.base64EncodedString()
            for attributeName in ["contextLabels", "mean", "covariance"] {
                guard let attribute = entity.attributesByName[attributeName] else { continue }
                let transformer: String = attribute.valueTransformerName ?? "none"
                let valueClass: String = attribute.attributeValueClassName ?? "none"
                print("schema-v4: \(name).\(attributeName) attributeType \(attribute.attributeType.rawValue) transformer \(transformer) class \(valueClass)")
            }
        }
        let listing: String = hashes.sorted { $0.key < $1.key }.map { "\"\($0.key)\": \"\($0.value)\"" }.joined(separator: ", ")
        print("schema-v4 version hashes: [\(listing)]")
        #expect(hashes == Self.pinnedVersionHashes, "version hashes: [\(listing)]")
    }

    /// Xcode 27.1's SwiftData reports the three array columns as transformable through `NSSecureUnarchiveFromData`, an option
    /// no model writes (Xcode 26.3 reported none); whether the file is the same is `versionHashesArePinned`'s question. Any
    /// other option, or this one on another column, still fails.
    private static let arrayColumns: Set<String> = [
        "DailySettlement.contextLabels", "EngineStateRecord.mean", "EngineStateRecord.covariance",
    ]
    private static let implicitArrayOption = "transformable with Optional(\"NSSecureUnarchiveFromData\")"

    @Test("V4 layout pinned column by column: version 4.0.0, the 8 entity names, each column's name and Swift type; no relationships, uniqueness, indices or @Attribute options")
    func layoutIsPinned() throws {
        #expect(VitalsSchema.V4.versionIdentifier == Schema.Version(4, 0, 0))

        let schema = Schema(versionedSchema: VitalsSchema.V4.self)
        #expect(schema.version == Schema.Version(4, 0, 0))
        #expect(schema.entities.count == Self.v4Layout.count)
        #expect(Set(schema.entities.map(\.name)) == Set(Self.v4Layout.keys))
        for entity in schema.entities {
            let expected = try #require(Self.v4Layout[entity.name], "unexpected entity \(entity.name)")
            var actual: [String: String] = [:]
            for (name, attribute) in entity.attributesByName {
                actual[name] = Self.typeName(of: attribute)
                let options: [String] = attribute.options.map { String(describing: $0) }
                let allowed: [String] = Self.arrayColumns.contains("\(entity.name).\(name)") ? [Self.implicitArrayOption] : []
                #expect(options.isEmpty || options == allowed, "\(entity.name).\(name) has @Attribute options \(options)")
                #expect(!attribute.isUnique, "\(entity.name).\(name) is unique")
                #expect(!attribute.isTransient, "\(entity.name).\(name) is transient")
            }
            #expect(actual == expected, "\(entity.name) columns")
            #expect(entity.properties.count == expected.count, "\(entity.name) has properties beyond its columns")
            #expect(entity.relationships.isEmpty, "\(entity.name) has relationships")
            #expect(entity.uniquenessConstraints.isEmpty, "\(entity.name) has uniqueness constraints")
            #expect(entity.indices.isEmpty, "\(entity.name) has indices")
            #expect(entity.superentityName == nil, "\(entity.name) has a superentity")
        }
    }

    @Test("The models keep their Swift identity: two classes stay nested in the V2 / V3 namespaces, six are top level; entity names are the simple class names")
    func modelsKeepTheirNesting() {
        // The namespaces stay so that the classes' identity in the 4.0.0 store never depends on SwiftData ignoring
        // the nesting (see `VitalsSchema.V3`). Moving a class or renaming `V2` / `V3` turns this red.
        let expected: [String] = [
            "Storage.RawObservation",
            "Storage.VitalsSchema.V2.EngineStateRecord",
            "Storage.EventLogEntry",
            "Storage.VitalsSchema.V3.DailySettlement",
            "Storage.JournalTag",
            "Storage.SceneSnapshotRecord",
            "Storage.FocusSessionRecord",
            "Storage.ExperimentUnitRecord",
        ]
        let actual: [String] = VitalsSchema.V4.models.map { String(reflecting: $0) }
        #expect(actual == expected)
        #expect(Schema.entityName(for: VitalsSchema.V2.EngineStateRecord.self) == "EngineStateRecord")
        #expect(Schema.entityName(for: VitalsSchema.V3.DailySettlement.self) == "DailySettlement")
    }

    @Test("V4 is the floor: the first schema of the migration plan, the one every store migrates from")
    func planStartsAtV4() {
        let first: ObjectIdentifier? = VitalsSchema.MigrationPlan.schemas.first.map { ObjectIdentifier($0) }
        #expect(first == ObjectIdentifier(VitalsSchema.V4.self))
    }

    // MARK: - A 4.0.0 store reopens intact

    private func makeStoreURL() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SchemaV4Tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(VitalsStoreLocation.storeFileName)
    }

    private func removeStore(at storeURL: URL) {
        try? FileManager.default.removeItem(at: storeURL.deletingLastPathComponent())
    }

    /// Writes one row into each of the eight tables, every field off its default, with the bare V4 schema and no
    /// migration plan, the two changed models as their frozen 4.0.0 classes. SwiftData has no explicit close: the container
    /// and context are released when this returns, so the next open is a real reopen.
    private func seedV4Store(at storeURL: URL) throws {
        let schema = Schema(versionedSchema: VitalsSchema.V4.self)
        let configuration = ModelConfiguration(schema: schema, url: storeURL, cloudKitDatabase: .none)
        let container = try ModelContainer(for: schema, configurations: [configuration])
        let context = ModelContext(container)
        context.insert(RawObservation(
            kind: ObservationKind.appleNight.rawValue, externalID: "aw-2026-10-26",
            payload: Data(#"{"a":1}"#.utf8),
            observedAt: Date(timeIntervalSince1970: 1_000),
            fetchedAt: Date(timeIntervalSince1970: 2_000),
            sourceUpdatedAt: Date(timeIntervalSince1970: 1_500)
        ))
        context.insert(VitalsSchema.V2.EngineStateRecord(
            featureKey: EngineStateRecord.snapshotFeatureKey, engineVersion: "2.19.0",
            mean: [3.9, 4.1], covariance: [0.25, 0.5],
            degreesOfFreedom: 12, scale: 0.0225,
            updatedAt: Date(timeIntervalSince1970: 3_000), payload: Data([0x01, 0x02])
        ))
        context.insert(EventLogEntry(
            recordedAt: Date(timeIntervalSince1970: 4_000), cycleID: "93845", kind: "engineRun",
            detail: Data(#"{"d":1}"#.utf8)
        ))
        context.insert(VitalsSchema.V3.DailySettlement(
            cycleID: "93845", sleepID: "s1",
            sourceUpdatedAt: Date(timeIntervalSince1970: 100),
            settledAt: Date(timeIntervalSince1970: 5_000),
            microlives: 1.5, microlivesLower: 0.5, microlivesUpper: 2.5,
            baselineAgeLower: 35, baselineAgeUpper: 39,
            statusTier: 2, contextLabels: ["TRAVEL", "WEEKEND"],
            headline: "h", advice: "a",
            dataQuality: DataQuality.partial.rawValue, isProvisional: true,
            ageDelta: -3.2, ageDisplayDelta: -3, ageIsCalibrating: false,
            ageLine: "比实际 −3 岁 (32–36)", ageWeekIndex: 138,
            statusAdjustmentYears: -0.2, microlivesSleepComponent: 0.8,
            microlivesStepsComponent: 0.7, microlivesIsEvaluable: false,
            ladderPayload: Data("ladder".utf8),
            hasSleepRecord: true, watchWornYesterday: true, ageEngineVersion: "3.6.0"
        ))
        context.insert(JournalTag(
            cycleStart: Date(timeIntervalSince1970: 6_000), cycleEnd: Date(timeIntervalSince1970: 92_400),
            question: "Alcohol?", answeredYes: true, notes: "n"
        ))
        context.insert(SceneSnapshotRecord(
            cycleID: "93845", generatedAt: Date(timeIntervalSince1970: 7_000), reason: "settlement",
            payload: Data("scene".utf8)
        ))
        context.insert(FocusSessionRecord(
            sessionID: "session-1", kind: "reading", start: Date(timeIntervalSince1970: 8_000),
            end: Date(timeIntervalSince1970: 9_000), endReason: "user", statusTier: 2,
            readingMinutes: 40, walkingMinutes: 5, segmentsPayload: Data("segments".utf8),
            costPayload: Data("cost".utf8), selfRating: 4, experimentArm: "treatment", hrCoverage: 0.75
        ))
        context.insert(ExperimentUnitRecord(
            unitID: "session-1#0", sessionID: "session-1", readingIndex: 0, cycleID: "93845",
            plannedStart: Date(timeIntervalSince1970: 8_000), payload: Data("unit".utf8),
            updatedAt: Date(timeIntervalSince1970: 9_100)
        ))
        try context.save()
    }

    /// Opens the seeded store the way the app does (`container(at:)`: current schema, migration plan, schema marker), which
    /// migrates it to the current schema (6.0.0, through 5.0.0), checks every field of every row through the current classes,
    /// and adds one experiment unit through `VitalsStore`.
    private func openAndCheckSeededStore(at storeURL: URL) async throws {
        let container = try VitalsSchema.container(at: storeURL)
        #expect(container.schema.version == Schema.Version(6, 0, 0))
        let plan = try #require(container.migrationPlan)
        #expect(ObjectIdentifier(plan) == ObjectIdentifier(VitalsSchema.MigrationPlan.self))
        // The widget's read-only path opens the store only when this marker matches.
        let directory = storeURL.deletingLastPathComponent()
        #expect(try VitalsStoreLocation.readSchemaMarker(inStoreDirectory: directory) == Schema.Version(6, 0, 0))

        let context = ModelContext(container)
        let observation = try #require(try context.fetch(FetchDescriptor<RawObservationRecord>()).first)
        #expect(observation.kind == ObservationKind.appleNight.rawValue)
        #expect(observation.externalID == "aw-2026-10-26")
        #expect(observation.payload == Data(#"{"a":1}"#.utf8))
        #expect(observation.observedAt == Date(timeIntervalSince1970: 1_000))
        #expect(observation.fetchedAt == Date(timeIntervalSince1970: 2_000))
        #expect(observation.sourceUpdatedAt == Date(timeIntervalSince1970: 1_500))

        let state = try #require(try context.fetch(FetchDescriptor<EngineStateRecord>()).first)
        #expect(state.featureKey == EngineStateRecord.snapshotFeatureKey)
        #expect(state.engineVersion == "2.19.0")
        #expect(state.mean == [3.9, 4.1])
        #expect(state.covariance == [0.25, 0.5])
        #expect(state.degreesOfFreedom == 12)
        #expect(state.scale == 0.0225)
        #expect(state.updatedAt == Date(timeIntervalSince1970: 3_000))
        #expect(state.payload == Data([0x01, 0x02]))

        let event = try #require(try context.fetch(FetchDescriptor<EventLogRecord>()).first)
        #expect(event.recordedAt == Date(timeIntervalSince1970: 4_000))
        #expect(event.cycleID == "93845")
        #expect(event.kind == "engineRun")
        #expect(event.detail == Data(#"{"d":1}"#.utf8))

        let settlement = try #require(try context.fetch(FetchDescriptor<DailySettlement>()).first)
        #expect(settlement.cycleID == "93845")
        #expect(settlement.sleepID == "s1")
        #expect(settlement.sourceUpdatedAt == Date(timeIntervalSince1970: 100))
        #expect(settlement.settledAt == Date(timeIntervalSince1970: 5_000))
        #expect(settlement.microlives == 1.5)
        #expect(settlement.microlivesLower == 0.5)
        #expect(settlement.microlivesUpper == 2.5)
        #expect(settlement.baselineAgeLower == 35)
        #expect(settlement.baselineAgeUpper == 39)
        #expect(settlement.statusTier == 2)
        #expect(settlement.contextLabels == ["TRAVEL", "WEEKEND"])
        #expect(settlement.headline == "h")
        #expect(settlement.advice == "a")
        #expect(settlement.dataQuality == DataQuality.partial.rawValue)
        #expect(settlement.isProvisional == true)
        #expect(settlement.ageDelta == -3.2)
        #expect(settlement.ageDisplayDelta == -3)
        #expect(settlement.ageIsCalibrating == false)
        #expect(settlement.ageLine == "比实际 −3 岁 (32–36)")
        #expect(settlement.ageWeekIndex == 138)
        #expect(settlement.statusAdjustmentYears == -0.2)
        #expect(settlement.microlivesSleepComponent == 0.8)
        #expect(settlement.microlivesStepsComponent == 0.7)
        #expect(settlement.microlivesIsEvaluable == false)
        #expect(settlement.ladderPayload == Data("ladder".utf8))
        #expect(settlement.hasSleepRecord == true)
        #expect(settlement.watchWornYesterday == true)
        #expect(settlement.ageEngineVersion == "3.6.0")

        let tag = try #require(try context.fetch(FetchDescriptor<JournalTag>()).first)
        #expect(tag.cycleStart == Date(timeIntervalSince1970: 6_000))
        #expect(tag.cycleEnd == Date(timeIntervalSince1970: 92_400))
        #expect(tag.question == "Alcohol?")
        #expect(tag.answeredYes == true)
        #expect(tag.notes == "n")

        let scene = try #require(try context.fetch(FetchDescriptor<SceneSnapshotRecord>()).first)
        #expect(scene.cycleID == "93845")
        #expect(scene.generatedAt == Date(timeIntervalSince1970: 7_000))
        #expect(scene.reason == "settlement")
        #expect(scene.payload == Data("scene".utf8))

        let session = try #require(try context.fetch(FetchDescriptor<FocusSessionRecord>()).first)
        #expect(session.sessionID == "session-1")
        #expect(session.kind == "reading")
        #expect(session.start == Date(timeIntervalSince1970: 8_000))
        #expect(session.end == Date(timeIntervalSince1970: 9_000))
        #expect(session.endReason == "user")
        #expect(session.statusTier == 2)
        #expect(session.readingMinutes == 40)
        #expect(session.walkingMinutes == 5)
        #expect(session.segmentsPayload == Data("segments".utf8))
        #expect(session.costPayload == Data("cost".utf8))
        #expect(session.selfRating == 4)
        #expect(session.experimentArm == "treatment")
        #expect(session.hrCoverage == 0.75)

        let unit = try #require(try context.fetch(FetchDescriptor<ExperimentUnitRecord>()).first)
        #expect(unit.unitID == "session-1#0")
        #expect(unit.sessionID == "session-1")
        #expect(unit.readingIndex == 0)
        #expect(unit.cycleID == "93845")
        #expect(unit.plannedStart == Date(timeIntervalSince1970: 8_000))
        #expect(unit.payload == Data("unit".utf8))
        #expect(unit.updatedAt == Date(timeIntervalSince1970: 9_100))

        // Each table holds exactly the seeded row (nothing duplicated or dropped), and the store takes new writes.
        let store = VitalsStore(modelContainer: container)
        #expect(try await store.rowCounts() == Self.seededCounts)
        try await store.upsertExperimentUnits([ExperimentUnitSnapshot(
            unitID: "session-1#1", sessionID: "session-1", readingIndex: 1, cycleID: "93845",
            plannedStart: Date(timeIntervalSince1970: 8_600), payload: Data("{}".utf8),
            updatedAt: Date(timeIntervalSince1970: 9_200)
        )])
    }

    private static let seededCounts: [String: Int] = [
        "RawObservation": 1, "EngineStateRecord": 1, "EventLogEntry": 1, "DailySettlement": 1,
        "JournalTag": 1, "SceneSnapshotRecord": 1, "FocusSessionRecord": 1, "ExperimentUnitRecord": 1,
    ]

    @Test("A store written with the bare V4 schema (no plan), one row per table, opens through the production factory (plan attached), migrated to the current schema (6.0.0): every field of every row intact, the array columns included, marker 6.0.0; a new row survives the next open")
    func v4StoreReopensThroughProductionFactory() async throws {
        let storeURL = try makeStoreURL()
        defer { removeStore(at: storeURL) }
        try seedV4Store(at: storeURL)

        try await openAndCheckSeededStore(at: storeURL)

        // The next launch opens the same store again and sees the first launch's write.
        let container = try VitalsSchema.container(at: storeURL)
        var expected = Self.seededCounts
        expected["ExperimentUnitRecord"] = 2
        #expect(try await VitalsStore(modelContainer: container).rowCounts() == expected)
    }
}
