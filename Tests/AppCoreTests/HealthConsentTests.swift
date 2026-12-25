import Foundation
import Testing
@testable import AppCore

/// What the app does with Apple Health after the sample day's two buttons (D-UI-25; `docs/plans/2026-12-24-clear-first-minute.md`, 3.1:
/// "No means no"). Pure: also built and run on Linux.
@Suite("The Health choice: \"Look around first\" asks for nothing and reads nothing")
struct HealthConsentTests {

    @Test("Only \"Look around first\" keeps Health out; no record is what every version did")
    func admitsHealth() {
        #expect(!HealthConsent.admitsHealth(choice: .deferred))
        #expect(HealthConsent.admitsHealth(choice: .requested))
        #expect(HealthConsent.admitsHealth(choice: nil))
    }

    /// Until 25 December 2026 no record was enough to read: after "Delete all data" an unlock on the first screen read and stored 90 days
    /// before anything was chosen, through the access iOS still allowed.
    @Test("Nothing is read before the first screen is answered: a stored yes, onboarding's end or the tour's own request, and never a no")
    func readingNeedsAnAnswer() {
        func admits(_ choice: HealthChoice?, completed: Bool = false, asked: Bool = false) -> Bool {
            HealthConsent.admitsReading(choice: choice, onboardingCompleted: completed, hasAsked: asked)
        }
        #expect(!admits(nil), "the first screen, also right after \"Delete all data\"")
        #expect(admits(nil, asked: true), "\"Allow Apple Health\" on the tour's page")
        #expect(admits(nil, completed: true), "everyone who began before there was a choice")
        for completed in [false, true] {
            for asked in [false, true] {
                #expect(admits(.requested, completed: completed, asked: asked), "\"Use my data\"")
                #expect(!admits(.deferred, completed: completed, asked: asked), "\"Look around first\", whatever was asked before it")
            }
        }
    }

    @Test("Where nothing may be read it reads as not requested, so the button that asks stands, also over an answer iOS kept from before")
    func notAdmittedReadsAsNotRequested() {
        #expect(HealthConsent.wasRequested(bySystem: true, admitsReading: true) == true)
        #expect(HealthConsent.wasRequested(bySystem: false, admitsReading: true) == false)
        #expect(HealthConsent.wasRequested(bySystem: true, admitsReading: false) == false)
        #expect(HealthConsent.wasRequested(bySystem: false, admitsReading: false) == false)
        for admits in [false, true] {
            #expect(HealthConsent.wasRequested(bySystem: nil, admitsReading: admits) == nil, "a device without Health stays one")
        }
    }

    @Test("Either button leaves notifications for the first focus session: the start-up work no longer asks for them")
    func notificationsAreNotAskedEither() {
        #expect(HealthConsent.notificationChoice(keeping: nil) == .deferred)
        #expect(!NotificationConsent.requestsAtStartup(choice: HealthConsent.notificationChoice(keeping: nil)))
        #expect(HealthConsent.notificationChoice(keeping: .requested) == .requested, "a choice already made stays")
        #expect(HealthConsent.notificationChoice(keeping: .deferred) == .deferred)
    }

    @Test("Without a sample day on Home (an imported history, the public build over a beta) the look around ends; anything else stays")
    func lookingAroundNeedsASampleDay() {
        #expect(HealthConsent.choice(withoutSampleDay: .deferred) == nil)
        #expect(HealthConsent.admitsHealth(choice: HealthConsent.choice(withoutSampleDay: .deferred)))
        #expect(HealthConsent.choice(withoutSampleDay: .requested) == .requested)
        #expect(HealthConsent.choice(withoutSampleDay: nil) == nil)
    }
}
