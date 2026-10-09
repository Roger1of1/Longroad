// 云端 Linux 自查用的 `os` 替身（tools/linux-check/run.sh 放进工作树的 Sources/os/）：Linux 没有 os 模块，而 HealthKitSource 里
// HealthKit 之外只用到它的 `Logger` 与 `privacy:` 插值。这里什么也不记，只为让 HealthKitSource 与它的测试在 Linux 上编、跑
//（HealthKit 本身都在 `#if canImport(HealthKit)` 里，Linux 上编不进来，那几个文件的测试同样跳过）。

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
