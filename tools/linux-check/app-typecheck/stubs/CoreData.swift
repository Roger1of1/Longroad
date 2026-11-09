// CoreData stub (iOS 26 SDK shapes, the subset StorageTests names: the schema and store-fixture tests read the managed object
// model SwiftData makes and a store's metadata) for Linux type-checking (build-tests.sh). SwiftData declares
// `NSManagedObjectModel.makeManagedObjectModel(for:)` in the SDK; here it sits in this file, which imports the SwiftData stub,
// because the SwiftData stub is emitted first and cannot import this module. The properties are read-only here; in the SDK most
// are read-write.
import Foundation
import SwiftData

public enum NSAttributeType: UInt, @unchecked Sendable {
    case undefinedAttributeType = 0
    case integer16AttributeType = 100
    case integer32AttributeType = 200
    case integer64AttributeType = 300
    case decimalAttributeType = 400
    case doubleAttributeType = 500
    case floatAttributeType = 600
    case stringAttributeType = 700
    case booleanAttributeType = 800
    case dateAttributeType = 900
    case binaryDataAttributeType = 1000
    case UUIDAttributeType = 1100
    case URIAttributeType = 1200
    case transformableAttributeType = 1800
    case objectIDAttributeType = 2000
    case compositeAttributeType = 2100
}

open class NSPropertyDescription: NSObject {
    open var name: String { "" }
    open var isOptional: Bool { false }
    open var versionHash: Data { Data() }
    open var versionHashModifier: String? { nil }
}

// Fetch indexes (iOS 11 and later; what SwiftData's `#Index` becomes): `SchemaV6Tests` reads them from the managed object model.
public enum NSFetchIndexElementType: UInt, @unchecked Sendable {
    case binary = 0
    case rTree = 1
}

open class NSFetchIndexElementDescription: NSObject {
    public init(property: NSPropertyDescription, collationType: NSFetchIndexElementType) {}
    open var property: NSPropertyDescription? { nil }
    open var propertyName: String? { nil }
    open var collationType: NSFetchIndexElementType { .binary }
    open var isAscending: Bool { true }
}

open class NSFetchIndexDescription: NSObject {
    public init(name: String, elements: [NSFetchIndexElementDescription]?) {}
    open var name: String { "" }
    open var elements: [NSFetchIndexElementDescription] { [] }
}

open class NSAttributeDescription: NSPropertyDescription {
    open var attributeType: NSAttributeType { .undefinedAttributeType }
    open var attributeValueClassName: String? { nil }
    open var valueTransformerName: String? { nil }
    open var allowsExternalBinaryDataStorage: Bool { false }
}

open class NSEntityDescription: NSObject {
    open var name: String? { nil }
    open var versionHash: Data { Data() }
    open var attributesByName: [String: NSAttributeDescription] { [:] }
    open var propertiesByName: [String: NSPropertyDescription] { [:] }
    open var indexes: [NSFetchIndexDescription] { [] }
}

open class NSManagedObjectModel: NSObject {
    open var entities: [NSEntityDescription] { [] }
    open var entitiesByName: [String: NSEntityDescription] { [:] }
    open var entityVersionHashesByName: [String: Data] { [:] }
    open func isConfiguration(withName configuration: String?, compatibleWithStoreMetadata metadata: [String: Any]) -> Bool { false }
}

extension NSManagedObjectModel {
    public static func makeManagedObjectModel(for types: [any PersistentModel.Type]) -> NSManagedObjectModel? { nil }
}

public let NSStoreModelVersionHashesKey: String = "NSStoreModelVersionHashes"

open class NSPersistentStore: NSObject {
    public struct StoreType: Hashable, @unchecked Sendable {
        public let rawValue: String
        public init(rawValue: String) { self.rawValue = rawValue }
        public static let sqlite = StoreType(rawValue: "SQLite")
        public static let binary = StoreType(rawValue: "Binary")
        public static let inMemory = StoreType(rawValue: "InMemory")
    }
}

open class NSPersistentStoreCoordinator: NSObject {
    open class func metadataForPersistentStore(
        type storeType: NSPersistentStore.StoreType, at url: URL, options: [AnyHashable: Any]? = nil
    ) throws -> [String: Any] { [:] }
}
