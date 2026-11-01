import Foundation
import os

/// One grant of the background refresh task (research BG-1, 1 November 2026): when the system started the handler, and the
/// system's expiration handler for it.
///
/// The app target's adapter makes one when the system launches the task and calls `expire(at:)` from the task's expiration
/// handler (`BackgroundTaskAdapter`). That handler may fire before the composition root exists (a cold launch still building),
/// so the expiration is kept here until the composition root attaches its recorder (`onExpiration`), which then records it at
/// once (`BackgroundRefreshStats.recordExpiration`). Either order records it exactly once. The recorder is called on whichever
/// thread delivers the second of the two, and must be quick: the system suspends the app soon after the expiration handler.
public final class BackgroundTaskGrant: Sendable {
    /// The task handler's entry.
    public let startedAt: Date

    private struct State: Sendable {
        var expiredAt: Date?
        var recorder: (@Sendable (Date) -> Void)?
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    public init(startedAt: Date) {
        self.startedAt = startedAt
    }

    /// The system's expiration handler fired at `date`. Only the first call counts.
    public func expire(at date: Date) {
        let recorder = state.withLock { state -> (@Sendable (Date) -> Void)? in
            guard state.expiredAt == nil else { return nil }
            state.expiredAt = date
            return state.recorder
        }
        recorder?(date)
    }

    /// Attaches the recorder of the expiration (the latest attached replaces an earlier one); called at once when the
    /// expiration came first.
    public func onExpiration(_ recorder: @escaping @Sendable (Date) -> Void) {
        let expiredAt = state.withLock { state -> Date? in
            state.recorder = recorder
            return state.expiredAt
        }
        if let expiredAt { recorder(expiredAt) }
    }
}
