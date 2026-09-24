import Foundation
import Testing
@testable import AppCore

/// 权益状态机（阶段 5 B 线计划第 1 节；裁定 R-P5-B1…B4）。
@Suite("权益：状态机")
struct EntitlementPolicyTests {

    static let t0 = Date(timeIntervalSince1970: 1_790_000_000)
    static let day: TimeInterval = 86_400
    static let trialLength = AppCoreConstants.Entitlement.trialLength

    static func tx(
        _ product: EntitlementProduct, at purchase: Date = t0, revoked: Date? = nil,
        ownership: EntitlementTransaction.Ownership = .purchased, verified: Bool = true, id: UInt64 = 1, signed: Date? = nil
    ) -> EntitlementTransaction {
        EntitlementTransaction(
            id: id, productID: product.rawValue, purchaseDate: purchase, revocationDate: revoked,
            ownership: ownership, isVerified: verified, signedDate: signed ?? purchase
        )
    }

    private func evaluate(_ transactions: [EntitlementTransaction], at now: Date, floor: Date? = nil) -> EntitlementState {
        EntitlementPolicy.evaluate(transactions: transactions, now: now, trustedFloor: floor)
    }

    @Test("商品号与 App Store Connect、StoreKit 配置逐字相同；试用 14 天")
    func productIdentifiers() {
        #expect(EntitlementProduct.unlock.rawValue == "com.thinkspace.dualvitals.unlock")
        #expect(EntitlementProduct.trial.rawValue == "com.thinkspace.dualvitals.trial14")
        #expect(Self.trialLength == 1_209_600)
    }

    @Test("什么都没有 → 可开始试用（锁定）")
    func nothing() {
        let state = evaluate([], at: Self.t0)
        #expect(state == .trialAvailable)
        #expect(state.isLocked)
    }

    @Test("试用：从购买时刻起 14 天，差 1 秒仍在试用，正好到点即结束")
    func trialWindowBoundaries() {
        let trial = [Self.tx(.trial)]
        let end = Self.t0.addingTimeInterval(Self.trialLength)
        #expect(evaluate(trial, at: Self.t0) == .trialActive(until: end))
        #expect(evaluate(trial, at: end.addingTimeInterval(-1)) == .trialActive(until: end))
        #expect(evaluate(trial, at: end) == .trialExpired(endedAt: end))
        #expect(evaluate(trial, at: end.addingTimeInterval(30 * Self.day)) == .trialExpired(endedAt: end))
        #expect(evaluate(trial, at: Self.t0).admitsPipelines)
        #expect(!evaluate(trial, at: end).admitsPipelines)
    }

    @Test("未验证的试用交易不起算：仍是可开始试用（变异 a 靶子）")
    func unverifiedTrialIsIgnored() {
        #expect(evaluate([Self.tx(.trial, verified: false)], at: Self.t0) == .trialAvailable)
        // 已验证的那笔之前还有一笔更早的未验证：时钟从已验证的那笔起算，不从伪造的更早时刻起算。
        let forged = Self.tx(.trial, at: Self.t0.addingTimeInterval(-20 * Self.day), verified: false, id: 2)
        let real = Self.tx(.trial, at: Self.t0, id: 3)
        #expect(evaluate([forged, real], at: Self.t0.addingTimeInterval(Self.day)) == .trialActive(until: Self.t0.addingTimeInterval(Self.trialLength)))
    }

    @Test("未验证的解锁不解锁；未验证的撤销不撤销")
    func unverifiedUnlockAndRevocationAreIgnored() {
        #expect(evaluate([Self.tx(.unlock, verified: false)], at: Self.t0) == .trialAvailable)
        let unlocked = Self.tx(.unlock, id: 1)
        let forgedRevocation = Self.tx(.unlock, revoked: Self.t0.addingTimeInterval(60), verified: false, id: 2)
        #expect(evaluate([unlocked, forgedRevocation], at: Self.t0.addingTimeInterval(120)) == .unlocked)
    }

    @Test("解锁：与时间无关；试用中买了解锁即解锁")
    func unlock() {
        #expect(evaluate([Self.tx(.unlock)], at: Self.t0.addingTimeInterval(10_000 * Self.day)) == .unlocked)
        let both = [Self.tx(.trial, id: 1), Self.tx(.unlock, at: Self.t0.addingTimeInterval(3 * Self.day), id: 2)]
        #expect(evaluate(both, at: Self.t0.addingTimeInterval(4 * Self.day)) == .unlocked)
        #expect(evaluate(both, at: Self.t0.addingTimeInterval(40 * Self.day)) == .unlocked)
    }

    @Test("退款：解锁被撤销、试用已过 → 已撤销（锁定）；试用还在窗口内 → 试用中（R-P5-B4）")
    func refundedUnlock() {
        let refundAt = Self.t0.addingTimeInterval(5 * Self.day)
        let trial = Self.tx(.trial, id: 1)
        let unlock = Self.tx(.unlock, at: Self.t0.addingTimeInterval(2 * Self.day), revoked: refundAt, id: 2)
        #expect(evaluate([trial, unlock], at: Self.t0.addingTimeInterval(6 * Self.day)) == .trialActive(until: Self.t0.addingTimeInterval(Self.trialLength)))
        #expect(evaluate([trial, unlock], at: Self.t0.addingTimeInterval(20 * Self.day)) == .revoked(at: refundAt))
        #expect(evaluate([unlock], at: Self.t0.addingTimeInterval(6 * Self.day)) == .revoked(at: refundAt))
        #expect(evaluate([unlock], at: Self.t0.addingTimeInterval(6 * Self.day)).isLocked)
    }

    @Test("退款后重买：有一笔未撤销的解锁即解锁")
    func repurchaseAfterRefund() {
        let refunded = Self.tx(.unlock, revoked: Self.t0.addingTimeInterval(Self.day), id: 1)
        let again = Self.tx(.unlock, at: Self.t0.addingTimeInterval(2 * Self.day), id: 2)
        #expect(evaluate([refunded, again], at: Self.t0.addingTimeInterval(3 * Self.day)) == .unlocked)
    }

    @Test("试用被撤销：窗口内即锁定（已撤销）；撤销后重买试用不重置时钟")
    func revokedTrial() {
        let revokedAt = Self.t0.addingTimeInterval(Self.day)
        let revoked = Self.tx(.trial, revoked: revokedAt, id: 1)
        #expect(evaluate([revoked], at: Self.t0.addingTimeInterval(2 * Self.day)) == .revoked(at: revokedAt))
        let rebought = Self.tx(.trial, at: Self.t0.addingTimeInterval(3 * Self.day), id: 2)
        let end = Self.t0.addingTimeInterval(Self.trialLength)
        #expect(evaluate([revoked, rebought], at: Self.t0.addingTimeInterval(4 * Self.day)) == .trialActive(until: end))
        #expect(evaluate([revoked, rebought], at: end.addingTimeInterval(1)) == .revoked(at: revokedAt))
    }

    @Test("家庭共享（R-P5-B1）：解锁认，试用不认")
    func familySharing() {
        #expect(evaluate([Self.tx(.unlock, ownership: .familyShared)], at: Self.t0) == .unlocked)
        #expect(evaluate([Self.tx(.trial, ownership: .familyShared)], at: Self.t0) == .trialAvailable)
    }

    @Test("回拨时钟（R-P5-B2）：下限与交易签名时刻都挡住回拨")
    func clockRollback() {
        let trial = Self.tx(.trial)
        let end = Self.t0.addingTimeInterval(Self.trialLength)
        let rolledBack = Self.t0.addingTimeInterval(Self.day)
        // 本机见过 20 天后的时刻，之后把时钟拨回第 1 天：仍按第 20 天判。
        #expect(evaluate([trial], at: rolledBack, floor: Self.t0.addingTimeInterval(20 * Self.day)) == .trialExpired(endedAt: end))
        // 没有下限、但交易在第 15 天被重新签过（恢复购买）：签名时刻是服务器时钟。
        let resigned = Self.tx(.trial, signed: Self.t0.addingTimeInterval(15 * Self.day))
        #expect(evaluate([resigned], at: rolledBack) == .trialExpired(endedAt: end))
        // 未验证交易的签名时刻不算下限。
        let bogus = Self.tx(.unlock, verified: false, id: 9, signed: Self.t0.addingTimeInterval(99 * Self.day))
        #expect(evaluate([trial, bogus], at: rolledBack) == .trialActive(until: end))
    }

    @Test("不认识的商品号不看")
    func unknownProductsIgnored() {
        let other = EntitlementTransaction(
            id: 7, productID: "com.thinkspace.dualvitals.tip", purchaseDate: Self.t0, isVerified: true, signedDate: Self.t0
        )
        #expect(evaluate([other], at: Self.t0) == .trialAvailable)
    }

    @Test("锁定起点：试用结束、撤销时刻；其余为 nil")
    func lockStart() {
        #expect(EntitlementState.trialExpired(endedAt: Self.t0).lockStart == Self.t0)
        #expect(EntitlementState.revoked(at: Self.t0).lockStart == Self.t0)
        #expect(EntitlementState.trialAvailable.lockStart == nil)
        #expect(EntitlementState.unlocked.lockStart == nil)
    }
}
