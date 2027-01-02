// SwiftUI declarations of a text that changes by itself in a format of its own (iOS 18; 2 January 2027, `Widget/DrawnFigure/TextRates.swift`), as Apple's
// documentation declares them (developer.apple.com/documentation/swiftui/timedatasource and .../systemformatstyle/stopwatch). `DiscreteFormatStyle` and
// `Duration.TimeFormatStyle` are Foundation's own.

/// `struct TimeDataSource<Value>` (iOS 18), the sources this code names.
public struct TimeDataSource<Value>: Sendable {
    nonisolated init() {}
}

extension TimeDataSource where Value == Date {
    nonisolated public static var currentDate: TimeDataSource<Date> { TimeDataSource<Date>() }
}

extension TimeDataSource where Value == Duration {
    nonisolated public static func durationOffset(to date: Date) -> TimeDataSource<Duration> { TimeDataSource<Duration>() }
}

/// `enum SystemFormatStyle` (iOS 18), the style this code names.
public enum SystemFormatStyle: Sendable {
    public struct Stopwatch: DiscreteFormatStyle, Sendable {
        nonisolated public init(startingAt startDate: Date, showsHours: Bool = true, maxFieldCount: Int = 4, maxPrecision: Duration = .milliseconds(10)) {}
        nonisolated public func format(_ value: Date) -> AttributedString { AttributedString() }
        nonisolated public func discreteInput(before input: Date) -> Date? { nil }
        nonisolated public func discreteInput(after input: Date) -> Date? { nil }
    }
}

extension FormatStyle where Self == SystemFormatStyle.Stopwatch {
    nonisolated public static func stopwatch(startingAt startDate: Date, showsHours: Bool = true, maxFieldCount: Int = 4,
                                             maxPrecision: Duration = .milliseconds(10)) -> SystemFormatStyle.Stopwatch {
        SystemFormatStyle.Stopwatch(startingAt: startDate, showsHours: showsHours, maxFieldCount: maxFieldCount, maxPrecision: maxPrecision)
    }
}

extension Text {
    /// `init<V, F>(_ source: TimeDataSource<V>, format: F)` (iOS 18), for a style that marks its fields ...
    nonisolated public init<V, F>(_ source: TimeDataSource<V>, format: F)
        where V == F.FormatInput, F: DiscreteFormatStyle, F.FormatOutput == AttributedString { self.init(verbatim: "") }

    /// ... and for one that gives a plain string.
    @_disfavoredOverload
    nonisolated public init<V, F>(_ source: TimeDataSource<V>, format: F)
        where V == F.FormatInput, F: DiscreteFormatStyle, F.FormatOutput == String { self.init(verbatim: "") }
}
