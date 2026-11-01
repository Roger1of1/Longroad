import AppCore
import BackgroundTasks
import Foundation
import UIKit

/// `DataJobBackgroundProviding` in production (research BG-2, 1 November 2026): iOS 26's continued-processing task for "Import
/// backup" and "Export encrypted backup", with UIKit's background-task assertion as the bridge and the fallback. AppCore's
/// `DataJobRun` and `DataJobCover` make every decision; this file makes the system calls and holds the localized strings the
/// system shows (String Catalog `settings.data.background.*`).
///
/// - **Identifiers.** `Info.plist` permits the wildcard `com.longroad.app.datajob.*` (`BGTaskSchedulerPermittedIdentifiers`). Each
///   run submits its own identifier under it (`DataJob.continuedProcessingIdentifier`), and its launch handler is registered for
///   exactly that identifier just before the submission: a handler for the wildcard itself is refused and a submission without
///   a handler for its identifier ends the app (Apple DTS, developer forums thread 799126), and registering one identifier twice
///   ends the app (`register(forTaskWithIdentifier:using:launchHandler:)`). Continued-processing handlers need not be registered
///   during launch (WWDC25 "Finish tasks in the background").
/// - **Strategy `.fail`.** The job starts at the tap and runs either way, so a task the system would only queue for later is of
///   no use: `submit` then throws (`BGTaskScheduler.Error.Code.immediateRunIneligible`) and the job keeps the assertion. `submit(_:)`
///   is deprecated from iOS 27 in favour of `submitTaskRequest(_:)`, which reports every error; with the iOS 26 deployment target
///   it raises no warning, and it moves together with `BackgroundTaskAdapter` when the target does.
/// - **No background mode.** A continued-processing task needs only its permitted identifier, no `UIBackgroundModes` entry
///   (Apple, "Performing long-running tasks on iOS and iPadOS"); `UIBackgroundModes` stays `fetch` for the refresh task.
/// - **Swift 6.** `BGTask` and its subclasses are not Sendable, and neither the launch handler nor the expiration handler is
///   `@Sendable`; the system calls both on a queue of its own. Both are formed in a nonisolated function (`register`), so they
///   carry no actor isolation, and the task is wrapped in a lock-guarded box (`ContinuedTask`). UIKit's
///   `beginBackgroundTask(withName:expirationHandler:)` and `endBackgroundTask(_:)` are nonisolated; `UIApplication` is Sendable,
///   so its assertion can be ended from any thread.
struct DataJobBackgroundAdapter: DataJobBackgroundProviding {

    @MainActor
    func submitContinuedProcessing(
        identifier: String,
        job: DataJob,
        started: @escaping @Sendable (any DataJobSystemTask) -> Void,
        expired: @escaping @Sendable () -> Void
    ) throws {
        let title = Self.title(of: job)
        guard Self.register(identifier: identifier, title: title, started: started, expired: expired) else {
            throw DataJobBackgroundAdapterError.notPermitted(identifier: identifier)
        }
        let request = BGContinuedProcessingTaskRequest(identifier: identifier, title: title, subtitle: Self.subtitle(of: job.stages[0]))
        request.strategy = .fail
        try BGTaskScheduler.shared.submit(request)
    }

    func cancelContinuedProcessing(identifier: String) {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier)
    }

    @MainActor
    func beginBackgroundAssertion(job: DataJob, expired: @escaping @MainActor @Sendable () -> Void) -> (any DataJobBackgroundAssertion)? {
        let application = UIApplication.shared
        let assertion = BackgroundAssertion(application: application)
        let identifier = application.beginBackgroundTask(withName: "Longroad data job: \(job.rawValue)") {
            assertion.end()
            expired()
        }
        guard identifier != .invalid else { return nil }
        assertion.attach(identifier)
        return assertion
    }

    /// Registers the launch handler of one run. Nonisolated on purpose: the system calls the handlers it forms here on its own
    /// queue (see the type's notes on Swift 6).
    private nonisolated static func register(
        identifier: String,
        title: String,
        started: @escaping @Sendable (any DataJobSystemTask) -> Void,
        expired: @escaping @Sendable () -> Void
    ) -> Bool {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: nil) { task in
            guard let continued = task as? BGContinuedProcessingTask else {
                task.setTaskCompleted(success: false)
                return
            }
            let box = ContinuedTask(continued, title: title)
            continued.expirationHandler = {
                box.complete(success: false)
                expired()
            }
            started(box)
        }
    }

    /// The task's title, shown by the system above the progress bar.
    nonisolated static func title(of job: DataJob) -> String {
        switch job {
        case .backupImport: String(localized: "settings.data.background.import.title")
        case .backupExport: String(localized: "settings.data.background.export.title")
        }
    }

    /// The subtitle under the title while the job is in `stage`.
    nonisolated static func subtitle(of stage: DataJobStage) -> String {
        switch stage {
        case .decrypt: String(localized: "settings.data.background.decrypt")
        case .importRecords: String(localized: "settings.data.background.importRecords")
        case .replay: String(localized: "settings.data.background.replay")
        case .collect: String(localized: "settings.data.background.collect")
        case .encrypt: String(localized: "settings.data.background.encrypt")
        case .save: String(localized: "settings.data.background.save")
        }
    }
}

enum DataJobBackgroundAdapterError: Error {
    /// The identifier is not covered by `BGTaskSchedulerPermittedIdentifiers`, so no handler could be registered.
    case notPermitted(identifier: String)
}

/// The running `BGContinuedProcessingTask` of one run. `BGTask` is not Sendable; the system hands each task over once, and the
/// box guards it with a lock so that progress updates stop and `setTaskCompleted` runs once, whichever thread comes first.
private final class ContinuedTask: DataJobSystemTask, @unchecked Sendable {
    private let task: BGContinuedProcessingTask
    private let title: String
    private let lock = NSLock()
    private var completed = false

    init(_ task: BGContinuedProcessingTask, title: String) {
        self.task = task
        self.title = title
    }

    func show(_ progress: DataJobProgress) {
        lock.lock()
        defer { lock.unlock() }
        guard !completed else { return }
        task.progress.totalUnitCount = progress.totalUnits
        task.progress.completedUnitCount = progress.completedUnits
        task.updateTitle(title, subtitle: DataJobBackgroundAdapter.subtitle(of: progress.stage))
    }

    func complete(success: Bool) {
        lock.lock()
        defer { lock.unlock() }
        guard !completed else { return }
        completed = true
        task.setTaskCompleted(success: success)
    }
}

/// One `beginBackgroundTask` assertion, ended once (by the job, or by its own expiration handler). The identifier arrives after
/// `beginBackgroundTask` returns; an end asked for before that is carried out when it arrives.
private final class BackgroundAssertion: DataJobBackgroundAssertion, @unchecked Sendable {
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
