import AppCore
import Foundation
import UIKit

/// One `beginBackgroundTask` assertion, ended once (by its owner, or by its own expiration handler). The identifier arrives after
/// `beginBackgroundTask` returns; an end asked for before that is carried out when it arrives. Shared by the data jobs
/// (`DataJobBackgroundAdapter`, BG-2) and the pipeline passes (`PipelineBackgroundAssertions`, D9).
final class UIKitBackgroundAssertion: DataJobBackgroundAssertion, PipelineAssertion, @unchecked Sendable {
    private let application: UIApplication
    private let lock = NSLock()
    private var identifier: UIBackgroundTaskIdentifier?
    private var ended = false

    init(application: UIApplication) {
        self.application = application
    }

    func attach(_ identifier: UIBackgroundTaskIdentifier) {
        lock.lock()
        defer { lock.unlock() }
        if ended {
            application.endBackgroundTask(identifier)
        } else {
            self.identifier = identifier
        }
    }

    func end() {
        lock.lock()
        defer { lock.unlock() }
        guard !ended else { return }
        ended = true
        if let identifier {
            application.endBackgroundTask(identifier)
        }
    }
}
