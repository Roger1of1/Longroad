// 云端 Linux 自查用的 `os` 替身（tools/linux-check/run.sh 放进工作树的 Sources/os/）：Linux 没有 os 模块，而 HealthKitSource 里
// HealthKit 之外只用到它的 `Logger` 与 `privacy:` 插值。这里什么也不记，只为让 HealthKitSource 与它的测试在 Linux 上编、跑
//（HealthKit 本身都在 `#if canImport(HealthKit)` 里，Linux 上编不进来，那几个文件的测试同样跳过）。
// Since research BG-1 (1 November 2026) it also stands in for `OSSignposter` (end of the file).

public struct OSLogPrivacy: Sendable {
    public static let `public` = OSLogPrivacy()
    public static let `private` = OSLogPrivacy()
    public static let auto = OSLogPrivacy()
}

public struct OSLogInterpolation: StringInterpolationProtocol {
    public init(literalCapacity: Int, interpolationCount: Int) {}
    public mutating func appendLiteral(_ literal: String) {}
    public mutating func appendInterpolation<T>(_ value: @autoclosure @escaping () -> T, privacy: OSLogPrivacy = .auto) {}
}

public struct OSLogMessage: ExpressibleByStringInterpolation {
    public init(stringLiteral value: String) {}
    public init(stringInterpolation: OSLogInterpolation) {}
}

public struct Logger: Sendable {
    public init(subsystem: String, category: String) {}
    public func debug(_ message: OSLogMessage) {}
    public func info(_ message: OSLogMessage) {}
    public func notice(_ message: OSLogMessage) {}
    public func warning(_ message: OSLogMessage) {}
    public func error(_ message: OSLogMessage) {}
    public func fault(_ message: OSLogMessage) {}
}

// Signposts (research BG-1, 1 November 2026): HealthKitSource marks its reads with an `OSSignposter` (`HealthKitSignposts`). The
// stand-in records nothing, as `Logger` above; the signatures follow the SDK, so a call that compiles here compiles on the Mac.

public struct OSSignpostID: Sendable, Equatable {
    public static let exclusive = OSSignpostID()
    public static let invalid = OSSignpostID()
    public static let null = OSSignpostID()
}

public final class OSSignpostIntervalState: Sendable {
    static let shared = OSSignpostIntervalState()
}

public typealias SignpostMetadata = OSLogMessage

public struct OSSignposter: Sendable {
    public static let disabled = OSSignposter()
    public init() {}
    public init(subsystem: String, category: String) {}
    public init(logger: Logger) {}
    public var isEnabled: Bool { false }
    public func makeSignpostID() -> OSSignpostID { .exclusive }
    public func makeSignpostID(from object: AnyObject) -> OSSignpostID { .exclusive }
    public func emitEvent(_ name: StaticString, id: OSSignpostID = .exclusive) {}
    public func emitEvent(_ name: StaticString, id: OSSignpostID = .exclusive, _ message: SignpostMetadata) {}
    public func beginInterval(_ name: StaticString, id: OSSignpostID = .exclusive) -> OSSignpostIntervalState { .shared }
    public func beginInterval(
        _ name: StaticString, id: OSSignpostID = .exclusive, _ message: SignpostMetadata
    ) -> OSSignpostIntervalState { .shared }
    public func endInterval(_ name: StaticString, _ state: OSSignpostIntervalState) {}
    public func endInterval(_ name: StaticString, _ state: OSSignpostIntervalState, _ message: SignpostMetadata) {}
    public func withIntervalSignpost<T>(
        _ name: StaticString, id: OSSignpostID = .exclusive, around task: () throws -> T
    ) rethrows -> T { try task() }
}
