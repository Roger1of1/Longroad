import AppCore
import AppPresentation
import Foundation
import Testing

/// 设置购买节的状态（阶段 6 第 3.4 节; three tiers since 20 November 2026）：the active plan / the lifetime purchase / 锁定原因 / 未判定，
/// 以及每种状态给哪些按钮。
@Suite("购买状态")
struct PurchaseStatusTests {

    static let at = Date(timeIntervalSince1970: 1_800_000_000)
    static let paid = EntitlementSubscription(
        product: .monthly, periodStart: at, expiresAt: at.addingTimeInterval(30 * 86_400), isTrial: false, willRenew: true
    )

    @Test("购买状态：subscribed → subscribed (trial or paid)；unlocked → lifetime；锁定四种 → locked(原因)；nil → pending")
    func statuses() {
        let trial = EntitlementState.trialUntil(Self.at)
        #expect(PurchaseStatus(entitlement: trial) == .subscribed(trial.subscription!))
        #expect(PurchaseStatus(entitlement: .subscribed(Self.paid)) == .subscribed(Self.paid))
        #expect(PurchaseStatus(entitlement: .unlocked) == .lifetime)
        #expect(PurchaseStatus(entitlement: .neverSubscribed) == .locked(.neverSubscribed))
        #expect(PurchaseStatus(entitlement: .expired(endedAt: Self.at, wasTrial: true)) == .locked(.trialEnded))
        #expect(PurchaseStatus(entitlement: .expired(endedAt: Self.at, wasTrial: false)) == .locked(.subscriptionEnded))
        #expect(PurchaseStatus(entitlement: .revoked(at: Self.at)) == .locked(.refunded))
        #expect(PurchaseStatus(entitlement: nil) == .pending)
    }

    @Test("购买状态的锁定原因与锁定叠层同一张表（LockPresentation）")
    func lockedReasonMatchesLockPresentation() {
        for state in LockPresentationTests.allStates {
            let reason = LockPresentation.reason(for: state)
            if case .locked(let shown) = PurchaseStatus(entitlement: state) {
                #expect(shown == reason, "\(String(describing: state))")
            } else {
                #expect(reason == nil, "\(String(describing: state))：锁定却没显示原因")
            }
        }
    }

    @Test("按钮：a subscriber and every lock open the paywall; restore everywhere but the lifetime purchase (pending too); Manage subscription for a plan that is active or ended")
    func buttons() {
        let subscribed = PurchaseStatus.subscribed(Self.paid)
        #expect(subscribed.offersPurchase, "a subscriber sees the other plans")
        #expect(PurchaseStatus.locked(.neverSubscribed).offersPurchase)
        #expect(PurchaseStatus.locked(.refunded).offersPurchase)
        #expect(!PurchaseStatus.lifetime.offersPurchase)
        #expect(!PurchaseStatus.pending.offersPurchase)

        #expect(subscribed.offersRestore)
        #expect(PurchaseStatus.locked(.trialEnded).offersRestore)
        #expect(PurchaseStatus.pending.offersRestore)
        #expect(!PurchaseStatus.lifetime.offersRestore)

        #expect(subscribed.offersManageSubscription)
        #expect(PurchaseStatus.locked(.trialEnded).offersManageSubscription)
        #expect(PurchaseStatus.locked(.subscriptionEnded).offersManageSubscription)
        for none in [PurchaseStatus.pending, .lifetime, .locked(.neverSubscribed), .locked(.refunded)] {
            #expect(!none.offersManageSubscription, "\(none)")
        }
    }
}
