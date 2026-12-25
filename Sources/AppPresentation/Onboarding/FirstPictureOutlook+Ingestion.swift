import Foundation
import Ingestion

extension FirstPictureOutlook {

    /// The outlook from the probe's summary (nil: the probe has not answered) and the backfill's progress (nil: nothing decided
    /// yet), with the engine's own gate (`AppleNightHistory.gateThreshold`).
    public static func make(summary: NightHistorySummary?, progress: BackfillProgress?, now: Date) -> FirstPictureOutlook {
        make(
            summary.map(Inputs.init(summary:)), reading: ReadingInput(progress: progress), now: now,
            needed: AppleNightHistory.gateThreshold
        )
    }
}

extension FirstPictureOutlook.Inputs {

    /// The summary's facts as plain values.
    public init(summary: NightHistorySummary) {
        self.init(
            nightsFound: summary.nightsFound, scoredNightsBeforeLatest: summary.scoredNightsBeforeLatest,
            latestNightScored: summary.latestNightScored, latestNightEnd: summary.latestNightEnd,
            bandExpected: summary.bandExpectedOnLatestDay, scoredNightsBeforeTonight: summary.scoredNightsBeforeTonight,
            bandExpectedAfterTonight: summary.bandExpectedAfterTonight
        )
    }
}

extension FirstPictureOutlook.ReadingInput {

    /// The backfill's phase as the reading: the night history and the daytime aggregates are reading (the rule Home draws,
    /// `BackfillFill`); the replay (which waits for Get started), completed and not needed are read; no progress yet is not
    /// started. Neither is one that found no night that counts and will look again (`BackfillPlanner.looksAgain(after:)`): nights the
    /// probe finds beside it were allowed since, and nobody has read them.
    public init(progress: BackfillProgress?) {
        guard let progress else {
            self = .notStarted
            return
        }
        if BackfillPlanner.looksAgain(after: progress) {
            self = .notStarted
            return
        }
        switch progress.phase {
        case .whoop, .health:
            self = .inProgress(fill: BackfillFill.fraction(progress) ?? 0)
        case .replay, .completed, .notNeeded:
            self = .done
        }
    }
}
