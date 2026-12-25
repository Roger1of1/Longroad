import AppPresentation
import Foundation
import HealthKitSource
import Ingestion
import os
import VitalsCore

/// The first day (UI plan lane 3, 21 November 2026; `docs/reviews/2026-11-21-ui-plan-first-day.md`): the history is read while
/// onboarding is on screen, without the engine, and replayed once at Get started (`completeOnboarding()`); a read-only probe tells
/// the last page whether the watch already holds a record.
extension AppEnvironment {

    /// How long the probe's answer is reused before HealthKit is read again (the last page, the sample day's status and Home's first-run
    /// page ask often).
    static let nightHistoryProbeLifetime: TimeInterval = 10 * 60
    /// The same where no night was found: whoever reads "No nights found yet" may be in the Health app just now, allowing it.
    static let emptyNightHistoryProbeLifetime: TimeInterval = 30

    /// Reads the history early: the backfill's night history and daytime aggregates through the pipeline gate, **without the
    /// engine** (`BackfillService.run(engine: nil)`, the no-hub branch `continueBackfill()` takes before the profile exists), so it
    /// stops at the replay (`.engineUnavailable`): no settlement, no replay, no scene refresh, no widget reload, no notification,
    /// no background submit. Only during onboarding, for the Apple Watch night source, not while a deletion is in progress
    /// (`OnboardingPipelineHold.readsHistoryEarly`), and only once Health access was requested and its half is ready (the source
    /// lists the daytime phase reads).
    ///
    /// Safe to call twice and while another run is in flight: `BackfillService.run` merges concurrent calls into the run in flight
    /// and gives each caller its result. A hub run (with the engine) that joins this one comes back paused at the replay and runs
    /// once more (`continueBackfill()`); this one joining a hub run gets that run's result, the replay included. Where the gate does
    /// not admit pipelines (the public build before its trial, a locked entitlement) nothing is read and the reading starts at Get
    /// started, as before.
    func readHistoryDuringOnboarding() async {
        #if DEBUG
        // The canned first day (`-DVFirstPicture`) reads nothing: its screens are the same on every run.
        if DebugFirstPicture.current != nil { return }
        #endif
        guard OnboardingPipelineHold.readsHistoryEarly(
            onboardingCompleted: preferences.onboardingCompleted, appleWatchNights: nightSource == .appleWatch,
            erasurePending: erasure.isPending
        ) else { return }
        guard await healthAuthorizationRequested() == true, await ensureHealthReady() else { return }
        let backfill = self.backfill
        let signpost = WorkSignpost.begin("backfill")
        defer { signpost.end() }
        let result: BackfillRunResult? = await pipelineGate.perform { await backfill.run(engine: nil) }
        Logger(subsystem: "com.longroad.app", category: "app-environment")
            .notice("Early reading during onboarding: \(String(describing: result.map(Self.describe)), privacy: .public)")
    }

    /// The probe (read only): the Apple Watch's nights in the backfill's window, counted by `AppleNightHistory`. Nothing is
    /// written; no entitlement, profile or engine is needed. nil while it cannot answer (the source lists not ready, the phone
    /// locked): the page shows its checking state and asks again. `.empty` for a WHOOP night source (this reads Apple nights only),
    /// a device without Health, and Health access not requested (the person chose "Not now" on the tour's Health page: nothing can be
    /// read before Get started asks again, so the page says what it says today). Reused for `nightHistoryProbeLifetime`, an answer without
    /// a night for `emptyNightHistoryProbeLifetime`, and one without a night that counts only until the app is in front again
    /// (`forgetNightHistoryWithoutNights()`). A read asks for the source lists first: they are from the last trigger, and the heart rate
    /// allowed since would be missing from them, which leaves every night without a score.
    ///
    /// Someone who came by the sample day (a stored `HealthChoice`, D-UI-25) and has not been through Apple's sheet gets nil, not
    /// `.empty`: "No nights found yet" would be said while that very sheet is up.
    func probeNightHistory() async -> NightHistorySummary? {
        #if DEBUG
        if let canned = DebugFirstPicture.current {
            return canned.summary(now: now())
        }
        #endif
        let at = now()
        if let cached = nightHistoryProbe, at >= cached.at {
            let isEmpty: Bool = cached.summary.nightsFound == 0
            let lifetime: TimeInterval = isEmpty ? Self.emptyNightHistoryProbeLifetime : Self.nightHistoryProbeLifetime
            if at.timeIntervalSince(cached.at) < lifetime { return cached.summary }
        }
        guard nightSource == .appleWatch, healthStore != nil else { return .empty }
        switch await healthAuthorizationRequested() {
        case nil: return .empty
        case false?: return preferences.healthChoice == nil ? .empty : nil
        case true?: break
        }
        guard await ensureHealthReady() else { return nil }
        _ = try? await health.refreshSourceCache()
        do {
            let window: Range<Date> = BackfillPlanner.window(endingAt: at)
            let nights: [AppleNightRecord] = try await health.appleNights(from: window.lowerBound, to: at, now: at)
            let summary: NightHistorySummary = AppleNightHistory.summary(of: nights, now: at)
            nightHistoryProbe = (summary: summary, at: at)
            return summary
        } catch {
            Logger(subsystem: "com.longroad.app", category: "app-environment")
                .notice("The night-history probe could not read (locked or not ready): \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// The app is in front again, perhaps from the Health app: an answer without a night that counts is asked for anew.
    func forgetNightHistoryWithoutNights() {
        guard let summary = nightHistoryProbe?.summary, summary.scoredNights == 0 else { return }
        nightHistoryProbe = nil
    }

    /// The probe, for the onboarding's last page (`OnboardingPort`) and Home's first-run page and line (`ScenePort`): one answer, so
    /// the two never contradict each other. DEBUG: not in the UI tests' Home scenarios (their canned day has no history to probe)
    /// unless `-DVFirstPicture` cans one.
    func nightHistory() async -> NightHistorySummary? {
        #if DEBUG
        if Self.uiTestReadouts != nil, DebugFirstPicture.current == nil {
            return nil
        }
        #endif
        return await probeNightHistory()
    }

    /// The backfill's progress for the last page (DEBUG: the canned one with `-DVFirstPicture`).
    func onboardingReadingProgress() async -> BackfillProgress? {
        #if DEBUG
        if let canned = DebugFirstPicture.current {
            return canned.progress(now: now())
        }
        #endif
        return await backfill.progress()
    }

    /// A run's result in a line of the log.
    private static func describe(_ result: BackfillRunResult) -> String {
        switch result {
        case .inProgress(let progress): "in progress at \(progress.phase.rawValue) (\(progress.issue?.rawValue ?? "no issue"))"
        case .completed: "completed"
        case .alreadyCompleted: "already completed"
        case .notNeeded: "not needed"
        case .revisedDailies: "revised dailies"
        case .failed(let reason): "failed: \(reason)"
        }
    }
}
