import Foundation

/// The system's background-task assertion, one per pipeline pass (D9, 8 November 2026; the App's `PipelineBackgroundAssertions`
/// makes UIKit's `beginBackgroundTask` call).
///
/// The store is SQLite in the App Group container, and iOS ends an app that is suspended while it holds a lock on such a file
/// (`0xdead10cc`). Passes outlive the time they were started in on purpose: an observer's handler is answered after 20 s while
/// its settlement runs on, a BGTask is completed at its deadline while the pass holds its settlement, and the person can leave the
/// app in the middle of a replay. `PipelineGate` therefore begins an assertion for each pass it admits and ends it when the
/// pass is handed back, after the tasks the pass holds have ended (`PipelinePass.drain`), and when a pass taken is refused on
/// the second admission check. The assertion only asks iOS to keep the app running; the work is unchanged. When the system's
/// time runs out, the assertion ends itself (its expiration handler) and the pass runs on as before.
public protocol PipelineAssertionProviding: Sendable {
    /// Begins one assertion named `name`; nil when the system grants none. Called on the gate's executor, not the main actor.
    func beginAssertion(named name: String) -> (any PipelineAssertion)?
}

/// One assertion: `end()` ends it once; later calls, and a call after the system's expiration ended it, do nothing.
public protocol PipelineAssertion: Sendable {
    func end()
}
