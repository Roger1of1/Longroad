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

    @Test("Put off reads as not requested, so the button that asks stands, also over an answer iOS kept from before")
    func putOffReadsAsNotRequested() {
        for choice in [HealthChoice?.none, .requested] {
            #expect(HealthConsent.wasRequested(bySystem: true, choice: choice) == true)
            #expect(HealthConsent.wasRequested(bySystem: false, choice: choice) == false)
        }
        #expect(HealthConsent.wasRequested(bySystem: true, choice: .deferred) == false)
        #expect(HealthConsent.wasRequested(bySystem: false, choice: .deferred) == false)
        #expect(HealthConsent.wasRequested(bySystem: nil, choice: .deferred) == nil, "a device without Health stays one")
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
