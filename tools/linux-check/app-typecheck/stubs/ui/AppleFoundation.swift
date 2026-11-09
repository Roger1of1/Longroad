// Darwin-only Foundation localization surface that swift-corelibs-foundation lacks (String(localized:), LocalizationValue,
// LocalizedStringResource). Re-exported by the CoreGraphics and AppIntents stubs. Interpolation overloads follow the SDK:
// strings, integers, floating point, AttributedString, LocalizedStringResource and FormatStyle values; anything else is an error.
@_exported import Foundation

/// CoreFoundation's time interval (s), which Darwin's Foundation re-exports (the Metal and QuartzCore stubs name it).
public typealias CFTimeInterval = Double

extension String {
    public struct LocalizationValue: Equatable, Sendable, ExpressibleByStringInterpolation, Codable {
        public init(stringLiteral value: String) {}
        public init(_ value: String) {}
        public init(stringInterpolation: StringInterpolation) {}
        public struct StringInterpolation: StringInterpolationProtocol {
            public init(literalCapacity: Int, interpolationCount: Int) {}
            public mutating func appendLiteral(_ literal: String) {}
            public mutating func appendInterpolation(_ string: String) {}
            public mutating func appendInterpolation(_ value: Int) {}
            public mutating func appendInterpolation(_ value: Int8) {}
            public mutating func appendInterpolation(_ value: Int16) {}
            public mutating func appendInterpolation(_ value: Int32) {}
            public mutating func appendInterpolation(_ value: Int64) {}
            public mutating func appendInterpolation(_ value: UInt) {}
            public mutating func appendInterpolation(_ value: UInt8) {}
            public mutating func appendInterpolation(_ value: UInt16) {}
            public mutating func appendInterpolation(_ value: UInt32) {}
            public mutating func appendInterpolation(_ value: UInt64) {}
            public mutating func appendInterpolation(_ value: Double) {}
            public mutating func appendInterpolation(_ value: Float) {}
            public mutating func appendInterpolation(_ value: AttributedString) {}
            public mutating func appendInterpolation(_ value: LocalizedStringResource) {}
            public mutating func appendInterpolation<Subject: ReferenceConvertible>(_ subject: Subject, formatter: Formatter? = nil) {}
            public mutating func appendInterpolation<Subject: NSObject>(_ subject: Subject, formatter: Formatter? = nil) {}
            public mutating func appendInterpolation<F: FormatStyle>(_ input: F.FormatInput, format: F) where F.FormatOutput == String {}
        }
    }

    public init(localized keyAndValue: String.LocalizationValue, table: String? = nil, bundle: Bundle? = nil, locale: Locale = .current, comment: StaticString? = nil) { self.init() }
    public init(localized key: StaticString, defaultValue: String.LocalizationValue, table: String? = nil, bundle: Bundle? = nil, locale: Locale = .current, comment: StaticString? = nil) { self.init() }
    public init(localized resource: LocalizedStringResource) { self.init() }
}

public protocol CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource { get }
}

public struct LocalizedStringResource: Equatable, Sendable, ExpressibleByStringInterpolation, Codable, CustomLocalizedStringResourceConvertible {
    public typealias StringInterpolation = String.LocalizationValue.StringInterpolation
    public enum BundleDescription: Sendable, Equatable, Codable {
        case main
        case forClass(String)
        case atURL(URL)
    }
    public init(stringLiteral value: String) { key = value }
    public init(stringInterpolation: String.LocalizationValue.StringInterpolation) { key = "" }
    public init(_ keyAndValue: String.LocalizationValue, table: String? = nil, locale: Locale = .current, bundle: BundleDescription = .main, comment: StaticString? = nil) { key = "" }
    public init(_ key: StaticString, defaultValue: String.LocalizationValue, table: String? = nil, locale: Locale = .current, bundle: BundleDescription = .main, comment: StaticString? = nil) { self.key = "" }
    public var key: String
    public var locale: Locale { .current }
    public var table: String? { nil }
    public var localizedStringResource: LocalizedStringResource { self }
    public static func == (a: Self, b: Self) -> Bool { a.key == b.key }
    public init(from decoder: any Decoder) throws { key = "" }
    public func encode(to encoder: any Encoder) throws {}
}

extension URL {
    public func startAccessingSecurityScopedResource() -> Bool { false }
    public func stopAccessingSecurityScopedResource() {}
}

// The App Group container (Storage's store location; build-tests.sh checks Storage's bodies).
extension FileManager {
    public func containerURL(forSecurityApplicationGroupIdentifier groupIdentifier: String) -> URL? { nil }
}

// Power and heat (ProcessInfo on Darwin; swift-corelibs-foundation has neither).
extension ProcessInfo {
    public enum ThermalState: Int, @unchecked Sendable { case nominal = 0, fair = 1, serious = 2, critical = 3 }
    public var thermalState: ProcessInfo.ThermalState { .nominal }
    public var isLowPowerModeEnabled: Bool { false }
    public class var thermalStateDidChangeNotification: NSNotification.Name { NSNotification.Name("NSProcessInfoThermalStateDidChangeNotification") }
}

extension NSNotification.Name {
    public static let NSProcessInfoPowerStateDidChange = NSNotification.Name("NSProcessInfoPowerStateDidChangeNotification")
}

extension NotificationCenter {
    public struct Notifications: AsyncSequence, Sendable {
        public typealias Element = Notification
        public struct AsyncIterator: AsyncIteratorProtocol {
            public mutating func next() async -> Notification? { nil }
        }
        public func makeAsyncIterator() -> AsyncIterator { AsyncIterator() }
    }
    public func notifications(named name: Notification.Name, object: AnyObject? = nil) -> NotificationCenter.Notifications { Notifications() }
}
