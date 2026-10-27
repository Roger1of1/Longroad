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
    private var trialEnd: Date { t0.addingTimeInterval(AppCoreConstants.Entitlement.trialLength) }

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
        let (service, store, _, log, defaults) = await make([EntitlementPolicyTests.tx(.trial)])
        #expect(await service.state() == .trialActive(until: trialEnd))
        #expect(await service.admitsPipelines())
        #expect(await store.transactionReads == 1, "之后的判定不再读 App Store")
        await service.waitForTransitions()
        #expect(log.all == [EntitlementTransition(from: nil, to: .trialActive(until: trialEnd), lockedSince: nil, at: t0)])
        let cache = try #require(EntitlementAccessCache.load(from: defaults))
        #expect(cache.access == .trial)
        #expect(cache.trialEndsAt == trialEnd.timeIntervalSince1970)
        #expect(defaults.defaults.double(forKey: AppCoreConstants.Entitlement.highWaterMarkDefaultsKey) == t0.timeIntervalSince1970)
    }

    @Test("试用到点：不经任何 StoreKit 事件，下一次进闸就是锁定，报告一次转换，记下锁定起点 = 试用结束")
    func trialExpiresWithoutStoreKitEvent() async throws {
        let (service, store, clock, log, defaults) = await make([EntitlementPolicyTests.tx(.trial)])
        #expect(await service.admitsPipelines())
        clock.set(trialEnd.addingTimeInterval(3_600))
        #expect(await service.admitsPipelines() == false)
        #expect(await store.transactionReads == 1)
        await service.waitForTransitions()
        #expect(log.all.last == EntitlementTransition(
            from: .trialActive(until: trialEnd), to: .trialExpired(endedAt: trialEnd), lockedSince: nil,
            at: trialEnd.addingTimeInterval(3_600)
        ))
        #expect(log.all.last?.becameLocked == true)
        #expect(defaults.defaults.double(forKey: AppCoreConstants.Entitlement.lockedSinceDefaultsKey) == trialEnd.timeIntervalSince1970)
        #expect(EntitlementAccessCache.load(from: defaults)?.access == .locked)
    }

    @Test("锁定 3 天后买了解锁：转换带锁定起点、要求重开回填；回调执行完才清锁定起点")
    func purchaseAfterLockCarriesLockedSince() async throws {
        let (service, _, clock, log, defaults) = await make([EntitlementPolicyTests.tx(.trial)])
        clock.set(trialEnd.addingTimeInterval(60))
        #expect(await service.state().isLocked)
        clock.set(trialEnd.addingTimeInterval(3 * day))
        #expect(try await service.purchase(.unlock) == .purchased)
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
        let (service, _, clock, log, _) = await make([EntitlementPolicyTests.tx(.trial)])
        clock.set(trialEnd.addingTimeInterval(60))
        _ = await service.state()
        clock.set(trialEnd.addingTimeInterval(3_600))
        _ = try await service.purchase(.unlock)
        await service.waitForTransitions()
        let last = try #require(log.all.last)
        #expect(last.becameAdmitted)
        #expect(last.lockedSince == trialEnd)
        #expect(!last.requiresCatchUpBackfill)
    }

    @Test("锁定起点跨进程：上一个进程锁着退出，新进程第一次判定放行时带上它")
    func lockedSinceSurvivesProcesses() async throws {
        let defaults = makeDefaults()
        let (first, store, clock, _, _) = await make([EntitlementPolicyTests.tx(.trial)], defaults: defaults)
        clock.set(trialEnd.addingTimeInterval(60))
        #expect(await first.state().isLocked)
        await first.waitForTransitions()
        _ = try await store.purchase(.unlock)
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
        let (first, store, clock, _, _) = await make([EntitlementPolicyTests.tx(.trial)], defaults: defaults)
        clock.set(trialEnd.addingTimeInterval(60))
        #expect(await first.state().isLocked)
        _ = try await store.purchase(.unlock)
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
        let (first, _, clock, _, _) = await make([EntitlementPolicyTests.tx(.trial)], defaults: defaults)
        clock.set(t0.addingTimeInterval(20 * day))
        #expect(await first.state().isLocked)

        let (second, _, clock2, _, _) = await make([EntitlementPolicyTests.tx(.trial)], defaults: defaults)
        clock2.set(t0.addingTimeInterval(day))
        #expect(await second.state() == .trialExpired(endedAt: trialEnd))
        #expect(
            defaults.defaults.double(forKey: AppCoreConstants.Entitlement.highWaterMarkDefaultsKey)
                == t0.addingTimeInterval(20 * day).timeIntervalSince1970,
            "最晚时刻不随回拨后退"
        )
    }

    @Test("AppTransaction 的签名时刻同样是下限")
    func appTransactionSignedDateIsFloor() async throws {
        let (service, store, clock, _, _) = await make([EntitlementPolicyTests.tx(.trial)])
        await store.setAppSignedDateForTest(t0.addingTimeInterval(30 * day))
        clock.set(t0.addingTimeInterval(day))
        #expect(await service.state() == .trialExpired(endedAt: trialEnd))
    }

    @Test("App Store 读失败：按缓存判；没有缓存按锁定（fail-closed）；之后刷新成功即更正")
    func loadFailureFallsBackToCache() async throws {
        let defaults = makeDefaults()
        let (fresh, store, _, _, _) = await make([EntitlementPolicyTests.tx(.unlock)], defaults: defaults)
        await store.setFailure(FakeFailure(message: "storekit down"))
        #expect(await fresh.state() == .trialAvailable, "没有缓存：锁定")
        await store.setFailure(nil)
        #expect(await fresh.refresh() == .unlocked)

        let (second, store2, _, _, _) = await make([], defaults: defaults)
        await store2.setFailure(FakeFailure(message: "storekit down"))
        #expect(await second.state() == .unlocked, "缓存说已解锁")
    }

    @Test("缓存里的试用过了结束时刻按已结束读")
    func cachedTrialExpires() async throws {
        let defaults = makeDefaults()
        try EntitlementAccessCache(state: .trialActive(until: trialEnd), recordedAt: t0).save(to: defaults)
        let (service, store, clock, _, _) = await make([], defaults: defaults)
        await store.setFailure(FakeFailure(message: "down"))
        clock.set(trialEnd)
        #expect(await service.state() == .trialExpired(endedAt: trialEnd))
    }

    @Test("首次载入挂住：到上限按缓存判，不挂住准入")
    func firstLoadTimeout() async throws {
        let (service, store, _, _, _) = await make([EntitlementPolicyTests.tx(.unlock)], firstLoadTimeout: 0.05)
        await store.setLoadDelay(.seconds(5))
        #expect(await service.admitsPipelines() == false)
    }

    @Test("更新流：来一笔就重读（退款在别处发生）")
    func updatesTriggerRefresh() async throws {
        let (service, store, clock, log, _) = await make([EntitlementPolicyTests.tx(.unlock)])
        #expect(await service.state() == .unlocked)
        let listener = Task { await service.listenForUpdates() }
        let refundAt = clock.now.addingTimeInterval(60)
        clock.set(refundAt.addingTimeInterval(60))
        await store.setTransactions([EntitlementPolicyTests.tx(.unlock, revoked: refundAt)])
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
        #expect(await service.state() == .trialAvailable)
        await store.setTransactions([EntitlementPolicyTests.tx(.unlock)])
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
        let stale = EntitlementAccessCache(state: .trialExpired(endedAt: t0.addingTimeInterval(-day)), recordedAt: t0)
        try stale.save(to: defaults)
        let (service, _, _) = await makePurchaseFree(defaults: defaults)
        #expect(await service.state() == .unlocked)
        #expect(EntitlementAccessCache.load(from: defaults) == stale)
    }

    @Test("Purchase-free build: purchase, restore and products throw; the update stream returns at once")
    func purchaseFreeHasNoStore() async throws {
        let (service, _, _) = await makePurchaseFree()
        await #expect(throws: EntitlementService.PurchasesUnavailable()) { try await service.purchase(.unlock) }
        await #expect(throws: EntitlementService.PurchasesUnavailable()) { try await service.purchase(.trial) }
        await #expect(throws: EntitlementService.PurchasesUnavailable()) { try await service.restore() }
        await #expect(throws: EntitlementService.PurchasesUnavailable()) { _ = try await service.products() }
        await service.listenForUpdates()
        #expect(await service.state() == .unlocked)
    }

    @Test("Purchase-free build reports no purchases; a build with a store reports them, DEBUG override or not")
    func purchasesAvailableFollowsTheStore() async throws {
        let (withStore, _, _, _, _) = await make([])
        #expect(withStore.purchasesAvailable)
        let (overridden, _, _, _, _) = await make([], override: .trialExpired(endedAt: t0))
        #expect(overridden.purchasesAvailable)
        #expect(await overridden.state() == .trialExpired(endedAt: t0), "the override still applies where there is a store")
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

    @Test("访问缓存的 JSON：试用给结束时刻（秒），锁定与解锁没有")
    func cacheShape() throws {
        let trial = EntitlementAccessCache(state: .trialActive(until: trialEnd), recordedAt: t0)
        let object = try #require(try JSONSerialization.jsonObject(with: try CanonicalJSON.encode(trial)) as? [String: Any])
        #expect(object["access"] as? String == "trial")
        #expect(object["trialEndsAt"] as? Double == trialEnd.timeIntervalSince1970)
        #expect(EntitlementAccessCache(state: .revoked(at: t0), recordedAt: t0).access == .locked)
        #expect(EntitlementAccessCache(state: .trialAvailable, recordedAt: t0).access == .locked)
        #expect(EntitlementAccessCache(state: .unlocked, recordedAt: t0).trialEndsAt == nil)
    }
}

extension FakePurchaseStore {
    func setAppSignedDateForTest(_ date: Date?) { appSignedDate = date }
}
