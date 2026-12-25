import Foundation
import Ingestion

/// The rules for the pipeline while onboarding is on screen (UI plan lane 3, 21 November 2026; the review note
/// `docs/reviews/2026-11-21-ui-plan-first-day.md`). The composition root (`AppEnvironment`) asks these; they are pure so that
/// they are tested here, on Linux too.
///
/// Nothing is settled, refreshed, reloaded or notified before onboarding is completed; the history is read early, without the
/// engine, and replayed once at Get started.
public enum OnboardingPipelineHold {

    /// A HealthKit observer's delivery reaches the trigger hub (a settlement for a sleep, a scene refresh for steps and heart
    /// rate) only once onboarding is completed. Before it the delivery is counted and answered; Get started settles anyway.
    public static func deliveryDrivesHub(onboardingCompleted: Bool) -> Bool {
        onboardingCompleted
    }

    /// The early read of the history (night history and daytime aggregates, no engine) runs only during onboarding, for the
    /// Apple Watch night source (a WHOOP source reads early on its own, at `connectWhoop()`), and not while a deletion is in
    /// progress.
    public static func readsHistoryEarly(onboardingCompleted: Bool, appleWatchNights: Bool, erasurePending: Bool) -> Bool {
        !onboardingCompleted && appleWatchNights && !erasurePending
    }

    /// The order of Get started's work.
    public enum Completion: Sendable, Equatable {
        /// The history is read and waits for its replay: the backfill first (the full replay and its one `.backfill`
        /// settlement), then the foreground trigger. One first picture, drawn against the whole history.
        case replayFirst
        /// Today's order: the foreground trigger, then the backfill.
        case foregroundFirst
    }

    /// `hasHub`: the engine and the trigger hub exist (the profile is complete). `backfillUnfinished`: the backfill's progress is
    /// at the night history, the daytime history or the replay (lead's review D, 23 November 2026: a quick tapper reaches Get
    /// started while the early read is still reading; settling first would draw a picture from part of the history and redraw it
    /// after the backfill's settlement), or Health was asked for just now (`backfillUnfinished(progress:asksForHealthNow:)`). Completed or
    /// not needed keeps today's order.
    public static func completion(hasHub: Bool, backfillUnfinished: Bool) -> Completion {
        hasHub && backfillUnfinished ? .replayFirst : .foregroundFirst
    }

    /// Whether the backfill still owes the first picture its history. `progress`: nil while nothing is decided yet; one that is finished
    /// owes nothing, unless it found no night that counts and looks again (`foregroundReadsFirst(progress:)`). `asksForHealthNow` ("Use my
    /// data", `HealthChoice.requested`, D-UI-25): Apple's sheet was answered a moment ago, so nothing has been decided and nothing is
    /// read, and the history comes first. Without that record nil keeps today's order.
    public static func backfillUnfinished(progress: BackfillProgress?, asksForHealthNow: Bool) -> Bool {
        guard let progress else { return asksForHealthNow }
        return !progress.isFinished || foregroundReadsFirst(progress: progress)
    }

    /// Whether a foreground trigger runs the backfill before it settles (25 December 2026): only after a finished read that found no
    /// night that counts and looks again (`BackfillPlanner.looksAgain(after:)`). Whoever has allowed Health since has a history now, and
    /// the settlement alone would draw their first picture from the three nights it reads. For anyone else the settlement comes first and
    /// the backfill after it, beside the screen.
    public static func foregroundReadsFirst(progress: BackfillProgress?) -> Bool {
        progress.map(BackfillPlanner.looksAgain(after:)) ?? false
    }

    /// A backfill run through the hub can join an early read already in flight (`BackfillService.run` merges concurrent calls
    /// into the one in flight, which runs without the engine) and come back paused at the replay for want of the engine. Then it
    /// runs once more, now with the engine. `pausedAtReplayWithoutEngine`: the run's result is in progress at the replay with
    /// the issue "engine unavailable"; `hasHub`: the call went through the hub (with the engine).
    public static func runsAgainAfterJoining(pausedAtReplayWithoutEngine: Bool, hasHub: Bool) -> Bool {
        pausedAtReplayWithoutEngine && hasHub
    }
}
