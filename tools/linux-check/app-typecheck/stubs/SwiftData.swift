// SwiftData stand-in. Its declarations are what the type check compiles Storage and everything above it against; since 28 December
// 2026 it also works, in memory, so that the tests of those packages run on Linux (../../app-tests). The `@Model`, `@Attribute` and
// `@ModelActor` macros are expanded by prep-storage.py into the members and conformances the real macros synthesize.
//
// Not the real store: nothing is written to a file (a store's file holds the name of its rows), nothing migrates, no unique column is
// held, no change history is kept, and an object handed to another context is the same object. StorageTests stay the Mac's.
import Foundation

public protocol PersistentModel: AnyObject, Hashable, Identifiable {
    var persistentModelID: PersistentIdentifier { get }
    var modelContext: ModelContext? { get }
}
extension PersistentModel {
    public static func == (lhs: Self, rhs: Self) -> Bool { lhs === rhs }
    public func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
    public var id: PersistentIdentifier { persistentModelID }
    public var persistentModelID: PersistentIdentifier { PersistentIdentifier(raw: UInt(bitPattern: ObjectIdentifier(self).hashValue)) }
    public var modelContext: ModelContext? { nil }
}

public struct PersistentIdentifier: Hashable, Sendable, Codable, Comparable {
    let raw: UInt
    public static func < (a: Self, b: Self) -> Bool { a.raw < b.raw }
}

public protocol ModelExecutor: AnyObject, Sendable {}
public protocol SerialModelExecutor: ModelExecutor, SerialExecutor {}
public final class DefaultSerialModelExecutor: SerialModelExecutor, @unchecked Sendable {
    public let modelContext: ModelContext
    public init(modelContext: ModelContext) { self.modelContext = modelContext }
    public func enqueue(_ job: consuming ExecutorJob) {}
    public func asUnownedSerialExecutor() -> UnownedSerialExecutor { fatalError() }
}

public protocol ModelActor: Actor {
    nonisolated var modelContainer: ModelContainer { get }
    nonisolated var modelExecutor: any ModelExecutor { get }
}
extension ModelActor {
    public var modelContext: ModelContext { (modelExecutor as! DefaultSerialModelExecutor).modelContext }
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
    public init(_ types: [any PersistentModel.Type], version: Version = Version(1, 0, 0)) { self.version = version }
    public convenience init(versionedSchema: any VersionedSchema.Type) { self.init(versionedSchema.models, version: versionedSchema.versionIdentifier) }
    public let version: Version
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
    public let url: URL
    public let isStoredInMemoryOnly: Bool
    public let allowsSave: Bool
    public let cloudKitDatabase: CloudKitDatabase
    public init(_ name: String? = nil, schema: Schema? = nil, url: URL, allowsSave: Bool = true, cloudKitDatabase: CloudKitDatabase = .automatic) {
        self.url = url; isStoredInMemoryOnly = false; self.allowsSave = allowsSave; self.cloudKitDatabase = cloudKitDatabase
    }
    public init(_ name: String? = nil, schema: Schema? = nil, isStoredInMemoryOnly: Bool = false, allowsSave: Bool = true, groupContainer: GroupContainer = .automatic, cloudKitDatabase: CloudKitDatabase = .automatic) {
        url = URL(fileURLWithPath: "/dev/null"); self.isStoredInMemoryOnly = isStoredInMemoryOnly; self.allowsSave = allowsSave; self.cloudKitDatabase = cloudKitDatabase
    }
    public init(schema: Schema? = nil, isStoredInMemoryOnly: Bool = false, allowsSave: Bool = true) {
        self.init(nil, schema: schema, isStoredInMemoryOnly: isStoredInMemoryOnly, allowsSave: allowsSave, groupContainer: .automatic, cloudKitDatabase: .automatic)
    }
    // Not Equatable in the SDK (SchemaTests compares descriptions for that reason), so not here either.
    public struct CloudKitDatabase: Sendable {
        let name: String
        public static let automatic = CloudKitDatabase(name: "automatic")
        public static let none = CloudKitDatabase(name: "none")
        public static func `private`(_ s: String) -> CloudKitDatabase { CloudKitDatabase(name: s) }
    }
    public struct GroupContainer: Hashable, Sendable {
        public static let automatic = GroupContainer()
        public static let none = GroupContainer()
        public static func identifier(_ s: String) -> GroupContainer { GroupContainer() }
    }
    public static func == (a: Self, b: Self) -> Bool { a.url == b.url && a.isStoredInMemoryOnly == b.isStoredInMemoryOnly }
    public func hash(into hasher: inout Hasher) { hasher.combine(url) }
}

/// The rows of one store: in memory, one per container, or one per file for as long as the process lives.
final class Rows: @unchecked Sendable {
    let lock = NSRecursiveLock()
    var saved: [ObjectIdentifier: [any PersistentModel]] = [:]
    nonisolated(unsafe) static var files: [String: Rows] = [:]
    static let filesLock = NSLock()
    /// The file holds the name of its rows, so that a copy of the file (lr-inspect copies a store before it reads it) has them too.
    static func at(_ url: URL) throws -> Rows {
        try filesLock.withLock {
            let marker = "longroad-rows:"
            if let name = try? String(contentsOf: url, encoding: .utf8), name.hasPrefix(marker), let known = files[name] { return known }
            let name = marker + UUID().uuidString
            try Data(name.utf8).write(to: url)
            let rows = Rows()
            files[name] = rows
            return rows
        }
    }
}

public final class ModelContainer: @unchecked Sendable {
    let rows: Rows
    public let schema: Schema
    public let migrationPlan: (any SchemaMigrationPlan.Type)?
    public let configurations: Set<ModelConfiguration>
    var allowsSave: Bool { configurations.allSatisfy(\.allowsSave) }
    public init(for givenSchema: Schema, migrationPlan: (any SchemaMigrationPlan.Type)? = nil, configurations: [ModelConfiguration] = []) throws {
        schema = givenSchema; self.migrationPlan = migrationPlan; self.configurations = Set(configurations)
        if let configuration = configurations.first, !configuration.isStoredInMemoryOnly { rows = try Rows.at(configuration.url) } else { rows = Rows() }
    }
    public convenience init(for givenSchema: Schema, migrationPlan: (any SchemaMigrationPlan.Type)? = nil, configurations: ModelConfiguration...) throws { try self.init(for: givenSchema, migrationPlan: migrationPlan, configurations: configurations) }
    public convenience init(for forTypes: any PersistentModel.Type..., migrationPlan: (any SchemaMigrationPlan.Type)? = nil, configurations: ModelConfiguration...) throws { try self.init(for: Schema(forTypes), migrationPlan: migrationPlan, configurations: configurations) }
    @MainActor public lazy var mainContext: ModelContext = ModelContext(self)
    public func deleteAllData() { rows.lock.withLock { rows.saved = [:] } }
}

/// One object per row, shared by every context of the container; inserts and deletes stay with the context until it saves.
public class ModelContext: @unchecked Sendable {
    public let container: ModelContainer
    public var autosaveEnabled: Bool = true
    private var inserted: [any PersistentModel] = []
    private var deleted: Set<ObjectIdentifier> = []
    public init(_ container: ModelContainer) { self.container = container }
    public var hasChanges: Bool { !inserted.isEmpty || !deleted.isEmpty }
    public func insert<T: PersistentModel>(_ model: T) { inserted.append(model) }
    public func delete<T: PersistentModel>(_ model: T) {
        if let index = inserted.firstIndex(where: { $0 === model }) { inserted.remove(at: index) } else { deleted.insert(ObjectIdentifier(model)) }
    }
    public func delete<T: PersistentModel>(model: T.Type, where predicate: Predicate<T>? = nil, includeSubclasses: Bool = true) throws {
        for row in try fetch(FetchDescriptor<T>(predicate: predicate)) { delete(row) }
    }
    public func save() throws {
        guard container.allowsSave else { throw CocoaError(.fileWriteNoPermission) }
        container.rows.lock.withLock {
            for row in inserted { container.rows.saved[ObjectIdentifier(type(of: row)), default: []].append(row) }
            if !deleted.isEmpty { for key in container.rows.saved.keys { container.rows.saved[key]?.removeAll { deleted.contains(ObjectIdentifier($0)) } } }
        }
        inserted = []; deleted = []
    }
    public func rollback() { inserted = []; deleted = [] }
    public func fetch<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws -> [T] {
        let saved: [any PersistentModel] = container.rows.lock.withLock { container.rows.saved[ObjectIdentifier(T.self)] ?? [] }
        var rows: [T] = (saved.filter { !deleted.contains(ObjectIdentifier($0)) } + inserted).compactMap { $0 as? T }
        if let predicate = descriptor.predicate { rows = try rows.filter { try predicate.evaluate($0) } }
        if !descriptor.sortBy.isEmpty {
            rows = rows.enumerated().sorted { a, b in
                for sort in descriptor.sortBy {
                    switch sort.compare(a.element, b.element) {
                    case .orderedAscending: return true
                    case .orderedDescending: return false
                    case .orderedSame: continue
                    }
                }
                return a.offset < b.offset
            }.map(\.element)
        }
        if let offset = descriptor.fetchOffset { rows = Array(rows.dropFirst(offset)) }
        if let limit = descriptor.fetchLimit, limit > 0 { rows = Array(rows.prefix(limit)) }
        return rows
    }
    public func fetchCount<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws -> Int { try fetch(descriptor).count }
    public func fetchIdentifiers<T: PersistentModel>(_ descriptor: FetchDescriptor<T>) throws -> [PersistentIdentifier] { try fetch(descriptor).map(\.persistentModelID) }
    public func enumerate<T: PersistentModel>(_ descriptor: FetchDescriptor<T>, batchSize: Int = 5000, allowEscapingMutations: Bool = false, block: (T) throws -> Void) throws { try fetch(descriptor).forEach(block) }
    public func transaction(block: () throws -> Void) throws { try block(); try save() }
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
