import Foundation

/// 权益状态机（阶段 5 B 线计划第 1 节；three tiers since 20 November 2026）：纯函数，时刻全部注入，不读时钟、不碰 StoreKit。
///
/// What counts: only **verified** transactions and statuses (R-P5-B4: `VerificationResult.unverified` can be a forged receipt or a
/// signature check broken by a wrong device clock; neither may change the state), only the person's own (**Family Sharing is not
/// honoured for now**: it is off for every product in App Store Connect, and a family-shared transaction gives nothing), only the
/// three known products, and never a transaction a higher-level plan replaced (`isUpgraded`).
///
/// The judgement, top down, the first that holds is the result:
/// 1. A lifetime purchase that is not revoked → `.unlocked`.
/// 2. A subscription period (yearly or monthly, in its free trial or paid) that is not revoked and has not ended at the effective
///    time → `.subscribed` (the latest-ending one; with `willRenew` from the verified renewal info).
/// 3. The latest such period has ended, but a verified status says Apple's billing grace period runs past the effective time →
///    `.subscribed` with `gracePeriodEndsAt` (Apple keeps retrying the charge; access continues until the grace period ends).
/// 4. No access, and the latest refund is later than the end of the latest period → `.revoked(at:)`.
/// 5. No access and a period has ended → `.expired(endedAt:wasTrial:)` (the trial, or the subscription, ended and nothing renewed it;
///    this includes Apple's billing retry after the grace period).
/// 6. Otherwise `.neverSubscribed`.
///
/// **有效时刻**（R-P5-B2 回拨时钟）：`max(now, trustedFloor, 已验证交易与订阅状态的最晚签名时刻)`。`trustedFloor` 由调用方给（本机见过的
/// 最晚时刻、`AppTransaction` 的签名时刻）；签名时刻是 App Store 服务器的时钟，本机改不了。Moving the clock back cannot keep a trial or a
/// subscription period alive.
///
/// The free trial is Apple's introductory offer: Apple decides who is eligible (once per subscription group per Apple Account), so
/// there is no trial clock here any more (the $0 "14-day Trial" product and its clock were retired on 20 November 2026).
public enum EntitlementPolicy {

    /// 见类型注释。`transactions` 与 `renewals` 可以含任何商品、任何验证结果、任何顺序。
    public static func evaluate(
        transactions: [EntitlementTransaction], renewals: [EntitlementRenewal] = [], now: Date, trustedFloor: Date? = nil
    ) -> EntitlementState {
        let at = effectiveNow(now: now, trustedFloor: trustedFloor, transactions: transactions, renewals: renewals)
        let counted = transactions.filter { $0.isVerified && $0.ownership == .purchased && $0.product != nil && !$0.isUpgraded }

        if counted.contains(where: { $0.product == .lifetime && $0.revocationDate == nil }) {
            return .unlocked
        }

        let periods = counted.filter { $0.product?.isSubscription == true && $0.revocationDate == nil && $0.expirationDate != nil }
        let renewal = renewalInfo(renewals)
        let active = periods.filter { at < ($0.expirationDate ?? .distantPast) }
        if let current = active.max(by: endsBefore) {
            return .subscribed(subscription(current, grace: nil, renewal: renewal))
        }
        let latest = periods.max(by: endsBefore)
        if let latest, let graceEnd = graceEnd(renewals, at: at) {
            return .subscribed(subscription(latest, grace: graceEnd, renewal: renewal))
        }

        let lastEnd = latest?.expirationDate
        if let revokedAt = counted.compactMap(\.revocationDate).max(), revokedAt >= (lastEnd ?? .distantPast) {
            return .revoked(at: revokedAt)
        }
        if let latest, let lastEnd {
            return .expired(endedAt: lastEnd, wasTrial: latest.isIntroductoryOffer)
        }
        return .neverSubscribed
    }

    /// 判定所用的时刻：设备时刻、调用方给的下限、已验证交易与订阅状态的签名时刻三者取最晚（R-P5-B2）。
    public static func effectiveNow(
        now: Date, trustedFloor: Date?, transactions: [EntitlementTransaction], renewals: [EntitlementRenewal] = []
    ) -> Date {
        let signedTransaction = transactions.filter(\.isVerified).map(\.signedDate).max()
        let signedRenewal = renewals.filter(\.isVerified).compactMap(\.signedDate).max()
        return [now, trustedFloor, signedTransaction, signedRenewal].compactMap { $0 }.max() ?? now
    }

    // MARK: - Private

    /// Orders periods by their end, then by purchase, then by ID (the max is the period that lasts longest).
    private static func endsBefore(_ lhs: EntitlementTransaction, _ rhs: EntitlementTransaction) -> Bool {
        let left = lhs.expirationDate ?? .distantPast
        let right = rhs.expirationDate ?? .distantPast
        if left != right { return left < right }
        if lhs.purchaseDate != rhs.purchaseDate { return lhs.purchaseDate < rhs.purchaseDate }
        return lhs.id < rhs.id
    }

    /// The verified renewal info of the person's own subscription (one group; the first such status).
    private static func renewalInfo(_ renewals: [EntitlementRenewal]) -> EntitlementRenewal? {
        renewals.first { $0.isVerified && $0.ownership == .purchased && $0.product?.isSubscription == true }
    }

    /// The end of Apple's billing grace period, from a verified status of the person's own subscription in that state, when it
    /// runs past `at`.
    private static func graceEnd(_ renewals: [EntitlementRenewal], at: Date) -> Date? {
        renewals
            .filter { $0.isVerified && $0.ownership == .purchased && $0.product?.isSubscription == true && $0.state == .inGracePeriod }
            .compactMap(\.gracePeriodEndsAt)
            .filter { $0 > at }
            .max()
    }

    private static func subscription(
        _ period: EntitlementTransaction, grace: Date?, renewal: EntitlementRenewal?
    ) -> EntitlementSubscription {
        EntitlementSubscription(
            product: period.product ?? .yearly, periodStart: period.purchaseDate, expiresAt: period.expirationDate ?? period.purchaseDate,
            isTrial: period.isIntroductoryOffer, gracePeriodEndsAt: grace, willRenew: renewal?.willAutoRenew
        )
    }
}
