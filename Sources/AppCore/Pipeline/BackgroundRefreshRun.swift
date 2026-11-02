import Foundation

/// One background refresh the system granted (research BG-1, 1 November 2026), as `BackgroundRefreshStats` keeps it: when it
/// started, how late after the requested earliest begin date, how much time it used, whether the system's expiration handler
/// fired, how it ended and which steps lacked time.
///
/// Stored as JSON in the App Group (`AppCoreConstants.Diagnostics.backgroundRefreshStatsKey`). The ending and the steps are kept
/// as their raw values (`BackgroundRefreshResult.Ending`, `PipelineStep`), so a record written by a later version with a new
/// case still decodes. The diagnostics report shows the start only as its local day and as the delay after the request: the
/// report has no time finer than a day (`DiagnosticsReportBuilder`).
public struct BackgroundRefreshRun: Sendable, Equatable, Codable {
    /// When the system granted the run: the task handler's entry.
    public var startedAt: Date
    /// The local day of `startedAt` (`yyyy-MM-dd`), the only form of the start the report shows.
    public var day: String
    /// Seconds from the requested earliest begin date to the grant; nil when no request is known (none recorded since this
    /// record began, or a request submitted after the grant).
    public var afterRequest: TimeInterval?
    /// Seconds from the grant to the end of the handler's work; nil = not finished (still running, or suspended or ended).
    public var secondsUsed: TimeInterval?
    /// How the run ended (`BackgroundRefreshResult.Ending.rawValue`); nil = not finished.
    public var ending: String?
    /// Seconds from the grant to the system's expiration handler; nil = it did not fire.
    public var expiredAfter: TimeInterval?
    /// Steps not started for lack of time (`PipelineStep.rawValue`), in their order.
    public var skipped: [String]
    /// Steps that ran past the time they had (`PipelineStep.rawValue`), in their order.
    public var pastLimit: [String]

    public init(
        startedAt: Date, day: String, afterRequest: TimeInterval? = nil, secondsUsed: TimeInterval? = nil, ending: String? = nil,
        expiredAfter: TimeInterval? = nil, skipped: [String] = [], pastLimit: [String] = []
    ) {
        self.startedAt = startedAt
        self.day = day
        self.afterRequest = afterRequest
        self.secondsUsed = secondsUsed
        self.ending = ending
        self.expiredAfter = expiredAfter
        self.skipped = skipped
        self.pastLimit = pastLimit
    }

    /// The system's expiration handler fired for this run.
    public var expired: Bool { expiredAfter != nil }

    /// The run is this grant: the same start within a millisecond (the JSON round trip of a `Date` is not relied on to be exact).
    func isGrant(startedAt date: Date) -> Bool {
        abs(startedAt.timeIntervalSince(date)) < 0.001
    }
}
