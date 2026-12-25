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
    /// after the backfill's settlement), or Health was asked for just now (`backfillUnfinished(phase:asksForHealthNow:)`). Completed or
    /// not needed keeps today's order.
    public static func completion(hasHub: Bool, backfillUnfinished: Bool) -> Completion {
        hasHub && backfillUnfinished ? .replayFirst : .foregroundFirst
    }

    /// Whether the backfill still owes the first picture its history. `phase`: where its progress stands, nil while nothing is decided
    /// yet. `asksForHealthNow` ("Use my data", `HealthChoice.requested`, D-UI-25): Apple's sheet was answered a moment ago, so nothing has
    /// been decided and nothing is read, and the history comes first. Without that record nil keeps today's order.
    public static func backfillUnfinished(phase: BackfillProgress.Phase?, asksForHealthNow: Bool) -> Bool {
        switch phase {
        case .whoop, .health, .replay: true
        case .completed, .notNeeded: false
        case nil: asksForHealthNow
        }
    }

    /// A backfill run through the hub can join an early read already in flight (`BackfillService.run` merges concurrent calls
    /// into the one in flight, which runs without the engine) and come back paused at the replay for want of the engine. Then it
    /// runs once more, now with the engine. `pausedAtReplayWithoutEngine`: the run's result is in progress at the replay with
    /// the issue "engine unavailable"; `hasHub`: the call went through the hub (with the engine).
    public static func runsAgainAfterJoining(pausedAtReplayWithoutEngine: Bool, hasHub: Bool) -> Bool {
        pausedAtReplayWithoutEngine && hasHub
    }
}
