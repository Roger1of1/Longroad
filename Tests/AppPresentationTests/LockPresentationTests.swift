import AppCore
import AppPresentation
import Foundation
import Testing

/// 锁定呈现（阶段 6 第 3.3、3.5 节；裁定 R-P6-8、R-P6-23; three tiers since 20 November 2026）：由权益状态求锁定原因的纯函数，表驱动。
/// 场景叠层（T9）、设置购买节、锁定叠层的主按钮都按这一张表。
@Suite("锁定呈现")
struct LockPresentationTests {

    static let at = Date(timeIntervalSince1970: 1_800_000_000)

    /// 全部权益状态（含未判定）。
    static let allStates: [EntitlementState?] = [
        nil, .neverSubscribed, .trialUntil(at), .expired(endedAt: at, wasTrial: true), .expired(endedAt: at, wasTrial: false),
        .unlocked, .revoked(at: at),
    ]

    @Test("锁定原因：neverSubscribed / expired (trial or paid) / revoked → 四种；unlocked、subscribed、nil → 不锁")
    func reasons() {
        #expect(LockPresentation.reason(for: .neverSubscribed) == .neverSubscribed)
        #expect(LockPresentation.reason(for: .expired(endedAt: Self.at, wasTrial: true)) == .trialEnded)
        #expect(LockPresentation.reason(for: .expired(endedAt: Self.at, wasTrial: false)) == .subscriptionEnded)
        #expect(LockPresentation.reason(for: .revoked(at: Self.at)) == .refunded)
        #expect(LockPresentation.reason(for: .unlocked) == nil)
        #expect(LockPresentation.reason(for: .trialUntil(Self.at)) == nil)
        #expect(LockPresentation.reason(for: nil) == nil, "未判定不锁（R-P6-23 由场景叠层另判 pending）")
    }

    @Test("锁定与否与 EntitlementState.isLocked 同一判据（判定过的状态里，锁定的才有原因）")
    func sameCriterionAsEntitlement() {
        for state in Self.allStates {
            guard let state else { continue }
            #expect((LockPresentation.reason(for: state) != nil) == state.isLocked, "\(state)")
        }
    }

    @Test("主按钮：只有从没买过（neverSubscribed）给开始免费试用；a trial or subscription that ended, or a refund, gives See plans")
    func primaryActionOffersTrialOnlyBeforeAnyPurchase() {
        #expect(LockReason.neverSubscribed.offersTrial)
        #expect(!LockReason.trialEnded.offersTrial)
        #expect(!LockReason.subscriptionEnded.offersTrial)
        #expect(!LockReason.refunded.offersTrial)
    }
}
