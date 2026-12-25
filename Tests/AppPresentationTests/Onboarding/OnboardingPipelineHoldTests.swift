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
                #expect(OnboardingPipelineHold.backfillUnfinished(phase: phase, asksForHealthNow: asksNow))
            }
            for phase in [BackfillProgress.Phase.completed, .notNeeded] {
                #expect(!OnboardingPipelineHold.backfillUnfinished(phase: phase, asksForHealthNow: asksNow))
            }
        }
        #expect(OnboardingPipelineHold.backfillUnfinished(phase: nil, asksForHealthNow: true), "one first picture, from the whole history")
        #expect(!OnboardingPipelineHold.backfillUnfinished(phase: nil, asksForHealthNow: false), "today's order for everyone else")
    }

    @Test("A hub run that joined the early read and stopped for want of the engine runs once more")
    func runsAgain() {
        #expect(OnboardingPipelineHold.runsAgainAfterJoining(pausedAtReplayWithoutEngine: true, hasHub: true))
        #expect(!OnboardingPipelineHold.runsAgainAfterJoining(pausedAtReplayWithoutEngine: true, hasHub: false))
        #expect(!OnboardingPipelineHold.runsAgainAfterJoining(pausedAtReplayWithoutEngine: false, hasHub: true))
    }
}
