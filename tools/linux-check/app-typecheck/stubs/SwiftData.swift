// SwiftData stub (declaration level) for compiling Storage's public API on Linux. The `@Model`, `@Attribute` and `@ModelActor`
// macros are expanded by tools in build.sh (prep-storage.py) into the members and conformances the real macros synthesize; so is
// `#Index` (iOS 18 and later, schema 6.0.0), into a static property holding the key paths it names, so they are type-checked.
// A macro cannot be declared here without its compiler plugin, which only Xcode ships.
import Foundation

public protocol PersistentModel: AnyObject, Hashable, Identifiable {
    var persistentModelID: PersistentIdentifier { get }
    var modelContext: ModelContext? { get }
}
extension PersistentModel {
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs === rhs }
    public func hash(into hasher: inout Hasher) {}
    public var id: PersistentIdentifier { persistentModelID }
    public var persistentModelID: PersistentIdentifier { PersistentIdentifier() }
    public var modelContext: ModelContext? { nil }
}

public struct PersistentIdentifier: Hashable, Sendable, Codable, Comparable {
    public static func < (a: Self, b: Self) -> Bool { false }
}

public protocol ModelExecutor: AnyObject, Sendable {}
public protocol SerialModelExecutor: ModelExecutor, SerialExecutor {}
public final class DefaultSerialModelExecutor: SerialModelExecutor, @unchecked Sendable {
    public init(modelContext: ModelContext) {}
    public func enqueue(_ job: consuming ExecutorJob) {}
    public func asUnownedSerialExecutor() -> UnownedSerialExecutor { fatalError() }
}

public protocol ModelActor: Actor {
    nonisolated var modelContainer: ModelContainer { get }
    nonisolated var modelExecutor: any ModelExecutor { get }
}
extension ModelActor {
    public var modelContext: ModelContext { fatalError() }
}

public final class Schema: @unchecked Sendable {
    public struct Version: Hashable, Sendable, Codable, Comparable, CustomStringConvertible {
        public init(_ major: Int, _ minor: Int, _ patch: Int) { self.major = major; self.minor = minor; self.patch = patch }
        public let major: Int
        public let minor: Int
        public let patch: Int
        public var description: String { "\(major).\(minor).\(patch)" }
        public static func < (a: Self, b: Self) -> Bool { (a.major, a.minor, a.patch) < (b.major, b.minor, b.patch) }
    }
    public init(_ types: [any PersistentModel.Type], version: Version = Version(1, 0, 0)) {}
    public convenience init(versionedSchema: any VersionedSchema.Type) { self.init([]) }
    public var version: Version { Version(1, 0, 0) }
    // What the schema tests read (StorageTests, build-tests.sh).
    public var entities: [Entity] { [] }
    public var entitiesByName: [String: Entity] { [:] }
    public static func entityName(for type: any PersistentModel.Type) -> String { "" }
    public final class Entity: Hashable, @unchecked Sendable {
        public var name: String { "" }
        public var properties: [any SchemaProperty] { [] }
        public var attributes: Set<Attribute> { [] }
        public var attributesByName: [String: Attribute] { [:] }
        public var relationships: Set<Relationship> { [] }
        public var relationshipsByName: [String: Relationship] { [:] }
        public var superentityName: String? { nil }
        public var uniquenessConstraints: [[String]] { [] }
        public var indices: [[String]] { [] }
        public static func == (a: Entity, b: Entity) -> Bool { a === b }
        public func hash(into hasher: inout Hasher) {}
    }
    public final class Attribute: SchemaProperty, Hashable, @unchecked Sendable {
        public struct Option: Hashable, Sendable {}
        public var name: String { "" }
        public var valueType: any Any.Type { Any.self }
        public var isOptional: Bool { false }
        public var options: [Option] { [] }
        public var isUnique: Bool { false }
        public var isTransient: Bool { false }
        public static func == (a: Attribute, b: Attribute) -> Bool { a === b }
        public func hash(into hasher: inout Hasher) {}
    }
    public final class Relationship: SchemaProperty, Hashable, @unchecked Sendable {
        public var name: String { "" }
        public static func == (a: Relationship, b: Relationship) -> Bool { a === b }
        public func hash(into hasher: inout Hasher) {}
    }
}

public protocol SchemaProperty: AnyObject {
    var name: String { get }
}

public protocol VersionedSchema {
    static var versionIdentifier: Schema.Version { get }
    static var models: [any PersistentModel.Type] { get }
}

public enum MigrationStage: @unchecked Sendable {
    case lightweight(fromVersion: any VersionedSchema.Type, toVersion: any VersionedSchema.Type)
    case custom(fromVersion: any VersionedSchema.Type, toVersion: any VersionedSchema.Type, willMigrate: ((ModelContext) throws -> Void)?, didMigrate: ((ModelContext) throws -> Void)?)
}

public protocol SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { get }
    static var stages: [MigrationStage] { get }
}

public struct ModelConfiguration: Hashable, @unchecked Sendable {
    public init(_ name: String? = nil, schema: Schema? = nil, url: URL, allowsSave: Bool = true, cloudKitDatabase: CloudKitDatabase = .automatic) {}
    public init(_ name: String? = nil, schema: Schema? = nil, isStoredInMemoryOnly: Bool = false, allowsSave: Bool = true, groupContainer: GroupContainer = .automatic, cloudKitDatabase: CloudKitDatabase = .automatic) {}
    public init(schema: Schema? = nil, isStoredInMemoryOnly: Bool = false, allowsSave: Bool = true) {}
    public var url: URL { URL(fileURLWithPath: "/") }
    public var isStoredInMemoryOnly: Bool { false }
    public var cloudKitDatabase: CloudKitDatabase { .automatic }
    // Not Equatable in the SDK (SchemaTests compares descriptions for that reason), so not here either.
    public struct CloudKitDatabase: Sendable {
        public static let automatic = CloudKitDatabase()
        public static let none = CloudKitDatabase()
        public static func `private`(_ s: String) -> CloudKitDatabase { CloudKitDatabase() }
    }
    public struct GroupContainer: Hashable, Sendable {
        public static let automatic = GroupContainer()
        public static let none = GroupContainer()
        public static func identifier(_ s: String) -> GroupContainer { GroupContainer() }
    }
    public static func == (a: Self, b: Self) -> Bool { true }
    public func hash(into hasher: inout Hasher) {}
}

public final class ModelContainer: @unchecked Sendable {
    public init(for givenSchema: Schema, migrationPlan: (any SchemaMigrationPlan.Type)? = nil, configurations: [ModelConfiguration] = []) throws {}
    public convenience init(for givenSchema: Schema, migrationPlan: (any SchemaMigrationPlan.Type)? = nil, configurations: ModelConfiguration...) throws { try self.init(for: givenSchema, migrationPlan: migrationPlan, configurations: []) }
    public convenience init(for forTypes: any PersistentModel.Type..., migrationPlan: (any SchemaMigrationPlan.Type)? = nil, configurations: ModelConfiguration...) throws { try self.init(for: Schema([]), migrationPlan: migrationPlan, configurations: []) }
    public var schema: Schema { Schema([]) }
    public var migrationPlan: (any SchemaMigrationPlan.Type)? { nil }
    public var configurations: Set<ModelConfiguration> { [] }
    @MainActor public var mainContext: ModelContext { fatalError() }
    public func deleteAllData() {}
}

public class ModelContext: @unchecked Sendable {
    public init(_ container: ModelContainer) {}
    public var container: ModelContainer { fatalError() }
    public var autosaveEnabled: Bool = true
    public var hasChanges: Bool { false }
    public func insert<T: PersistentModel>(_ model: T) {}
    public func delete<T: PersistentModel>(_ model: T) {}
    public func delete<T: PersistentModel>(model: T.Type, where predicate: Predicate<T>? = nil, includeSubclasses: Bool = true) throws {}
    public func save() throws {}
    public func rollback() {}
    public func fetch<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws -> [T] { [] }
    public func fetchCount<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws -> Int { 0 }
    public func fetchIdentifiers<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws -> [PersistentIdentifier] { [] }
    public func enumerate<T: PersistentModel>(_ descriptor: FetchDescriptor<T>, batchSize: Int = 5000, allowEscapingMutations: Bool = false, block: (T) throws -> Void) throws {}
    public func transaction(block: () throws -> Void) throws {}
    public func model(for persistentModelID: PersistentIdentifier) -> any PersistentModel { fatalError() }
    public func fetchHistory<T: HistoryTransaction>(_ descriptor: HistoryDescriptor<T>) throws -> [T] { [] }
    public func deleteHistory<T: HistoryTransaction>(_ descriptor: HistoryDescriptor<T>) throws {}
}

public struct FetchDescriptor<T: PersistentModel>: @unchecked Sendable {
    public var predicate: Predicate<T>?
    public var sortBy: [SortDescriptor<T>]
    public var fetchLimit: Int?
    public var fetchOffset: Int?
    public var includePendingChanges: Bool = true
    public var propertiesToFetch: [PartialKeyPath<T>] = []
    public var relationshipKeyPathsForPrefetching: [PartialKeyPath<T>] = []
    public init(predicate: Predicate<T>? = nil, sortBy: [SortDescriptor<T>] = []) { self.predicate = predicate; self.sortBy = sortBy }
}

// Persistent history (iOS 18 / macOS 15): what the store's change-history deletion uses.
public protocol HistoryTransaction {}
public struct DefaultHistoryTransaction: HistoryTransaction {
    public var timestamp: Date { Date() }
}
public struct HistoryDescriptor<T: HistoryTransaction> {
    public var predicate: Predicate<T>?
    public var fetchLimit: Int?
    public init(predicate: Predicate<T>? = nil) { self.predicate = predicate }
}
