import AppCore
import Foundation
import os
import UIKit

/// `PipelineAssertionProviding` in production (D9, 8 November 2026): UIKit's background-task assertion for each pipeline pass,
/// begun when the gate admits the pass and ended when the pass is handed back (`PipelineGate`), so the store in the App Group
/// container is not written after the app's granted time ends without the system knowing (`0xdead10cc`). Covers the HealthKit
/// observer's settlement after its handler was answered, the BGTask's settlement after the task was completed, and a foreground
/// pass the person leaves. `beginBackgroundTask(withName:expirationHandler:)` and `endBackgroundTask(_:)` are nonisolated and
/// `UIApplication` is Sendable, so the gate's actor calls them directly (as `DataJobBackgroundAdapter` notes). When the system's
/// time runs out, the expiration handler ends the assertion (logged); the pass runs on as it always did.
struct PipelineBackgroundAssertions: PipelineAssertionProviding {
    private let application: UIApplication

    @MainActor
    init() {
        application = UIApplication.shared
    }

    func beginAssertion(named name: String) -> (any PipelineAssertion)? {
        let assertion = UIKitBackgroundAssertion(application: application)
        let identifier = application.beginBackgroundTask(withName: name) {
            Logger(subsystem: "com.longroad.app", category: "bg-task")
                .notice("The background time ran out while a pipeline pass was in flight; it runs on without the assertion")
            assertion.end()
        }
        guard identifier != .invalid else { return nil }
        assertion.attach(identifier)
        return assertion
    }
}
