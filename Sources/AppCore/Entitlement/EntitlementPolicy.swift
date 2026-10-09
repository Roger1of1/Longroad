import Foundation

/// 权益状态机（阶段 5 B 线计划第 1 节）：纯函数，时刻全部注入，不读时钟、不碰 StoreKit。
///
/// 判定（按优先级自上而下，第一条成立的即结果）：
/// 1. 有已验证、未撤销的解锁交易 → `.unlocked`（所有权 `.purchased` 与 `.familyShared` 都认，R-P5-B1）。
/// 2. 试用时钟：已验证、**本人购买**（`.purchased`）的试用交易里购买时刻最早的那一笔起算 `trialLength`（R-P5-B1：家庭共享得来的
///    试用不起算）。窗口内且至少有一笔试用交易未撤销 → `.trialActive(until:)`（解锁被退款不影响试用，R-P5-B4）。
/// 3. 没有访问、但有已验证的相关交易被撤销 → `.revoked(at:)`（取最晚的撤销时刻）。
/// 4. 用过试用 → `.trialExpired(endedAt:)`。
/// 5. 否则 `.trialAvailable`。
///
/// **只有已验证的交易算数**（R-P5-B4）：未验证的既不给权益、不起算试用，也不算撤销——`VerificationResult.unverified` 可以是被篡改的
/// 收据，也可以是本机时钟错乱造成的签名校验失败，两种都不能改变状态。
///
/// **有效时刻**（R-P5-B2 回拨时钟）：`max(now, trustedFloor, 已验证交易的最晚签名时刻)`。`trustedFloor` 由调用方给（本机见过的最晚
/// 时刻、`AppTransaction` 的签名时刻）；签名时刻是 App Store 服务器的时钟，本机改不了。
public enum EntitlementPolicy {

    /// 见类型注释。`transactions` 可以含任何商品、任何验证结果、任何顺序。
    public static func evaluate(
        transactions: [EntitlementTransaction], now: Date, trustedFloor: Date? = nil
    ) -> EntitlementState {
        let verified = transactions.filter(\.isVerified)
        let at = effectiveNow(now: now, trustedFloor: trustedFloor, transactions: verified)

        let unlocks = verified.filter { $0.product == .unlock }
        if unlocks.contains(where: { $0.revocationDate == nil }) {
            return .unlocked
        }

        let trials = verified.filter { $0.product == .trial && $0.ownership == .purchased }
        let trialEnd = trials.map(\.purchaseDate).min().map { $0.addingTimeInterval(AppCoreConstants.Entitlement.trialLength) }
        if let trialEnd, at < trialEnd, trials.contains(where: { $0.revocationDate == nil }) {
            return .trialActive(until: trialEnd)
        }

        if let revokedAt = (unlocks + trials).compactMap(\.revocationDate).max() {
            return .revoked(at: revokedAt)
        }
        if let trialEnd {
            return .trialExpired(endedAt: trialEnd)
        }
        return .trialAvailable
    }

    /// 判定所用的时刻：设备时刻、调用方给的下限、已验证交易的签名时刻三者取最晚（R-P5-B2）。
    public static func effectiveNow(
        now: Date, trustedFloor: Date?, transactions: [EntitlementTransaction]
    ) -> Date {
        let signed = transactions.filter(\.isVerified).map(\.signedDate).max()
        return [now, trustedFloor, signed].compactMap { $0 }.max() ?? now
    }
}
