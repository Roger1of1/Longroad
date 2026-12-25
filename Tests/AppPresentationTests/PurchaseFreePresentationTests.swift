import AppCore
import Foundation
import Ingestion
import Testing
import VitalsCore
@testable import AppPresentation

/// The purchase-free build (the Beta and Internal configurations, decision of 27 October 2026). Its composition root reports `.unlocked`
/// from the start and for good (`AppCore.EntitlementService.purchaseFree`, `EntitlementServiceTests`), so no presentation decision may
/// show a lock, a trial or a paywall, even when the App Group still holds a locked cache from an earlier install with purchases.
/// Settings and onboarding have their own cases (`SettingsSectionTests`, `OnboardingModelTests`).
@Suite("Purchase-free build: no lock, trial or paywall")
@MainActor
struct PurchaseFreePresentationTests {

    static let now = Date(timeIntervalSince1970: 1_790_000_000)

    /// Caches an earlier install with purchases may have left behind (nil = none).
    static let staleCaches: [EntitlementState?] = [
        nil, .trialAvailable, .trialActive(until: now.addingTimeInterval(3_600)), .trialExpired(endedAt: now), .revoked(at: now),
    ]

    @Test("Lock presentation: unlocked has no lock reason; the chrome is neither locked, pending nor 'trial ends soon', whatever the stale cache says")
    func chromeNeverLocks() {
        #expect(LockPresentation.reason(for: .unlocked) == nil)
        for cached in Self.staleCaches {
            let inputs = SceneChromeInputs(
                entitlement: .unlocked, cachedEntitlement: cached, now: Self.now, notice: nil, whoopState: .notConfigured,
                nightSource: .appleWatch, needsProfile: false, backfillPhase: nil, hasSettledSnapshot: true, hasReadPicture: true,
                subtitle: ""
            )
            let chrome = SceneChrome.resolve(inputs)
            #expect(chrome == .empty, "\(String(describing: cached))")
            #expect(!chrome.isLocked && !chrome.isPendingEntitlement)
            #expect(chrome.todayLine != .hidden)
            #expect(SceneChrome.admitsLastData(entitlement: .unlocked, cachedEntitlement: cached))
        }
    }

    @Test("Home: Start focus asks for a session, never the paywall, and the stale cache is never read")
    func startFocusNeverOpensThePaywall() async throws {
        let harness = try SceneScreenModelTests.Harness(entitlement: .unlocked)
        harness.entitlement.cached = .trialExpired(endedAt: Self.now)
        await harness.model.load()
        #expect(!harness.model.chrome.isLocked)
        await harness.model.startFocus()
        #expect(harness.startCalls == ["startFocus"])
        #expect(!harness.model.paywallRequested)
        #expect(harness.model.lockedSince == nil)
        #expect(!harness.entitlement.calls.contains("cachedEntitlement"))
    }
}
