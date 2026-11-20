import Foundation
import Testing
@testable import AppCore

/// 权益状态机（阶段 5 B 线计划第 1 节；裁定 R-P5-B1…B4; three tiers since 20 November 2026: the yearly plan with its free trial,
/// the monthly plan and the lifetime purchase).
@Suite("权益：状态机")
struct EntitlementPolicyTests {

    static let t0 = Date(timeIntervalSince1970: 1_790_000_000)
    static let day: TimeInterval = 86_400
    /// The yearly plan's free trial in these tests (Apple's two weeks; the real length comes from App Store Connect).
    static let trialLength: TimeInterval = 14 * day
    static let year: TimeInterval = 365 * day
    static let month: TimeInterval = 30 * day

    static func tx(
        _ product: EntitlementProduct, at purchase: Date = t0, expires: Date? = nil, trial: Bool = false, revoked: Date? = nil,
        ownership: EntitlementTransaction.Ownership = .purchased, verified: Bool = true, upgraded: Bool = false, id: UInt64 = 1,
        signed: Date? = nil
    ) -> EntitlementTransaction {
        EntitlementTransaction(
            id: id, productID: product.rawValue, purchaseDate: purchase, revocationDate: revoked,
            ownership: ownership, isVerified: verified, signedDate: signed ?? purchase,
            expirationDate: expires, isIntroductoryOffer: trial, isUpgraded: upgraded
        )
    }

    /// The yearly plan's free trial, from `start`.
    static func trialTx(at start: Date = t0, id: UInt64 = 1, revoked: Date? = nil, verified: Bool = true) -> EntitlementTransaction {
        tx(.yearly, at: start, expires: start.addingTimeInterval(trialLength), trial: true, revoked: revoked, verified: verified, id: id)
    }

    /// A paid yearly period from `start`.
    static func yearlyTx(at start: Date, id: UInt64 = 2, revoked: Date? = nil) -> EntitlementTransaction {
        tx(.yearly, at: start, expires: start.addingTimeInterval(year), revoked: revoked, id: id)
    }

    static func renewal(
        _ product: EntitlementProduct = .yearly, state: EntitlementRenewal.State = .subscribed, willRenew: Bool = true,
        grace: Date? = nil, ownership: EntitlementTransaction.Ownership = .purchased, verified: Bool = true, signed: Date? = nil
    ) -> EntitlementRenewal {
        EntitlementRenewal(
            productID: product.rawValue, state: state, willAutoRenew: willRenew, gracePeriodEndsAt: grace, ownership: ownership,
            isVerified: verified, signedDate: signed
        )
    }

    private func evaluate(
        _ transactions: [EntitlementTransaction], renewals: [EntitlementRenewal] = [], at now: Date, floor: Date? = nil
    ) -> EntitlementState {
        EntitlementPolicy.evaluate(transactions: transactions, renewals: renewals, now: now, trustedFloor: floor)
    }

    private var trialEnd: Date { Self.t0.addingTimeInterval(Self.trialLength) }

    private func trialSubscription(willRenew: Bool? = nil) -> EntitlementState {
        .subscribed(EntitlementSubscription(product: .yearly, periodStart: Self.t0, expiresAt: trialEnd, isTrial: true, willRenew: willRenew))
    }

    @Test("Product IDs match App Store Connect and the StoreKit configuration letter for letter; the lifetime keeps the unlock's ID")
    func productIdentifiers() {
        #expect(EntitlementProduct.yearly.rawValue == "com.longroad.app.yearly")
        #expect(EntitlementProduct.monthly.rawValue == "com.longroad.app.monthly")
        #expect(EntitlementProduct.lifetime.rawValue == "com.longroad.app.unlock")
        #expect(EntitlementProduct.allCases == [.yearly, .monthly, .lifetime])
        #expect(EntitlementProduct.subscriptions == [.yearly, .monthly])
        #expect(EntitlementProduct.allCases.filter(\.isSubscription) == EntitlementProduct.subscriptions)
        #expect(EntitlementProduct(rawValue: "com.longroad.app.trial14") == nil, "the $0 trial product is retired")
    }

    @Test("Nothing bought → never subscribed (locked)")
    func nothing() {
        let state = evaluate([], at: Self.t0)
        #expect(state == .neverSubscribed)
        #expect(state.isLocked)
        #expect(state.subscription == nil)
    }

    @Test("Free trial: subscribed in the trial up to its end (one second before still in), then expired with wasTrial")
    func trialWindowBoundaries() {
        let trial = [Self.trialTx()]
        #expect(evaluate(trial, at: Self.t0) == trialSubscription())
        #expect(evaluate(trial, at: trialEnd.addingTimeInterval(-1)) == trialSubscription())
        #expect(evaluate(trial, at: trialEnd) == .expired(endedAt: trialEnd, wasTrial: true))
        #expect(evaluate(trial, at: trialEnd.addingTimeInterval(30 * Self.day)) == .expired(endedAt: trialEnd, wasTrial: true))
        #expect(evaluate(trial, at: Self.t0).admitsPipelines)
        #expect(!evaluate(trial, at: trialEnd).admitsPipelines)
        #expect(evaluate(trial, at: Self.t0).subscription?.isTrial == true)
    }

    @Test("The trial renews into the paid yearly plan: the paid period's transaction gives access for the year, not a trial")
    func trialRenewsIntoPaidYear() {
        let paid = Self.yearlyTx(at: trialEnd)
        let state = evaluate([Self.trialTx(), paid], renewals: [Self.renewal()], at: trialEnd.addingTimeInterval(Self.day))
        let expected = EntitlementSubscription(
            product: .yearly, periodStart: trialEnd, expiresAt: trialEnd.addingTimeInterval(Self.year), isTrial: false, willRenew: true
        )
        #expect(state == .subscribed(expected))
        #expect(evaluate([Self.trialTx(), paid], at: trialEnd.addingTimeInterval(Self.year)) == .expired(
            endedAt: trialEnd.addingTimeInterval(Self.year), wasTrial: false
        ))
    }

    @Test("Monthly: access to the end of the month; an expired month is a subscription that ended, not a trial")
    func monthly() {
        let month = Self.tx(.monthly, expires: Self.t0.addingTimeInterval(Self.month))
        #expect(evaluate([month], at: Self.t0.addingTimeInterval(Self.day)).subscription?.product == .monthly)
        #expect(evaluate([month], at: Self.t0.addingTimeInterval(Self.month)) == .expired(
            endedAt: Self.t0.addingTimeInterval(Self.month), wasTrial: false
        ))
    }

    @Test("Unverified transactions give nothing: a trial, a period, a lifetime, a revocation (mutation a's target)")
    func unverifiedIsIgnored() {
        #expect(evaluate([Self.trialTx(verified: false)], at: Self.t0) == .neverSubscribed)
        #expect(evaluate([Self.tx(.lifetime, verified: false)], at: Self.t0) == .neverSubscribed)
        let lifetime = Self.tx(.lifetime, id: 1)
        let forgedRevocation = Self.tx(.lifetime, revoked: Self.t0.addingTimeInterval(60), verified: false, id: 2)
        #expect(evaluate([lifetime, forgedRevocation], at: Self.t0.addingTimeInterval(120)) == .unlocked)
        // A forged period that would still be running does not extend a real one that ended.
        let real = Self.trialTx()
        let forged = Self.tx(.yearly, at: Self.t0, expires: Self.t0.addingTimeInterval(Self.year), verified: false, id: 9)
        #expect(evaluate([real, forged], at: trialEnd.addingTimeInterval(1)) == .expired(endedAt: trialEnd, wasTrial: true))
    }

    @Test("Unverified statuses give no grace period and no renewal info")
    func unverifiedRenewalIsIgnored() {
        let grace = Self.renewal(state: .inGracePeriod, grace: trialEnd.addingTimeInterval(16 * Self.day), verified: false)
        #expect(evaluate([Self.trialTx()], renewals: [grace], at: trialEnd.addingTimeInterval(Self.day)) == .expired(
            endedAt: trialEnd, wasTrial: true
        ))
        #expect(evaluate([Self.trialTx()], renewals: [Self.renewal(willRenew: false, verified: false)], at: Self.t0) == trialSubscription())
    }

    @Test("Lifetime: for good, whatever the time; it wins over an active or an ended subscription")
    func lifetime() {
        #expect(evaluate([Self.tx(.lifetime)], at: Self.t0.addingTimeInterval(10_000 * Self.day)) == .unlocked)
        let both = [Self.trialTx(id: 1), Self.tx(.lifetime, at: Self.t0.addingTimeInterval(3 * Self.day), id: 2)]
        #expect(evaluate(both, at: Self.t0.addingTimeInterval(4 * Self.day)) == .unlocked)
        #expect(evaluate(both, at: Self.t0.addingTimeInterval(40 * Self.day)) == .unlocked)
    }

    @Test("Renewal info: willRenew follows the verified status (on, off, unknown)")
    func renewalInfo() {
        #expect(evaluate([Self.trialTx()], renewals: [Self.renewal(willRenew: true)], at: Self.t0) == trialSubscription(willRenew: true))
        #expect(evaluate([Self.trialTx()], renewals: [Self.renewal(willRenew: false)], at: Self.t0) == trialSubscription(willRenew: false))
        #expect(evaluate([Self.trialTx()], at: Self.t0) == trialSubscription(willRenew: nil))
        let shared = Self.renewal(willRenew: false, ownership: .familyShared)
        #expect(evaluate([Self.trialTx()], renewals: [shared], at: Self.t0) == trialSubscription(willRenew: nil))
    }

    @Test("Billing grace period: access continues to its end after the period lapsed; then expired at the period's end")
    func billingGracePeriod() {
        let paid = Self.yearlyTx(at: Self.t0)
        let lapse = Self.t0.addingTimeInterval(Self.year)
        let graceEnd = lapse.addingTimeInterval(16 * Self.day)
        let grace = Self.renewal(state: .inGracePeriod, grace: graceEnd)
        let inGrace = evaluate([paid], renewals: [grace], at: lapse.addingTimeInterval(Self.day))
        #expect(inGrace.admitsPipelines)
        #expect(inGrace.subscription?.gracePeriodEndsAt == graceEnd)
        #expect(inGrace.subscription?.accessEndsAt == graceEnd)
        #expect(inGrace.subscription?.inGracePeriod == true)
        #expect(evaluate([paid], renewals: [grace], at: graceEnd) == .expired(endedAt: lapse, wasTrial: false))
        // Billing retry without a grace period: no access.
        let retry = Self.renewal(state: .inBillingRetryPeriod, grace: nil)
        #expect(evaluate([paid], renewals: [retry], at: lapse.addingTimeInterval(Self.day)) == .expired(endedAt: lapse, wasTrial: false))
        // A grace status alone, with no period behind it, gives nothing.
        #expect(evaluate([], renewals: [grace], at: lapse) == .neverSubscribed)
        // A family-shared status gives no grace either.
        let shared = Self.renewal(state: .inGracePeriod, grace: graceEnd, ownership: .familyShared)
        #expect(evaluate([paid], renewals: [shared], at: lapse.addingTimeInterval(Self.day)).isLocked)
    }

    @Test("Refunds (R-P5-B4): a refunded period or lifetime gives nothing; locked as revoked when the refund is the latest event")
    func refunds() {
        let refundAt = Self.t0.addingTimeInterval(5 * Self.day)
        let paid = Self.yearlyTx(at: Self.t0, revoked: refundAt)
        #expect(evaluate([paid], at: Self.t0.addingTimeInterval(6 * Self.day)) == .revoked(at: refundAt))
        #expect(evaluate([paid], at: Self.t0.addingTimeInterval(6 * Self.day)).isLocked)
        let lifetime = Self.tx(.lifetime, at: Self.t0, revoked: refundAt)
        #expect(evaluate([lifetime], at: Self.t0.addingTimeInterval(6 * Self.day)) == .revoked(at: refundAt))
        // A refunded lifetime while the trial still runs: subscribed in the trial.
        #expect(evaluate([Self.trialTx(id: 1), Self.tx(.lifetime, revoked: refundAt, id: 2)], at: refundAt) == trialSubscription())
        // An old refund, then a subscription that ended later: the later event wins (expired).
        let laterTrial = Self.trialTx(at: refundAt.addingTimeInterval(Self.day), id: 3)
        let afterBoth = refundAt.addingTimeInterval(30 * Self.day)
        #expect(evaluate([lifetime, laterTrial], at: afterBoth) == .expired(
            endedAt: refundAt.addingTimeInterval(Self.day + Self.trialLength), wasTrial: true
        ))
        // A refund of the current period after an older one ended: revoked.
        let refundedNow = Self.yearlyTx(at: trialEnd, id: 4, revoked: trialEnd.addingTimeInterval(Self.day))
        #expect(evaluate([Self.trialTx(), refundedNow], at: trialEnd.addingTimeInterval(2 * Self.day)) == .revoked(
            at: trialEnd.addingTimeInterval(Self.day)
        ))
    }

    @Test("Buying again after a refund: an unrevoked purchase gives access")
    func repurchaseAfterRefund() {
        let refunded = Self.tx(.lifetime, revoked: Self.t0.addingTimeInterval(Self.day), id: 1)
        let again = Self.tx(.lifetime, at: Self.t0.addingTimeInterval(2 * Self.day), id: 2)
        #expect(evaluate([refunded, again], at: Self.t0.addingTimeInterval(3 * Self.day)) == .unlocked)
    }

    @Test("Family Sharing is not honoured for now: a family-shared lifetime, trial or period gives nothing")
    func familySharing() {
        #expect(evaluate([Self.tx(.lifetime, ownership: .familyShared)], at: Self.t0) == .neverSubscribed)
        let shared = Self.tx(.yearly, expires: trialEnd, trial: true, ownership: .familyShared)
        #expect(evaluate([shared], at: Self.t0) == .neverSubscribed)
    }

    @Test("Upgrade: the replaced monthly transaction neither gives access nor counts as a refund")
    func upgrade() {
        let upgradeAt = Self.t0.addingTimeInterval(10 * Self.day)
        let monthly = Self.tx(.monthly, expires: Self.t0.addingTimeInterval(Self.month), revoked: upgradeAt, upgraded: true, id: 1)
        let yearly = Self.yearlyTx(at: upgradeAt, id: 2)
        #expect(evaluate([monthly, yearly], at: upgradeAt.addingTimeInterval(Self.day)).subscription?.product == .yearly)
        let after = upgradeAt.addingTimeInterval(Self.year)
        #expect(evaluate([monthly, yearly], at: after) == .expired(endedAt: after, wasTrial: false))
        #expect(evaluate([monthly], at: upgradeAt) == .neverSubscribed, "an upgraded transaction alone gives nothing")
    }

    @Test("Several active periods: the one that ends last is the current one (a downgrade waits for the renewal)")
    func latestEndingPeriodIsCurrent() {
        let yearly = Self.yearlyTx(at: Self.t0, id: 1)
        let monthly = Self.tx(.monthly, at: Self.t0, expires: Self.t0.addingTimeInterval(Self.month), id: 2)
        #expect(evaluate([monthly, yearly], at: Self.t0.addingTimeInterval(Self.day)).subscription?.product == .yearly)
    }

    @Test("Clock rollback (R-P5-B2): the floor and the signed dates of transactions and statuses hold the effective time")
    func clockRollback() {
        let trial = Self.trialTx()
        let rolledBack = Self.t0.addingTimeInterval(Self.day)
        let expired = EntitlementState.expired(endedAt: trialEnd, wasTrial: true)
        #expect(evaluate([trial], at: rolledBack, floor: Self.t0.addingTimeInterval(20 * Self.day)) == expired)
        let resigned = Self.tx(.yearly, expires: trialEnd, trial: true, signed: Self.t0.addingTimeInterval(15 * Self.day))
        #expect(evaluate([resigned], at: rolledBack) == expired)
        let signedStatus = Self.renewal(signed: Self.t0.addingTimeInterval(15 * Self.day))
        #expect(evaluate([trial], renewals: [signedStatus], at: rolledBack) == expired)
        // Unverified signed dates are no floor.
        let bogus = Self.tx(.lifetime, verified: false, id: 9, signed: Self.t0.addingTimeInterval(99 * Self.day))
        let bogusStatus = Self.renewal(verified: false, signed: Self.t0.addingTimeInterval(99 * Self.day))
        #expect(evaluate([trial, bogus], renewals: [bogusStatus], at: rolledBack) == trialSubscription())
    }

    @Test("Unknown product IDs (the retired trial among them) are not looked at")
    func unknownProductsIgnored() {
        let other = EntitlementTransaction(id: 7, productID: "com.longroad.app.tip", purchaseDate: Self.t0, isVerified: true, signedDate: Self.t0)
        let retired = EntitlementTransaction(id: 8, productID: "com.longroad.app.trial14", purchaseDate: Self.t0, isVerified: true, signedDate: Self.t0)
        #expect(evaluate([other, retired], at: Self.t0) == .neverSubscribed)
    }

    @Test("Lock start: the end of the period, the refund; nil otherwise")
    func lockStart() {
        #expect(EntitlementState.expired(endedAt: Self.t0, wasTrial: true).lockStart == Self.t0)
        #expect(EntitlementState.revoked(at: Self.t0).lockStart == Self.t0)
        #expect(EntitlementState.neverSubscribed.lockStart == nil)
        #expect(EntitlementState.unlocked.lockStart == nil)
        #expect(trialSubscription().lockStart == nil)
    }
}
