#if DEBUG
import Foundation
import Ingestion

/// DEBUG only: a canned first day for the UI tests and the screenshot tour (UI plan lane 3; `-DVFirstPicture <case>`). The
/// onboarding's last page and Home's first-run page read the probe's summary and the backfill's progress from here instead of
/// HealthKit and the store (`AppEnvironment+FirstDay.swift`), and the early reading does nothing, so every run draws the same page.
/// Never in a shipping build: the whole file is compiled only in DEBUG, and `tools/check-release-harness.sh`
/// looks for `DVFirstPicture` in every shipping bundle.
///
/// - `none` (`empty`): no night on record (today's page).
/// - `checking`: the probe has not answered.
/// - `reading`: 19 scored nights, the latest this morning; reading the daytime history (the rule at about 0.83).
/// - `done`: the same nights, read (the backfill waits for its replay at Get started).
/// - `stale`: the same nights, the latest three days ago; read.
/// - `incomplete`: the same nights, the latest this morning but not scored (not yet synced); read.
/// - `own`: 64 scored nights, the band expected; read.
enum DebugFirstPicture: String, CaseIterable {
    case empty = "none"
    case checking
    case reading
    case done
    case stale
    case incomplete
    case own

    /// The case `-DVFirstPicture` names; nil without it.
    static var current: DebugFirstPicture? {
        UserDefaults.standard.string(forKey: "DVFirstPicture").flatMap(DebugFirstPicture.init(rawValue:))
    }

    /// The probe's answer at `now`; nil while checking.
    func summary(now: Date) -> NightHistorySummary? {
        switch self {
        case .empty:
            return .empty
        case .checking:
            return nil
        case .reading, .done:
            return NightHistorySummary(
                nightsFound: 21, scoredNightsBeforeLatest: 18, latestNightScored: true,
                latestNightEnd: now.addingTimeInterval(-3 * 3600), bandExpectedOnLatestDay: false
            )
        case .stale:
            return NightHistorySummary(
                nightsFound: 21, scoredNightsBeforeLatest: 18, latestNightScored: true,
                latestNightEnd: now.addingTimeInterval(-3 * 86_400), bandExpectedOnLatestDay: false,
                scoredNightsBeforeTonight: 19, bandExpectedAfterTonight: false
            )
        case .incomplete:
            return NightHistorySummary(
                nightsFound: 21, scoredNightsBeforeLatest: 18, latestNightScored: false,
                latestNightEnd: now.addingTimeInterval(-3 * 3600), bandExpectedOnLatestDay: false,
                scoredNightsBeforeTonight: 18, bandExpectedAfterTonight: false
            )
        case .own:
            return NightHistorySummary(
                nightsFound: 70, scoredNightsBeforeLatest: 63, latestNightScored: true,
                latestNightEnd: now.addingTimeInterval(-3 * 3600), bandExpectedOnLatestDay: true
            )
        }
    }

    /// The backfill's progress at `now`: reading the daytime history, or waiting for its replay; nil before anything is decided.
    func progress(now: Date) -> BackfillProgress? {
        switch self {
        case .empty, .checking:
            return nil
        case .reading:
            var progress = BackfillProgress(window: BackfillPlanner.window(endingAt: now), startedAt: now)
            progress.phase = .health
            progress.dailiesIngested = 45
            return progress
        case .done, .stale, .incomplete, .own:
            var progress = BackfillProgress(window: BackfillPlanner.window(endingAt: now), startedAt: now)
            progress.phase = .replay
            progress.issue = .engineUnavailable
            return progress
        }
    }
}
#endif
