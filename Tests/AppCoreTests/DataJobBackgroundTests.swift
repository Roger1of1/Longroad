import Foundation
import Ingestion
import Storage
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// Research BG-2 (1 November 2026): "Import backup" and "Export encrypted backup" keep running when the person leaves the app, on
/// iOS 26's continued-processing task (the system's progress display) with UIKit's background-task assertion as the bridge and
/// the fallback. The decisions are pure (`DataJobCover`), the run applies them through a provider (`DataJobRun`), and the
/// import stops at its safe points (`BackupImport.run`). The system calls themselves are the app target's
/// `DataJobBackgroundAdapter` and field check 77.
@Suite("Data jobs in the background: progress per stage, the time held, safe points (research BG-2)", .serialized)
struct DataJobBackgroundTests {

    // MARK: - Progress and identifiers

    @Test("Each job's stages fill the bar exactly; progress is the units of the stages before; the finished job shows the whole bar")
    func progressPerStage() {
        for job in DataJob.allCases {
            #expect(job.stages.reduce(Int64(0)) { $0 + $1.units } == DataJob.totalUnits, "\(job)")
            #expect(job.progress(at: job.stages[0]).completedUnits == 0)
            #expect(job.finished == DataJobProgress(stage: job.stages[job.stages.count - 1], completedUnits: DataJob.totalUnits))
        }
        #expect(DataJob.backupImport.stages == [.decrypt, .importRecords, .replay])
        #expect(DataJob.backupExport.stages == [.collect, .encrypt, .save])
        #expect(DataJob.backupImport.progress(at: .importRecords) == DataJobProgress(stage: .importRecords, completedUnits: 20))
        #expect(DataJob.backupImport.progress(at: .replay) == DataJobProgress(stage: .replay, completedUnits: 65))
        #expect(DataJob.backupExport.progress(at: .encrypt) == DataJobProgress(stage: .encrypt, completedUnits: 45))
        #expect(DataJob.backupExport.progress(at: .save) == DataJobProgress(stage: .save, completedUnits: 90))
        // Every stage belongs to exactly one job.
        #expect(Set(DataJob.allCases.flatMap(\.stages)) == Set(DataJobStage.allCases))
        #expect(DataJob.allCases.flatMap(\.stages).count == DataJobStage.allCases.count)
    }

    @Test("Identifiers: the bundle prefix Info.plist permits with a wildcard, the job, a unique suffix")
    func identifiers() {
        #expect(AppCoreConstants.DataRights.continuedProcessingIdentifierPrefix == "com.longroad.app.datajob.")
        #expect(DataJob.backupImport.continuedProcessingIdentifier(suffix: "A1") == "com.longroad.app.datajob.import-A1")
        #expect(DataJob.backupExport.continuedProcessingIdentifier(suffix: "B2") == "com.longroad.app.datajob.export-B2")
        #expect(AppCoreConstants.Background.taskIdentifier.hasPrefix("com.longroad.app."))
    }

    // MARK: - The decisions (`DataJobCover`)

    @Test("Normal run: assertion first, the task starts and takes over (assertion ended), stages shown, success fills the bar")
    func coverNormalRun() {
        var cover = DataJobCover(job: .backupImport)
        #expect(cover.assertionBegun().isEmpty)
        cover.willSubmit("id")
        #expect(cover.entered(.decrypt).isEmpty, "no task yet: nothing to show")
        #expect(cover.taskStarted() == [.show(DataJobProgress(stage: .decrypt, completedUnits: 0)), .endAssertion])
        #expect(cover.holdsTask && !cover.holdsAssertion && cover.pendingRequest == nil)
        #expect(cover.entered(.importRecords) == [.show(DataJobProgress(stage: .importRecords, completedUnits: 20))])
        #expect(cover.assertionExpired().isEmpty, "the ended assertion is no longer the job's")
        #expect(!cover.isExpired)
        #expect(cover.finished(success: true) == [.show(DataJob.backupImport.finished), .completeTask(success: true)])
        #expect(cover.finished(success: false).isEmpty, "only the first end counts")
        #expect(cover.taskEverStarted && cover.assertionEverHeld)
    }

    @Test("Submission refused: the assertion stays the job's time; a failed end gives it back without a full bar")
    func coverSubmissionRefused() {
        var cover = DataJobCover(job: .backupExport)
        #expect(cover.assertionBegun().isEmpty)
        cover.willSubmit("id")
        cover.submissionFailed()
        #expect(cover.entered(.encrypt).isEmpty)
        #expect(cover.finished(success: false) == [.endAssertion])
        #expect(!cover.taskEverStarted)
    }

    @Test("Task expired (the system, or the person in the progress display): the job is expired and stops; nothing left to give back")
    func coverTaskExpired() {
        var cover = DataJobCover(job: .backupExport)
        _ = cover.assertionBegun()
        cover.willSubmit("id")
        _ = cover.taskStarted()
        #expect(cover.taskExpired().isEmpty)
        #expect(cover.isExpired && !cover.holdsTask)
        #expect(cover.entered(.save).isEmpty, "an expired task shows nothing")
        #expect(cover.finished(success: false).isEmpty, "the adapter has completed the task already")
    }

    @Test("Assertion expired before the task started: expired, the request withdrawn; a late start is completed at once")
    func coverAssertionExpiredWhilePending() {
        var cover = DataJobCover(job: .backupImport)
        _ = cover.assertionBegun()
        cover.willSubmit("id")
        #expect(cover.assertionExpired() == [.cancelRequest("id")])
        #expect(cover.isExpired)
        #expect(cover.taskStarted() == [.completeTask(success: false)])
        #expect(!cover.holdsTask)
        #expect(cover.finished(success: false).isEmpty)
    }

    @Test("Expiration before the start is recorded (handlers on two queues): the job is expired and the task completed when it arrives")
    func coverExpirationRacesTheStart() {
        var cover = DataJobCover(job: .backupImport)
        cover.willSubmit("id")
        #expect(cover.taskExpired() == [.cancelRequest("id")])
        #expect(cover.isExpired)
        #expect(cover.taskStarted() == [.completeTask(success: false)])
    }

    @Test("A task that starts after the job ended is completed at once with the job's outcome; the pending request was withdrawn")
    func coverLateStart() {
        var cover = DataJobCover(job: .backupExport)
        cover.willSubmit("id")
        #expect(cover.finished(success: true) == [.cancelRequest("id")])
        #expect(cover.taskStarted() == [.completeTask(success: true)])
        #expect(cover.taskExpired().isEmpty && !cover.isExpired)
    }

    @Test("An assertion never granted, or expiring after the end, changes nothing")
    func coverStrayAssertionExpiry() {
        var cover = DataJobCover(job: .backupImport)
        #expect(cover.assertionExpired().isEmpty)
        #expect(!cover.isExpired)
        _ = cover.assertionBegun()
        #expect(cover.finished(success: true) == [.endAssertion])
        #expect(cover.assertionExpired().isEmpty)
        #expect(!cover.isExpired)
    }

    // MARK: - The run (`DataJobRun`) with a fake system

    @Test("Begin takes the assertion, then submits this run's identifier; the started task shows each stage and completes once")
    @MainActor
    func runWithContinuedProcessing() throws {
        let system = FakeDataJobSystem()
        let jobs = DataJobBackground(provider: system, makeSuffix: { "RUN1" })
        let run = jobs.begin(.backupImport)
        #expect(system.events == ["assertion", "submit com.longroad.app.datajob.import-RUN1"])
        run.enter(.decrypt)
        system.startTask()
        #expect(system.assertion.endCount == 1, "the task took over from the assertion")
        run.enter(.importRecords)
        run.enter(.replay)
        try run.checkpoint()
        run.finish(success: true)
        run.finish(success: false)
        #expect(system.task.shown.map(\.completedUnits) == [0, 20, 65, 100])
        #expect(system.task.completions == [true])
        #expect(system.cancelled.isEmpty)
        #expect(system.assertion.endCount == 1)
    }

    @Test("Submission refused: the assertion covers the job and is ended at the end; nothing is shown")
    @MainActor
    func runFallsBackToTheAssertion() {
        let system = FakeDataJobSystem()
        system.submitError = FakeFailure(message: "immediateRunIneligible")
        let run = DataJobBackground(provider: system, makeSuffix: { "RUN2" }).begin(.backupExport)
        run.enter(.collect)
        run.enter(.encrypt)
        #expect(system.assertion.endCount == 0)
        run.finish(success: true)
        #expect(system.assertion.endCount == 1)
        #expect(system.task.shown.isEmpty && system.task.completions.isEmpty)
        #expect(system.cancelled.isEmpty, "a refused request has nothing to withdraw")
    }

    @Test("The task expires: the next safe point throws DataJobInterrupted; the task was completed once, unsuccessfully")
    @MainActor
    func runStopsAtTheNextSafePoint() throws {
        let system = FakeDataJobSystem()
        let run = DataJobBackground(provider: system, makeSuffix: { "RUN3" }).begin(.backupExport)
        system.startTask()
        run.enter(.collect)
        try run.checkpoint()
        system.expireTask()
        #expect(run.isExpired)
        #expect(throws: DataJobInterrupted(job: .backupExport)) { try run.checkpoint() }
        run.finish(success: false)
        #expect(system.task.completions == [false])
    }

    @Test("No task ever starts and the assertion runs out: expired, the request withdrawn; the job's end has nothing left")
    @MainActor
    func runAssertionRunsOut() {
        let system = FakeDataJobSystem()
        let run = DataJobBackground(provider: system, makeSuffix: { "RUN4" }).begin(.backupImport)
        system.expireAssertion()
        #expect(run.isExpired)
        #expect(system.cancelled == ["com.longroad.app.datajob.import-RUN4"])
        run.finish(success: false)
        #expect(system.assertion.endCount == 1, "ended by its expiration, once")
        system.startTask()
        #expect(system.task.completions == [false], "a task that starts late is completed at once")
    }

    @Test("The job ends before its task starts: the request is withdrawn; a late start is completed with the job's outcome")
    @MainActor
    func runEndsBeforeTheStart() {
        let system = FakeDataJobSystem()
        let run = DataJobBackground(provider: system, makeSuffix: { "RUN5" }).begin(.backupImport)
        run.finish(success: true)
        #expect(system.cancelled == ["com.longroad.app.datajob.import-RUN5"])
        #expect(system.assertion.endCount == 1)
        system.startTask()
        #expect(system.task.completions == [true])
        #expect(system.task.shown.isEmpty)
    }

    @Test("The launch handler runs before submit returns: the task is still the job's")
    @MainActor
    func runTaskStartsDuringSubmission() {
        let system = FakeDataJobSystem()
        system.startsDuringSubmission = true
        let run = DataJobBackground(provider: system, makeSuffix: { "RUN6" }).begin(.backupImport)
        run.enter(.importRecords)
        run.finish(success: true)
        #expect(system.task.shown.map(\.completedUnits) == [0, 20, 100])
        #expect(system.task.completions == [true])
        #expect(system.cancelled.isEmpty)
    }

    // MARK: - The import's safe points (`BackupImport.run`)

    @Test("Expired before the first write: DataJobInterrupted, nothing written, no settings restored, no replay")
    @MainActor
    func importStopsBeforeWriting() async throws {
        let rig = try await LocalMaintenanceTests.Rig()
        let before = try await rig.totalRows()
        let system = FakeDataJobSystem()
        let run = DataJobBackground(provider: system, makeSuffix: { "IMP1" }).begin(.backupImport)
        system.startTask()
        system.expireTask()
        let engineAsked = TestFlag(false)
        await #expect(throws: DataJobInterrupted(job: .backupImport)) {
            _ = try await BackupImport.run(
                LocalMaintenanceTests.envelope, store: rig.store, defaults: rig.defaults, gate: rig.gate,
                adoptRestoredState: { _ in rig.probe.enter("import") },
                engine: { engineAsked.set(true); return nil },
                job: run
            )
        }
        #expect(try await rig.totalRows() == before)
        #expect(rig.probe.entries.isEmpty)
        #expect(!engineAsked.isOn)
        #expect(rig.defaults.defaults.string(forKey: EngineSeed.defaultsKey) != "7", "the backup's seed was not written back")
        // The gate was handed back: pipelines run again.
        await rig.hub.appBecameActive()
        #expect(await rig.settlement.calls == 1)
    }

    @Test("Expired while the records go in: they and the settings stay, the replay is left to the next run (snapshot dropped)")
    @MainActor
    func importLeavesTheReplayWhenExpired() async throws {
        let rig = try await LocalMaintenanceTests.Rig()
        try await rig.store.saveEngineSnapshot(Data("{}".utf8), engineVersion: "old", at: Fixture.day0)
        let system = FakeDataJobSystem()
        let run = DataJobBackground(provider: system, makeSuffix: { "IMP2" }).begin(.backupImport)
        system.startTask()
        let engineAsked = TestFlag(false)
        let result = try await BackupImport.run(
            LocalMaintenanceTests.envelope, store: rig.store, defaults: rig.defaults, gate: rig.gate,
            // The expiration arrives while the records are written (here: as the settings are adopted).
            adoptRestoredState: { _ in system.expireTask() },
            engine: { engineAsked.set(true); return nil },
            job: run
        )
        #expect(result.summary.inserted > 0)
        #expect(result.appState?.engineSeed == .restored)
        #expect(!engineAsked.isOn, "no engine is built for a replay that is left")
        #expect(try await rig.store.loadEngineSnapshot() == nil, "the next engine run replays in full")
        #expect(system.task.shown.map(\.completedUnits) == [0, 20], "no replay stage")
        #expect(system.task.completions == [false])
    }

    @Test("Not expired: the stages are shown in order and the replay runs as before")
    @MainActor
    func importShowsItsStages() async throws {
        let rig = try await LocalMaintenanceTests.Rig()
        let system = FakeDataJobSystem()
        let run = DataJobBackground(provider: system, makeSuffix: { "IMP3" }).begin(.backupImport)
        system.startTask()
        run.enter(.decrypt)
        _ = try await rig.runImport(job: run)
        run.finish(success: true)
        #expect(rig.probe.entries == ["+import", "-import"], "the replay ran")
        #expect(system.task.shown.map(\.stage) == [.decrypt, .decrypt, .importRecords, .replay, .replay])
        #expect(system.task.shown.map(\.completedUnits) == [0, 0, 20, 65, 100])
        #expect(system.task.completions == [true])
    }
}

// MARK: - Fakes

/// The system side of a data job: records the calls, keeps the handlers, and plays the system's events on request.
final class FakeDataJobSystem: DataJobBackgroundProviding, Sendable {
    private struct State {
        var events: [String] = []
        var cancelled: [String] = []
        var submitError: (any Error)?
        var startsDuringSubmission = false
        var started: (@Sendable (any DataJobSystemTask) -> Void)?
        var expired: (@Sendable () -> Void)?
        var assertionExpired: (@MainActor @Sendable () -> Void)?
    }

    private let state = Mutex(State())
    let task = FakeSystemTask()
    let assertion = FakeAssertion()

    var events: [String] { state.withLock { $0.events } }
    var cancelled: [String] { state.withLock { $0.cancelled } }
    var submitError: (any Error)? {
        get { state.withLock { $0.submitError } }
        set { state.withLock { $0.submitError = newValue } }
    }
    var startsDuringSubmission: Bool {
        get { state.withLock { $0.startsDuringSubmission } }
        set { state.withLock { $0.startsDuringSubmission = newValue } }
    }

    @MainActor
    func submitContinuedProcessing(
        identifier: String,
        job: DataJob,
        started: @escaping @Sendable (any DataJobSystemTask) -> Void,
        expired: @escaping @Sendable () -> Void
    ) throws {
        let (error, startNow) = state.withLock { state in
            (state.submitError, state.startsDuringSubmission)
        }
        if let error { throw error }
        state.withLock { state in
            state.events.append("submit \(identifier)")
            state.started = started
            state.expired = expired
        }
        if startNow { startTask() }
    }

    func cancelContinuedProcessing(identifier: String) {
        state.withLock { $0.cancelled.append(identifier) }
    }

    @MainActor
    func beginBackgroundAssertion(job: DataJob, expired: @escaping @MainActor @Sendable () -> Void) -> (any DataJobBackgroundAssertion)? {
        state.withLock { state in
            state.events.append("assertion")
            state.assertionExpired = expired
        }
        return assertion
    }

    /// The launch handler runs.
    func startTask() {
        let started = state.withLock { $0.started }
        started?(task)
    }

    /// The task's expiration handler, as the adapter's: complete it, then tell the run.
    func expireTask() {
        task.complete(success: false)
        let expired = state.withLock { $0.expired }
        expired?()
    }

    /// The assertion's expiration handler, as the adapter's: end it, then tell the run.
    @MainActor
    func expireAssertion() {
        assertion.end()
        let expired = state.withLock { $0.assertionExpired }
        expired?()
    }
}

final class FakeSystemTask: DataJobSystemTask, Sendable {
    private let state = Mutex<(shown: [DataJobProgress], completions: [Bool])>(([], []))

    /// The progress shown before the task was completed (the adapter ignores later updates).
    var shown: [DataJobProgress] { state.withLock { $0.shown } }
    /// Every call to `complete`, so that a second completion shows up.
    var completions: [Bool] { state.withLock { $0.completions } }

    func show(_ progress: DataJobProgress) {
        state.withLock { state in
            guard state.completions.isEmpty else { return }
            state.shown.append(progress)
        }
    }

    func complete(success: Bool) {
        state.withLock { $0.completions.append(success) }
    }
}

final class FakeAssertion: DataJobBackgroundAssertion, Sendable {
    private let count = Mutex(0)

    /// Every call to `end`, so that a second end shows up.
    var endCount: Int { count.withLock { $0 } }

    func end() {
        count.withLock { $0 += 1 }
    }
}
