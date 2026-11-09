import CoreData
import Foundation
import SwiftData
import Testing
@testable import Storage

/// Schema 5.0.0 (owner decision 10, research ST-1, 1 November 2026): the three array columns of 4.0.0 stored as explicit
/// `Data` in a format Longroad fixes (`ArrayColumnCoding`), so that no attribute's storage is left to SwiftData's mapping of
/// Swift arrays, which iOS 26.1 changed once. These tests pin the layout (no array, no transformable attribute anywhere), the
/// Core Data model SwiftData builds from it, the version hashes, the migration plan, the byte formats and the typed accessors.
/// The migration from 4.0.0 itself is `SchemaMigrationV5Tests`; committed stores are `StoreFixtureTests`.
///
/// Lines start with `schema-v5:`. Serialized like every suite that builds a `ModelContainer` (see `SchemaTests`).
@Suite("Schema V5: explicit Data columns", .serialized)
struct SchemaV5Tests {

    // MARK: - The pinned layout

    /// Column name → Swift type, written out by hand (as `SchemaV4Tests` does for 4.0.0). The six models 5.0.0 shares with
    /// 4.0.0 have the same columns; `EngineStateRecord` and `DailySettlement` have a `Data` column in place of each array.
    private static let v5Layout: [String: [String: String]] = [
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

    /// The bridge (4.1.0): 4.0.0's columns with the three `Data` columns beside the arrays.
    private static var bridgeLayout: [String: [String: String]] {
        var layout = v5Layout
        layout["EngineStateRecord"]?["mean"] = "Array<Double>"
        layout["EngineStateRecord"]?["covariance"] = "Array<Double>"
        layout["DailySettlement"]?["contextLabels"] = "Array<String>"
        return layout
    }

    /// The attribute's Swift type as the layouts write it (optionals as `Optional<…>`, as in `SchemaV4Tests`).
    private static func typeName(of attribute: Schema.Attribute) -> String {
        let name = String(describing: attribute.valueType)
        guard attribute.isOptional, !name.hasPrefix("Optional<") else { return name }
        return "Optional<\(name)>"
    }

    /// Value types SwiftData stores through a transformer or its own coder rather than as a plain column.
    private static func isCollection(_ typeName: String) -> Bool {
        ["Array<", "Dictionary<", "Set<", "Optional<Array<", "Optional<Dictionary<", "Optional<Set<"].contains { typeName.hasPrefix($0) }
    }

    @Test("V5 layout pinned column by column: version 5.0.0, the 8 entity names, each column's name and Swift type; no array, dictionary or set column; no @Attribute option at all; no relationships, uniqueness or indices")
    func layoutIsPinned() throws {
        #expect(VitalsSchema.V5.versionIdentifier == Schema.Version(5, 0, 0))
        // Frozen since 6.0.0 (9 November 2026): pinned as V5 itself, no longer as the current schema (`SchemaV6Tests`).
        let schema = Schema(versionedSchema: VitalsSchema.V5.self)
        #expect(schema.version == Schema.Version(5, 0, 0))
        #expect(schema.entities.count == Self.v5Layout.count)
        #expect(Set(schema.entities.map(\.name)) == Set(Self.v5Layout.keys))
        for entity in schema.entities {
            let expected = try #require(Self.v5Layout[entity.name], "unexpected entity \(entity.name)")
            var actual: [String: String] = [:]
            for (name, attribute) in entity.attributesByName {
                let type = Self.typeName(of: attribute)
                actual[name] = type
                #expect(!Self.isCollection(type), "\(entity.name).\(name) is a \(type): store it as Data (ArrayColumnCoding)")
                let options: [String] = attribute.options.map { String(describing: $0) }
                #expect(options.isEmpty, "\(entity.name).\(name) has @Attribute options \(options)")
                #expect(!attribute.isUnique, "\(entity.name).\(name) is unique")
                #expect(!attribute.isTransient, "\(entity.name).\(name) is transient")
            }
            #expect(actual == expected, "\(entity.name) columns")
            // The typed accessors (`contextLabels`, `mean`, `covariance`) are computed properties, not columns.
            #expect(entity.properties.count == expected.count, "\(entity.name) has properties beyond its columns")
            #expect(entity.relationships.isEmpty, "\(entity.name) has relationships")
            #expect(entity.uniquenessConstraints.isEmpty, "\(entity.name) has uniqueness constraints")
            #expect(entity.indices.isEmpty, "\(entity.name) has indices")
            #expect(entity.superentityName == nil, "\(entity.name) has a superentity")
        }
    }

    @Test("The Core Data model SwiftData builds for V5 has no transformable attribute and no value transformer anywhere; the three Data columns are binary data kept inside the SQLite file")
    func coreDataModelHasNoTransformable() throws {
        let made: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: VitalsSchema.V5.models)
        let model = try #require(made)
        #expect(model.entities.count == Self.v5Layout.count)
        for entity in model.entities {
            let entityName = entity.name ?? "?"
            for (name, attribute) in entity.attributesByName {
                let transformer: String = attribute.valueTransformerName ?? "none"
                #expect(attribute.attributeType != .transformableAttributeType, "\(entityName).\(name) is transformable (\(transformer))")
                #expect(attribute.valueTransformerName == nil, "\(entityName).\(name) has the value transformer \(transformer)")
            }
        }
        for column in StoreFixture.dataColumns {
            let attribute = try #require(model.entitiesByName[column.entity]?.attributesByName[column.attribute])
            let valueClass: String = attribute.attributeValueClassName ?? "none"
            print("schema-v5: \(column.entity).\(column.attribute) attributeType \(attribute.attributeType.rawValue) class \(valueClass) external \(attribute.allowsExternalBinaryDataStorage)")
            #expect(attribute.attributeType == .binaryDataAttributeType, "\(column.entity).\(column.attribute) is binary data")
            #expect(!attribute.allowsExternalBinaryDataStorage, "\(column.entity).\(column.attribute) stays inside the store file")
        }
    }

    // MARK: - Version hashes

    /// The six models 5.0.0 shares with 4.0.0 are the same classes, so their hashes are 4.0.0's (`SchemaV4Tests`, pinned from
    /// Xcode Cloud build 3 and equal on Xcode 26.3, run 17). `DailySettlement` and `EngineStateRecord` get new hashes, pinned
    /// from the `schema-v5 version hashes:` lines of the two Xcode Cloud store checks, which agree.
    private static let pinnedVersionHashes: [String: String] = [
        // The two changed entities, pinned from Xcode Cloud store checks #20 (Xcode 27.1, macOS 27.0.1) and #21 (Xcode 26.3,
        // macOS 15.6) of 1 November 2026, which gave the same values.
        "DailySettlement": "gzEgjAhun6vASCPdi8ubI3vKYkhsuqehsRZdxAO/DDM=",
        "EngineStateRecord": "QUJRKQ4S5CRCBGHfT+RC7wMub8QjNRILIBSHqfdr47c=",
        "EventLogEntry": "L01hi6Cv9fxTbtWynkTQ39kZ0LJHnWgJt5FmEWeb+p4=",
        "ExperimentUnitRecord": "b05EcTM01G/1+9/r/WOxgbKWdz9maA4TDhyFjdwXLy4=",
        "FocusSessionRecord": "58mgcWibnEGbzAdLbc7OQ9g1v+/eAnMlalNAqzvMNWc=",
        "JournalTag": "Yrc2xoyal53miIr4yav1duM2NkXmlrh+nc4u84G72l4=",
        "RawObservation": "DWBFAq0Cuzt07qu9f9ekbTaC3trRAV2QFq1XXuSgDn8=",
        "SceneSnapshotRecord": "+AR91ai6bD0kYC8C0rSmF0mAFcLuH2NvlLPr0UyCW1A=",
    ]
    private static let changedEntities: Set<String> = ["DailySettlement", "EngineStateRecord"]

    @Test("V5's version hashes: the six shared entities keep their 4.0.0 hashes; DailySettlement and EngineStateRecord differ from 4.0.0's (and from the bridge's), so a 4.0.0 store is recognised as one and migrated")
    func versionHashes() throws {
        let v5: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: VitalsSchema.V5.models)
        let v4: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: VitalsSchema.V4.models)
        let bridge: NSManagedObjectModel? = NSManagedObjectModel.makeManagedObjectModel(for: VitalsSchema.V4_1.models)
        let hashes: [String: String] = try #require(v5).entityVersionHashesByName.mapValues { $0.base64EncodedString() }
        let v4Hashes: [String: String] = try #require(v4).entityVersionHashesByName.mapValues { $0.base64EncodedString() }
        let bridgeHashes: [String: String] = try #require(bridge).entityVersionHashesByName.mapValues { $0.base64EncodedString() }
        let listing: String = hashes.sorted { $0.key < $1.key }.map { "\"\($0.key)\": \"\($0.value)\"" }.joined(separator: ", ")
        print("schema-v5 version hashes: [\(listing)]")

        #expect(Set(hashes.keys) == Set(Self.v5Layout.keys))
        for (entity, pin) in Self.pinnedVersionHashes.sorted(by: { $0.key < $1.key }) {
            #expect(hashes[entity] == pin, "\(entity): \(hashes[entity] ?? "none"), pinned \(pin)")
        }
        for entity in Self.changedEntities.sorted() {
            if Self.pinnedVersionHashes[entity] == nil {
                print("schema-v5: \(entity) version hash \(hashes[entity] ?? "none") is not pinned yet")
            }
            #expect(hashes[entity] != v4Hashes[entity], "\(entity) has the same version hash in 4.0.0 and 5.0.0")
            #expect(hashes[entity] != bridgeHashes[entity], "\(entity) has the same version hash in 4.1.0 and 5.0.0")
            #expect(bridgeHashes[entity] != v4Hashes[entity], "\(entity) has the same version hash in 4.0.0 and 4.1.0")
        }
        for entity in Set(hashes.keys).subtracting(Self.changedEntities).sorted() {
            #expect(hashes[entity] == v4Hashes[entity], "\(entity) is the same class in 4.0.0 and 5.0.0")
            #expect(bridgeHashes[entity] == v4Hashes[entity], "\(entity) is the same class in 4.0.0 and 4.1.0")
        }
    }

    // MARK: - Classes, entities, the plan

    @Test("V5's models: the two changed classes nested in V5 under the 4.0.0 entity names, the six others shared with V4; all three classes of each changed model name the same entity")
    func modelsAndEntityNames() {
        let expected: [String] = [
            "Storage.RawObservation",
            "Storage.VitalsSchema.V5.EngineStateRecord",
            "Storage.EventLogEntry",
            "Storage.VitalsSchema.V5.DailySettlement",
            "Storage.JournalTag",
            "Storage.SceneSnapshotRecord",
            "Storage.FocusSessionRecord",
            "Storage.ExperimentUnitRecord",
        ]
        #expect(VitalsSchema.V5.models.map { String(reflecting: $0) } == expected)
        #expect(String(reflecting: DailySettlement.self) == "Storage.VitalsSchema.V5.DailySettlement")
        #expect(String(reflecting: EngineStateRecord.self) == "Storage.VitalsSchema.V5.EngineStateRecord")
        #expect(Schema.entityName(for: VitalsSchema.V5.DailySettlement.self) == "DailySettlement")
        #expect(Schema.entityName(for: VitalsSchema.V4_1.DailySettlement.self) == "DailySettlement")
        #expect(Schema.entityName(for: VitalsSchema.V3.DailySettlement.self) == "DailySettlement")
        #expect(Schema.entityName(for: VitalsSchema.V5.EngineStateRecord.self) == "EngineStateRecord")
        #expect(Schema.entityName(for: VitalsSchema.V4_1.EngineStateRecord.self) == "EngineStateRecord")
        #expect(Schema.entityName(for: VitalsSchema.V2.EngineStateRecord.self) == "EngineStateRecord")
    }

    @Test("The migration plan starts V4 (4.0.0) → V4_1 (4.1.0) → V5 (5.0.0): a lightweight stage, then a custom stage whose willMigrate copies the arrays; the app's containers carry it (the stage after V5: SchemaV6Tests)")
    func planMigratesThroughTheBridge() throws {
        #expect(VitalsSchema.V4.versionIdentifier == Schema.Version(4, 0, 0))
        #expect(VitalsSchema.V4_1.versionIdentifier == Schema.Version(4, 1, 0))
        #expect(VitalsSchema.V5.versionIdentifier == Schema.Version(5, 0, 0))
        let schemas: [ObjectIdentifier] = VitalsSchema.MigrationPlan.schemas.prefix(3).map { ObjectIdentifier($0) }
        let expected: [ObjectIdentifier] = [
            ObjectIdentifier(VitalsSchema.V4.self), ObjectIdentifier(VitalsSchema.V4_1.self), ObjectIdentifier(VitalsSchema.V5.self),
        ]
        #expect(schemas == expected)

        let stages = VitalsSchema.MigrationPlan.stages
        try #require(stages.count >= 2)
        if case .lightweight(let from, let to) = stages[0] {
            #expect(ObjectIdentifier(from) == ObjectIdentifier(VitalsSchema.V4.self))
            #expect(ObjectIdentifier(to) == ObjectIdentifier(VitalsSchema.V4_1.self))
        } else {
            Issue.record("stage 1 is not the lightweight V4 → V4_1")
        }
        if case .custom(let from, let to, let willMigrate, let didMigrate) = stages[1] {
            #expect(ObjectIdentifier(from) == ObjectIdentifier(VitalsSchema.V4_1.self))
            #expect(ObjectIdentifier(to) == ObjectIdentifier(VitalsSchema.V5.self))
            #expect(willMigrate != nil, "the copy runs in willMigrate, while the arrays still exist")
            #expect(didMigrate == nil)
        } else {
            Issue.record("stage 2 is not the custom V4_1 → V5")
        }

        let container = try VitalsSchema.container(inMemory: true)
        let plan = try #require(container.migrationPlan)
        #expect(ObjectIdentifier(plan) == ObjectIdentifier(VitalsSchema.MigrationPlan.self))
    }

    @Test("The bridge (4.1.0) pinned: 4.0.0's columns with the three Data columns beside the arrays; the arrays may carry only SwiftData's implicit transformable option")
    func bridgeLayoutIsPinned() throws {
        let schema = Schema(versionedSchema: VitalsSchema.V4_1.self)
        #expect(schema.version == Schema.Version(4, 1, 0))
        let layout = Self.bridgeLayout
        #expect(Set(schema.entities.map(\.name)) == Set(layout.keys))
        let arrays: Set<String> = Set(StoreFixture.arrayColumns.map { "\($0.entity).\($0.attribute)" })
        for entity in schema.entities {
            let expected = try #require(layout[entity.name], "unexpected entity \(entity.name)")
            var actual: [String: String] = [:]
            for (name, attribute) in entity.attributesByName {
                actual[name] = Self.typeName(of: attribute)
                let options: [String] = attribute.options.map { String(describing: $0) }
                let allowed: [String] = arrays.contains("\(entity.name).\(name)")
                    ? ["transformable with Optional(\"NSSecureUnarchiveFromData\")"] : []
                #expect(options.isEmpty || options == allowed, "\(entity.name).\(name) has @Attribute options \(options)")
            }
            #expect(actual == expected, "\(entity.name) columns")
            #expect(entity.properties.count == expected.count, "\(entity.name) has properties beyond its columns")
        }
    }

    // MARK: - The byte formats

    /// Bytes as hex, for messages.
    private static func hex(_ data: Data) -> String {
        data.map { byte in byte < 16 ? "0" + String(byte, radix: 16) : String(byte, radix: 16) }.joined()
    }

    @Test("Strings: a JSON array in the given order, byte for byte; an empty array is zero bytes; order, duplicates, empty strings and any Unicode come back exactly")
    func stringsFormat() {
        #expect(ArrayColumnCoding.data(fromStrings: []) == Data())
        #expect(ArrayColumnCoding.data(fromStrings: ["TRAVEL", "WEEKEND"]) == Data(#"["TRAVEL","WEEKEND"]"#.utf8))
        #expect(ArrayColumnCoding.data(fromStrings: ["WEEKEND", "TRAVEL"]) == Data(#"["WEEKEND","TRAVEL"]"#.utf8))
        #expect(ArrayColumnCoding.data(fromStrings: ["LUTEAL"]) == Data(#"["LUTEAL"]"#.utf8))

        let samples: [[String]] = [
            [],
            ["TRAVEL"],
            ["TRAVEL", "WEEKEND", "LUTEAL"],
            ["WEEKEND", "WEEKEND"],
            ["", "CLOCK_SHIFT"],
            ["比实际 −3 岁 (32–36)", "🧭", "e\u{301}", "\u{e9}"],
            ["quote \" backslash \\ slash / newline \n tab \t nul \u{0}"],
        ]
        for sample in samples {
            let decoded = ArrayColumnCoding.strings(from: ArrayColumnCoding.data(fromStrings: sample))
            // Scalar by scalar: Swift's `==` on strings would accept a canonically equivalent spelling.
            #expect(decoded.map { Array($0.unicodeScalars) } == sample.map { Array($0.unicodeScalars) }, "\(sample)")
        }
        #expect(ArrayColumnCoding.strings(from: Data()) == [])
        #expect(ArrayColumnCoding.strings(from: Data("[]".utf8)) == [])
    }

    @Test("Doubles: each value's bit pattern, 8 bytes little-endian, byte for byte; an empty array is zero bytes; signed zeros, infinities, subnormals and NaN payloads come back bit for bit")
    func doublesFormat() {
        #expect(ArrayColumnCoding.data(fromDoubles: []) == Data())
        let one = ArrayColumnCoding.data(fromDoubles: [1.0, -0.0])
        #expect(one == Data([0, 0, 0, 0, 0, 0, 0xF0, 0x3F, 0, 0, 0, 0, 0, 0, 0, 0x80]), "\(Self.hex(one))")
        let pi = ArrayColumnCoding.data(fromDoubles: [Double.pi])
        #expect(pi == Data([0x18, 0x2D, 0x44, 0x54, 0xFB, 0x21, 0x09, 0x40]), "\(Self.hex(pi))")

        let samples: [Double] = [
            Double.pi, 1.0 / 3.0, -2.5e-8, 0.0, -0.0, .infinity, -.infinity, .nan,
            Double(bitPattern: 0x7FF8_0000_DEAD_BEEF), Double(bitPattern: 0xFFF0_0000_0000_0001),
            .leastNonzeroMagnitude, -.leastNormalMagnitude, .greatestFiniteMagnitude, 3.9, 4.1, 0.0225,
        ]
        let bytes = ArrayColumnCoding.data(fromDoubles: samples)
        #expect(bytes.count == samples.count * 8)
        let decoded = ArrayColumnCoding.doubles(from: bytes)
        #expect(decoded.map(\.bitPattern) == samples.map(\.bitPattern))
        #expect(ArrayColumnCoding.doubles(from: Data()) == [])
    }

    @Test("Bytes that are not the format (only a damaged file could hold them) read as an empty array, never as a wrong value")
    func malformedBytesReadAsEmpty() {
        #expect(ArrayColumnCoding.strings(from: Data([0xFF, 0xFE])) == [])
        #expect(ArrayColumnCoding.strings(from: Data(#"{"a":1}"#.utf8)) == [])
        #expect(ArrayColumnCoding.strings(from: Data("[1,2]".utf8)) == [])
        #expect(ArrayColumnCoding.doubles(from: Data([0x01, 0x02, 0x03])) == [])
        #expect(ArrayColumnCoding.doubles(from: Data(repeating: 0, count: 9)) == [])
    }

    // MARK: - The typed accessors

    @Test("The accessors keep the Swift API: contextLabels, mean and covariance read and write their Data columns in ArrayColumnCoding's format, through init and assignment, and survive a save and a fetch")
    func accessorsMapToDataColumns() throws {
        let container = try VitalsSchema.container(inMemory: true)
        let settlement = DailySettlement(cycleID: "c1", contextLabels: ["TRAVEL", "WEEKEND"])
        #expect(settlement.contextLabelsPayload == Data(#"["TRAVEL","WEEKEND"]"#.utf8))
        #expect(settlement.contextLabels == ["TRAVEL", "WEEKEND"])
        settlement.contextLabels = []
        #expect(settlement.contextLabelsPayload == Data())
        settlement.contextLabels = ["LUTEAL", "ALTITUDE"]
        #expect(DailySettlement(cycleID: "c2").contextLabelsPayload == Data())

        let state = EngineStateRecord(featureKey: "lnRMSSD", mean: [1.0], covariance: [Double.pi, -0.0])
        #expect(state.meanPayload == Data([0, 0, 0, 0, 0, 0, 0xF0, 0x3F]))
        #expect(state.covariancePayload == ArrayColumnCoding.data(fromDoubles: [Double.pi, -0.0]))
        #expect(EngineStateRecord(featureKey: EngineStateRecord.snapshotFeatureKey).meanPayload == Data())

        let writer = ModelContext(container)
        writer.insert(settlement)
        writer.insert(state)
        try writer.save()

        let reader = ModelContext(container)
        let fetched = try #require(try reader.fetch(FetchDescriptor<DailySettlement>()).first)
        #expect(fetched.contextLabels == ["LUTEAL", "ALTITUDE"])
        #expect(fetched.contextLabelsPayload == Data(#"["LUTEAL","ALTITUDE"]"#.utf8))
        let fetchedState = try #require(try reader.fetch(FetchDescriptor<EngineStateRecord>()).first)
        #expect(fetchedState.mean.map(\.bitPattern) == [Double(1.0).bitPattern])
        #expect(fetchedState.covariance.map(\.bitPattern) == [Double.pi.bitPattern, Double(-0.0).bitPattern])
    }
}
