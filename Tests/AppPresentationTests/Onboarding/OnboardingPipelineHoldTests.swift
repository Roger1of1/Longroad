import Foundation
import Ingestion
import Testing
@testable import AppPresentation

/// The pipeline while onboarding is on screen (UI plan lane 3). Pure: also built and run on Linux.
@Suite("OnboardingPipelineHold: nothing drives the pipeline before Get started")
struct OnboardingPipelineHoldTests {

    @Test("An observer's delivery drives the hub only once onboarding is completed")
    func deliveries() {
        #expect(!OnboardingPipelineHold.deliveryDrivesHub(onboardingCompleted: false))
        #expect(OnboardingPipelineHold.deliveryDrivesHub(onboardingCompleted: true))
    }

    @Test("The early read: during onboarding, Apple Watch nights, no deletion pending")
    func earlyRead() {
        #expect(OnboardingPipelineHold.readsHistoryEarly(onboardingCompleted: false, appleWatchNights: true, erasurePending: false))
        #expect(!OnboardingPipelineHold.readsHistoryEarly(onboardingCompleted: true, appleWatchNights: true, erasurePending: false))
        #expect(!OnboardingPipelineHold.readsHistoryEarly(onboardingCompleted: false, appleWatchNights: false, erasurePending: false))
        #expect(!OnboardingPipelineHold.readsHistoryEarly(onboardingCompleted: false, appleWatchNights: true, erasurePending: true))
    }

    @Test("Get started reads and replays first with a hub and an unfinished backfill (reading or waiting for its replay)")
    func completion() {
        #expect(OnboardingPipelineHold.completion(hasHub: true, backfillUnfinished: true) == .replayFirst)
        #expect(OnboardingPipelineHold.completion(hasHub: false, backfillUnfinished: true) == .foregroundFirst)
        #expect(OnboardingPipelineHold.completion(hasHub: true, backfillUnfinished: false) == .foregroundFirst)
        #expect(OnboardingPipelineHold.completion(hasHub: false, backfillUnfinished: false) == .foregroundFirst)
    }

    @Test("What the backfill still owes the first picture: reading and replaying are unfinished, and so is nothing decided yet, a moment after \"Use my data\"")
    func unfinished() {
        for asksNow in [false, true] {
            for phase in [BackfillProgress.Phase.whoop, .health, .replay] {
                #expect(OnboardingPipelineHold.backfillUnfinished(progress: Self.progress(phase, scored: 0), asksForHealthNow: asksNow))
            }
            for phase in [BackfillProgress.Phase.completed, .notNeeded] {
                #expect(!OnboardingPipelineHold.backfillUnfinished(progress: Self.progress(phase, scored: 19), asksForHealthNow: asksNow))
            }
        }
        #expect(OnboardingPipelineHold.backfillUnfinished(progress: nil, asksForHealthNow: true), "one first picture, from the whole history")
        #expect(!OnboardingPipelineHold.backfillUnfinished(progress: nil, asksForHealthNow: false), "today's order for everyone else")
    }

    /// A backfill at `phase` that has found 21 nights, `scored` of which count.
    static func progress(_ phase: BackfillProgress.Phase, scored: Int) -> BackfillProgress {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        var progress = BackfillProgress(window: now.addingTimeInterval(-90 * 86_400)..<now, startedAt: now)
        progress.phase = phase
        progress.recoveries.records = 21
        progress.recoveries.scored = scored
        return progress
    }

    /// Whoever refused Health and allowed it since: settled first, their first picture would come from the three nights the settlement
    /// reads, and be redrawn from the whole history a minute later.
    @Test("Health allowed late: a finished read that found no night that counts comes before the settlement, in Get started's work and in every foreground trigger")
    func allowedLate() {
        let looksAgain = Self.progress(.completed, scored: 0)
        for asksNow in [false, true] {
            #expect(OnboardingPipelineHold.backfillUnfinished(progress: looksAgain, asksForHealthNow: asksNow))
        }
        #expect(OnboardingPipelineHold.foregroundReadsFirst(progress: looksAgain))
        #expect(!OnboardingPipelineHold.foregroundReadsFirst(progress: Self.progress(.completed, scored: 1)))
        #expect(!OnboardingPipelineHold.foregroundReadsFirst(progress: nil), "nothing decided: the settlement first, as before")
        for phase in [BackfillProgress.Phase.whoop, .health, .replay, .notNeeded] {
            #expect(!OnboardingPipelineHold.foregroundReadsFirst(progress: Self.progress(phase, scored: 0)), "\(phase): beside the screen, as before")
        }
    }

    @Test("A hub run that joined the early read and stopped for want of the engine runs once more")
    func runsAgain() {
        #expect(OnboardingPipelineHold.runsAgainAfterJoining(pausedAtReplayWithoutEngine: true, hasHub: true))
        #expect(!OnboardingPipelineHold.runsAgainAfterJoining(pausedAtReplayWithoutEngine: true, hasHub: false))
        #expect(!OnboardingPipelineHold.runsAgainAfterJoining(pausedAtReplayWithoutEngine: false, hasHub: true))
    }
}
