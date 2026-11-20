import Foundation
import Synchronization
import Testing
import VitalsCore
@testable import AppCore

/// 记录转换回调。
private final class TransitionLog: Sendable {
    private let value = Mutex<[EntitlementTransition]>([])
    var all: [EntitlementTransition] { value.withLock { $0 } }
    func append(_ transition: EntitlementTransition) { value.withLock { $0.append(transition) } }
}

/// 权益服务（阶段 5 B 线计划第 1 节；R-P5-B2、B6、B7、B8、B14）。
@Suite("权益：服务", .serialized)
struct EntitlementServiceTests {

    private let t0 = EntitlementPolicyTests.t0
    private let day = EntitlementPolicyTests.day
    private var trialEnd: Date { t0.addingTimeInterval(EntitlementPolicyTests.trialLength) }
    private var trial: EntitlementSubscription {
        EntitlementSubscription(product: .yearly, periodStart: t0, expiresAt: trialEnd, isTrial: true)
    }
    private var trialEnded: EntitlementState { .expired(endedAt: trialEnd, wasTrial: true) }

    private func make(
        _ transactions: [EntitlementTransaction] = [], defaults: SharedDefaults = makeDefaults(),
        override: EntitlementState? = nil, firstLoadTimeout: TimeInterval = 5
    ) async -> (EntitlementService, FakePurchaseStore, TestClock, TransitionLog, SharedDefaults) {
        let clock = TestClock(t0)
        let store = FakePurchaseStore(transactions, clock: clock)
        let service = EntitlementService(
            store: store, defaults: defaults, now: clock.closure, override: override, firstLoadTimeout: firstLoadTimeout
        )
        let log = TransitionLog()
        await service.setTransitionHandler { log.append($0) }
        return (service, store, clock, log, defaults)
    }

    @Test("首次判定：读一次 App Store，写访问缓存与最晚时刻，报告一次 nil → 状态的转换")
    func firstEvaluation() async throws {
        let (service, store, _, log, defaults) = await make([EntitlementPolicyTests.trialTx()])
        #expect(await service.state() == .subscribed(trial))
        #expect(await service.admitsPipelines())
        #expect(await store.transactionReads == 1, "之后的判定不再读 App Store")
        await service.waitForTransitions()
        #expect(log.all == [EntitlementTransition(from: nil, to: .subscribed(trial), lockedSince: nil, at: t0)])
        let cache = try #require(EntitlementAccessCache.load(from: defaults))
        #expect(cache.access == .subscribed)
        #expect(cache.expiresAt == trialEnd.timeIntervalSince1970)
        #expect(cache.renews == false, "no renewal info: not known to renew")
        #expect(defaults.defaults.double(forKey: AppCoreConstants.Entitlement.highWaterMarkDefaultsKey) == t0.timeIntervalSince1970)
    }

    @Test("The trial ends with nothing renewed: the first ask after its end re-reads the store once, then locks; lock start = the end")
    func trialExpiresWithoutStoreKitEvent() async throws {
        let (service, store, clock, log, defaults) = await make([EntitlementPolicyTests.trialTx()])
        #expect(await service.admitsPipelines())
        clock.set(trialEnd.addingTimeInterval(3_600))
        #expect(await service.admitsPipelines() == false)
        #expect(await store.transactionReads == 2, "one re-read on crossing the end of the period")
        #expect(await service.admitsPipelines() == false)
        #expect(await store.transactionReads == 2, "only once per period end")
        await service.waitForTransitions()
        #expect(log.all.last == EntitlementTransition(
            from: .subscribed(trial), to: trialEnded, lockedSince: nil, at: trialEnd.addingTimeInterval(3_600)
        ))
        #expect(log.all.last?.becameLocked == true)
        #expect(defaults.defaults.double(forKey: AppCoreConstants.Entitlement.lockedSinceDefaultsKey) == trialEnd.timeIntervalSince1970)
        #expect(EntitlementAccessCache.load(from: defaults)?.access == .locked)
    }

    @Test("The trial renews while the process runs: crossing its end re-reads the store, finds the paid year, never locks")
    func renewalFoundOnCrossing() async throws {
        let (service, store, clock, log, _) = await make([EntitlementPolicyTests.trialTx()])
        #expect(await service.admitsPipelines())
        await store.setTransactions([EntitlementPolicyTests.trialTx(), EntitlementPolicyTests.yearlyTx(at: trialEnd)])
        clock.set(trialEnd.addingTimeInterval(60))
        #expect(await service.admitsPipelines())
        #expect(await service.state().subscription?.isTrial == false)
        #expect(await store.transactionReads == 2)
        await service.waitForTransitions()
        #expect(!log.all.contains { $0.becameLocked }, "a renewal is not a lock")
    }

    @Test("Statuses are read with the transactions: a billing grace period keeps access; a failed status read keeps the last ones")
    func statusesKeepGraceAccess() async throws {
        let lapse = t0.addingTimeInterval(EntitlementPolicyTests.year)
        let graceEnd = lapse.addingTimeInterval(16 * day)
        let (service, store, clock, _, defaults) = await make([EntitlementPolicyTests.yearlyTx(at: t0)])
        await store.setRenewals([EntitlementPolicyTests.renewal(state: .inGracePeriod, grace: graceEnd)])
        clock.set(lapse.addingTimeInterval(day))
        #expect(await service.state().subscription?.gracePeriodEndsAt == graceEnd)
        let cache = try #require(EntitlementAccessCache.load(from: defaults))
        #expect(cache.expiresAt == graceEnd.timeIntervalSince1970)
        #expect(cache.renews == false, "a billing problem is not a renewal the widget can count on")
        await store.setStatusFailure(FakeFailure(message: "status down"))
        #expect(await service.refresh().admitsPipelines, "the grace status read before is kept")
        clock.set(graceEnd)
        #expect(await service.state() == .expired(endedAt: lapse, wasTrial: false))
    }

    @Test("锁定 3 天后买了解锁：转换带锁定起点、要求重开回填；回调执行完才清锁定起点")
    func purchaseAfterLockCarriesLockedSince() async throws {
        let (service, _, clock, log, defaults) = await make([EntitlementPolicyTests.trialTx()])
        clock.set(trialEnd.addingTimeInterval(60))
        #expect(await service.state().isLocked)
        clock.set(trialEnd.addingTimeInterval(3 * day))
        #expect(try await service.purchase(.lifetime) == .purchased)
        await service.waitForTransitions()
        let last = try #require(log.all.last)
        #expect(last.to == .unlocked)
        #expect(last.becameAdmitted)
        #expect(last.lockedSince == trialEnd)
        #expect(last.requiresCatchUpBackfill)
        #expect(defaults.defaults.object(forKey: AppCoreConstants.Entitlement.lockedSinceDefaultsKey) == nil)
    }

    @Test("锁定不到一天就放行：不重开回填（日常路径与追赶补得齐）")
    func shortLockDoesNotRearm() async throws {
        let (service, _, clock, log, _) = await make([EntitlementPolicyTests.trialTx()])
        clock.set(trialEnd.addingTimeInterval(60))
        _ = await service.state()
        clock.set(trialEnd.addingTimeInterval(3_600))
        _ = try await service.purchase(.lifetime)
        await service.waitForTransitions()
        let last = try #require(log.all.last)
        #expect(last.becameAdmitted)
        #expect(last.lockedSince == trialEnd)
        #expect(!last.requiresCatchUpBackfill)
    }

    @Test("锁定起点跨进程：上一个进程锁着退出，新进程第一次判定放行时带上它")
    func lockedSinceSurvivesProcesses() async throws {
        let defaults = makeDefaults()
        let (first, store, clock, _, _) = await make([EntitlementPolicyTests.trialTx()], defaults: defaults)
        clock.set(trialEnd.addingTimeInterval(60))
        #expect(await first.state().isLocked)
        await first.waitForTransitions()
        _ = try await store.purchase(.lifetime)
        let unlocked = await store.stored

        let (second, _, clock2, log2, _) = await make(unlocked, defaults: defaults)
        clock2.set(trialEnd.addingTimeInterval(5 * day))
        #expect(await second.state() == .unlocked)
        await second.waitForTransitions()
        #expect(log2.all == [EntitlementTransition(from: nil, to: .unlocked, lockedSince: trialEnd, at: clock2.now)])
        #expect(log2.all.first?.requiresCatchUpBackfill == true)
    }

    @Test("装回调之前流水线先进了闸：判定照常，锁定起点不清；装回调时补报一次（带锁定起点）")
    func handlerInstalledLateGetsReplay() async throws {
        let defaults = makeDefaults()
        let (first, store, clock, _, _) = await make([EntitlementPolicyTests.trialTx()], defaults: defaults)
        clock.set(trialEnd.addingTimeInterval(60))
        #expect(await first.state().isLocked)
        _ = try await store.purchase(.lifetime)
        let unlocked = await store.stored

        let clock2 = TestClock(trialEnd.addingTimeInterval(4 * day))
        let second = EntitlementService(store: FakePurchaseStore(unlocked, clock: clock2), defaults: defaults, now: clock2.closure)
        #expect(await second.admitsPipelines(), "还没装回调就进了闸")
        #expect(defaults.defaults.object(forKey: AppCoreConstants.Entitlement.lockedSinceDefaultsKey) != nil)
        let log = TransitionLog()
        await second.setTransitionHandler { log.append($0) }
        await second.waitForTransitions()
        #expect(log.all == [EntitlementTransition(from: nil, to: .unlocked, lockedSince: trialEnd, at: clock2.now)])
        #expect(log.all.first?.requiresCatchUpBackfill == true)
        #expect(defaults.defaults.object(forKey: AppCoreConstants.Entitlement.lockedSinceDefaultsKey) == nil)
    }

    @Test("回拨时钟：最晚时刻跨进程挡住（R-P5-B2）")
    func highWaterMarkBlocksRollback() async throws {
        let defaults = makeDefaults()
        let (first, _, clock, _, _) = await make([EntitlementPolicyTests.trialTx()], defaults: defaults)
        clock.set(t0.addingTimeInterval(20 * day))
        #expect(await first.state().isLocked)

        let (second, _, clock2, _, _) = await make([EntitlementPolicyTests.trialTx()], defaults: defaults)
        clock2.set(t0.addingTimeInterval(day))
        #expect(await second.state() == trialEnded)
        #expect(
            defaults.defaults.double(forKey: AppCoreConstants.Entitlement.highWaterMarkDefaultsKey)
                == t0.addingTimeInterval(20 * day).timeIntervalSince1970,
            "最晚时刻不随回拨后退"
        )
    }

    @Test("AppTransaction 的签名时刻同样是下限")
    func appTransactionSignedDateIsFloor() async throws {
        let (service, store, clock, _, _) = await make([EntitlementPolicyTests.trialTx()])
        await store.setAppSignedDateForTest(t0.addingTimeInterval(30 * day))
        clock.set(t0.addingTimeInterval(day))
        #expect(await service.state() == trialEnded)
    }

    @Test("App Store 读失败：按缓存判；没有缓存按锁定（fail-closed）；之后刷新成功即更正")
    func loadFailureFallsBackToCache() async throws {
        let defaults = makeDefaults()
        let (fresh, store, _, _, _) = await make([EntitlementPolicyTests.tx(.lifetime)], defaults: defaults)
        await store.setFailure(FakeFailure(message: "storekit down"))
        #expect(await fresh.state() == .neverSubscribed, "没有缓存：锁定")
        await store.setFailure(nil)
        #expect(await fresh.refresh() == .unlocked)

        let (second, store2, _, _, _) = await make([], defaults: defaults)
        await store2.setFailure(FakeFailure(message: "storekit down"))
        #expect(await second.state() == .unlocked, "缓存说已解锁")
    }

    @Test("缓存里的试用过了结束时刻按已结束读")
    func cachedTrialExpires() async throws {
        let defaults = makeDefaults()
        try EntitlementAccessCache(state: .subscribed(trial), recordedAt: t0).save(to: defaults)
        let (service, store, clock, _, _) = await make([], defaults: defaults)
        await store.setFailure(FakeFailure(message: "down"))
        clock.set(trialEnd.addingTimeInterval(-1))
        #expect(await service.state() == .subscribed(trial))
        clock.set(trialEnd)
        #expect(await service.state() == trialEnded)
    }

    @Test("首次载入挂住：到上限按缓存判，不挂住准入")
    func firstLoadTimeout() async throws {
        let (service, store, _, _, _) = await make([EntitlementPolicyTests.tx(.lifetime)], firstLoadTimeout: 0.05)
        await store.setLoadDelay(.seconds(5))
        #expect(await service.admitsPipelines() == false)
    }

    @Test("更新流：来一笔就重读（退款在别处发生）")
    func updatesTriggerRefresh() async throws {
        let (service, store, clock, log, _) = await make([EntitlementPolicyTests.tx(.lifetime)])
        #expect(await service.state() == .unlocked)
        let listener = Task { await service.listenForUpdates() }
        let refundAt = clock.now.addingTimeInterval(60)
        clock.set(refundAt.addingTimeInterval(60))
        await store.setTransactions([EntitlementPolicyTests.tx(.lifetime, revoked: refundAt)])
        store.pushUpdate()
        store.finishUpdates()
        await listener.value
        #expect(await service.state() == .revoked(at: refundAt))
        await service.waitForTransitions()
        #expect(log.all.last?.becameLocked == true)
    }

    @Test("恢复购买：调 App Store 的 sync 再重读")
    func restore() async throws {
        let (service, store, _, _, _) = await make([])
        #expect(await service.state() == .neverSubscribed)
        await store.setTransactions([EntitlementPolicyTests.tx(.lifetime)])
        try await service.restore()
        #expect(await store.restores == 1)
        #expect(await service.state() == .unlocked)
    }

    @Test("DEBUG 覆盖（R-P5-B14）：一律报告覆盖值，不读 App Store")
    func override() async throws {
        let (service, store, _, _, _) = await make([], override: .unlocked)
        #expect(await service.state() == .unlocked)
        #expect(await service.refresh() == .unlocked)
        #expect(await store.transactionReads == 0)
    }

    // MARK: - Purchase-free build (the Beta and Internal configurations, 27 October 2026)

    /// The purchase-free service with its transition log.
    private func makePurchaseFree(defaults: SharedDefaults = makeDefaults()) async -> (EntitlementService, TestClock, TransitionLog) {
        let clock = TestClock(t0)
        let service = EntitlementService.purchaseFree(defaults: defaults, now: clock.closure)
        let log = TransitionLog()
        await service.setTransitionHandler { log.append($0) }
        return (service, clock, log)
    }

    @Test("Purchase-free build: unlocked for good (no trial clock), pipelines admitted, one nil → unlocked transition, nothing written")
    func purchaseFreeIsUnlockedForGood() async throws {
        let defaults = makeDefaults()
        let (service, clock, log) = await makePurchaseFree(defaults: defaults)
        #expect(!service.purchasesAvailable)
        #expect(await service.state() == .unlocked)
        #expect(await service.admitsPipelines())
        clock.set(t0.addingTimeInterval(400 * day))
        #expect(await service.refresh() == .unlocked)
        #expect(await service.admitsPipelines())
        await service.waitForTransitions()
        #expect(log.all == [EntitlementTransition(from: nil, to: .unlocked, lockedSince: nil, at: t0)])
        #expect(EntitlementAccessCache.load(from: defaults) == nil, "no access cache: the widget does not read one in this build")
        for key in [AppCoreConstants.Entitlement.highWaterMarkDefaultsKey, AppCoreConstants.Entitlement.lockedSinceDefaultsKey] {
            #expect(defaults.defaults.object(forKey: key) == nil, "\(key)")
        }
    }

    @Test("Purchase-free build: a locked cache left by an earlier install is neither read nor rewritten")
    func purchaseFreeIgnoresAStaleCache() async throws {
        let defaults = makeDefaults()
        let stale = EntitlementAccessCache(state: .expired(endedAt: t0.addingTimeInterval(-day), wasTrial: true), recordedAt: t0)
        try stale.save(to: defaults)
        let (service, _, _) = await makePurchaseFree(defaults: defaults)
        #expect(await service.state() == .unlocked)
        #expect(EntitlementAccessCache.load(from: defaults) == stale)
    }

    @Test("Purchase-free build: purchase, restore and products throw; the update stream returns at once")
    func purchaseFreeHasNoStore() async throws {
        let (service, _, _) = await makePurchaseFree()
        for product in EntitlementProduct.allCases {
            await #expect(throws: EntitlementService.PurchasesUnavailable()) { try await service.purchase(product) }
        }
        await #expect(throws: EntitlementService.PurchasesUnavailable()) { try await service.restore() }
        await #expect(throws: EntitlementService.PurchasesUnavailable()) { _ = try await service.products() }
        await service.listenForUpdates()
        #expect(await service.state() == .unlocked)
    }

    @Test("Purchase-free build reports no purchases; a build with a store reports them, DEBUG override or not")
    func purchasesAvailableFollowsTheStore() async throws {
        let (withStore, _, _, _, _) = await make([])
        #expect(withStore.purchasesAvailable)
        let (overridden, _, _, _, _) = await make([], override: .expired(endedAt: t0, wasTrial: true))
        #expect(overridden.purchasesAvailable)
        #expect(await overridden.state() == .expired(endedAt: t0, wasTrial: true), "the override still applies where there is a store")
        let (service, _, _) = await makePurchaseFree()
        #expect(!service.purchasesAvailable)
    }

    @Test("Purchase-free build: a lock start left by an earlier locked install is handed over once (backfill catch-up), then cleared")
    func purchaseFreeHonoursAStaleLockStartOnce() async throws {
        let defaults = makeDefaults()
        let since = t0.addingTimeInterval(-3 * day)
        defaults.defaults.set(since.timeIntervalSince1970, forKey: AppCoreConstants.Entitlement.lockedSinceDefaultsKey)
        let (service, _, log) = await makePurchaseFree(defaults: defaults)
        #expect(await service.state() == .unlocked)
        await service.waitForTransitions()
        let transition = try #require(log.all.first)
        #expect(log.all.count == 1)
        #expect(transition.becameAdmitted && transition.lockedSince == since && transition.requiresCatchUpBackfill)
        #expect(defaults.defaults.object(forKey: AppCoreConstants.Entitlement.lockedSinceDefaultsKey) == nil)
    }

    @Test("Access cache JSON: a subscription carries its access end (seconds) and whether it renews; locked and lifetime carry neither")
    func cacheShape() throws {
        let renewing = EntitlementSubscription(product: .yearly, periodStart: t0, expiresAt: trialEnd, isTrial: true, willRenew: true)
        let cache = EntitlementAccessCache(state: .subscribed(renewing), recordedAt: t0)
        let object = try #require(try JSONSerialization.jsonObject(with: try CanonicalJSON.encode(cache)) as? [String: Any])
        #expect(object["access"] as? String == "subscribed")
        #expect(object["expiresAt"] as? Double == trialEnd.timeIntervalSince1970)
        #expect(object["renews"] as? Bool == true)
        let cancelled = EntitlementSubscription(product: .monthly, periodStart: t0, expiresAt: trialEnd, isTrial: false, willRenew: false)
        #expect(EntitlementAccessCache(state: .subscribed(cancelled), recordedAt: t0).renews == false)
        for locked: EntitlementState in [.revoked(at: t0), .neverSubscribed, trialEnded] {
            let entry = EntitlementAccessCache(state: locked, recordedAt: t0)
            #expect(entry.access == .locked && entry.expiresAt == nil && entry.renews == nil)
        }
        let lifetime = EntitlementAccessCache(state: .unlocked, recordedAt: t0)
        #expect(lifetime.access == .unlocked && lifetime.expiresAt == nil && lifetime.renews == nil)
        #expect(try CanonicalJSON.decode(EntitlementAccessCache.self, from: try CanonicalJSON.encode(cache)) == cache)
    }

}

extension FakePurchaseStore {
    func setAppSignedDateForTest(_ date: Date?) { appSignedDate = date }
}
