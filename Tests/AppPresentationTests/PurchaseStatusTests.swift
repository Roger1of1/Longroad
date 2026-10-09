import AppCore
import AppPresentation
import Foundation
import Testing

/// 设置购买节的状态（阶段 6 第 3.4 节）：试用中到期日 / 已解锁 / 锁定原因 / 未判定，以及每种状态给哪些按钮。
@Suite("购买状态")
struct PurchaseStatusTests {

    static let at = Date(timeIntervalSince1970: 1_800_000_000)

    @Test("购买状态：trialActive(until:) → trial(endsAt:)；unlocked → unlocked；锁定三种 → locked(原因)；nil → pending")
    func statuses() {
        #expect(PurchaseStatus(entitlement: .trialActive(until: Self.at)) == .trial(endsAt: Self.at))
        #expect(PurchaseStatus(entitlement: .unlocked) == .unlocked)
        #expect(PurchaseStatus(entitlement: .trialAvailable) == .locked(.trialAvailable))
        #expect(PurchaseStatus(entitlement: .trialExpired(endedAt: Self.at)) == .locked(.trialEnded))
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

    @Test("按钮：试用中与锁定时可开付费墙；除已解锁外都给恢复购买（未判定也给）")
    func buttons() {
        #expect(PurchaseStatus.trial(endsAt: Self.at).offersPurchase)
        #expect(PurchaseStatus.locked(.trialAvailable).offersPurchase)
        #expect(PurchaseStatus.locked(.refunded).offersPurchase)
        #expect(!PurchaseStatus.unlocked.offersPurchase)
        #expect(!PurchaseStatus.pending.offersPurchase)

        #expect(PurchaseStatus.trial(endsAt: Self.at).offersRestore)
        #expect(PurchaseStatus.locked(.trialEnded).offersRestore)
        #expect(PurchaseStatus.pending.offersRestore)
        #expect(!PurchaseStatus.unlocked.offersRestore)
    }
}
