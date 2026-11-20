import Foundation
import os

/// 购买的权益（阶段 5 B 线计划第 1 节；three tiers since 20 November 2026）：从 App Store 读交易与订阅状态、按 `EntitlementPolicy` 判定、
/// 把结果交给代际闸的准入（`PipelineGate.installAdmission`）与组合根的转换回调。进程里只建一个（组合根），StoreKit 的更新流只开一次。
///
/// **判定时刻每次现算**：一个订阅期（试用或付费）到点不一定有 StoreKit 事件，所以每次问（`state()` / `admitsPipelines()`）都用此刻与已载入的
/// 交易重算，不缓存布尔值——流水线在访问结束的那一刻之后第一次进闸就被挡住，并在那一次报告「变为锁定」的转换。
///
/// **Crossing the end of a period** (20 November 2026): a subscription usually renews at the end of its period, and the renewal
/// may not have reached this process yet (`Transaction.updates` delivers it when it does). So the first ask after the end of the
/// access last reported re-reads the store once (bounded like every read) before judging, and only locks when the renewal is not
/// there. Once per period end: a store that does not answer does not make every ask wait.
///
/// **首次载入**：第一次问时从 App Store 读一次交易（本机缓存），最多等 `firstLoadTimeout`；读失败或超时时按 App Group 的缓存判
///（`EntitlementAccessCache`；没有缓存 = 锁定，fail-closed）。本进程只等这一次，之后只在 `refresh()`（购买、恢复、更新流、组合根回前台，
/// 每次同样有上限）时重读——StoreKit 挂住不会让每次进闸都等满上限；超时的读取不取消，读完照样生效。
///
/// **持久的旁证**（都在 App Group、都不进备份，R-P5-B8）：访问缓存（组件画锁定、冷启动提示）；本机见过的最晚时刻（回拨时钟的下限，
/// R-P5-B2——只随设备时刻前进）；这一段锁定的起点（`lockedSince`，放行时交给转换回调判断要不要重开回填，R-P5-B7）。
///
/// **转换回调**按判定顺序串行执行（一个接一个，不重叠），不在 actor 里等它：回调里要调组合根（主 actor），不能让权益判定跟着挂住。
///
/// DEBUG 构建的覆盖（R-P5-B14）：`override` 非 nil 时一律报告它，不读 App Store（组合根按启动参数传；Release 恒为 nil）。
///
/// **Purchase-free build** (`purchaseFree(defaults:now:)`; the Beta and Internal configurations, `BuildVariant.purchasesAvailable ==
/// false` in the app; decision of 27 October 2026): there is no App Store at all. Every judgement is `.unlocked`, so pipelines are
/// always admitted; nothing is loaded and nothing is written (no access cache, no high-water mark: the widget is compiled with the same
/// condition and does not read the cache), and purchase, restore and products throw `PurchasesUnavailable`. A lock start left in the
/// App Group by an earlier install with purchases is honoured once, as on any unlock, so the first backfill can fill that gap, and is
/// then cleared. It takes no DEBUG override.
public actor EntitlementService {
    public typealias TransitionHandler = @Sendable (EntitlementTransition) async -> Void

    /// Thrown by purchase, restore and products in the purchase-free build (see the type comment).
    public struct PurchasesUnavailable: Error, Equatable {}

    /// The App Store; nil in the purchase-free build (see the type comment).
    private let store: (any PurchaseStoreProviding)?
    private let defaults: SharedDefaults
    private let now: @Sendable () -> Date
    private let override: EntitlementState?
    private let firstLoadTimeout: TimeInterval
    private let logger = Logger(subsystem: "com.longroad.app", category: "entitlement")

    /// 已载入的交易；nil = 还没成功读过。
    private var transactions: [EntitlementTransaction]?
    /// The subscription statuses read with them (kept when a later read of them fails).
    private var renewals: [EntitlementRenewal] = []
    /// The access end for which the store was re-read on crossing it (see the type comment), so it is re-read once.
    private var reloadedForLapse: Date?
    /// `AppTransaction` 的签名时刻（载入时读一次）。
    private var appTransactionSigned: Date?
    /// 在飞的载入：并发的问等同一次。
    private var loading: Task<Void, Never>?
    /// 首次载入已经试过（成败都算）。
    private var firstLoadAttempted = false
    /// 上一次报告出去的状态（转换判定）。
    private var reported: EntitlementState?
    private var transitionHandler: TransitionHandler?
    /// 转换回调的队尾（串行执行）。
    private var handlerTail: Task<Void, Never>?
    /// 更新流只开一次。
    private var listening = false

    /// - `store`：App Store（生产 `StoreKitPurchaseStore`）。
    /// - `defaults`：App Group（缓存、最晚时刻、锁定起点）。
    /// - `now`：设备时钟；判定用的有效时刻另有下限（R-P5-B2）。
    /// - `override`：DEBUG 覆盖（见类型注释）；生产 nil。
    public init(
        store: any PurchaseStoreProviding, defaults: SharedDefaults, now: @escaping @Sendable () -> Date,
        override: EntitlementState? = nil,
        firstLoadTimeout: TimeInterval = AppCoreConstants.Entitlement.firstLoadTimeout
    ) {
        self.init(optionalStore: store, defaults: defaults, now: now, override: override, firstLoadTimeout: firstLoadTimeout)
    }

    /// The purchase-free build (see the type comment): no App Store; every judgement is `.unlocked`. `defaults` is the App Group, read
    /// only for a lock start left by an earlier install.
    public static func purchaseFree(defaults: SharedDefaults, now: @escaping @Sendable () -> Date) -> EntitlementService {
        EntitlementService(
            optionalStore: nil, defaults: defaults, now: now, override: nil, firstLoadTimeout: AppCoreConstants.Entitlement.firstLoadTimeout
        )
    }

    private init(
        optionalStore: (any PurchaseStoreProviding)?, defaults: SharedDefaults, now: @escaping @Sendable () -> Date,
        override: EntitlementState?, firstLoadTimeout: TimeInterval
    ) {
        store = optionalStore
        self.defaults = defaults
        self.now = now
        self.override = override
        self.firstLoadTimeout = firstLoadTimeout
    }

    /// False in the purchase-free build (see the type comment).
    public nonisolated var purchasesAvailable: Bool {
        store != nil
    }

    /// 装转换回调（组合根建好后装一次）。装之前已经判定过（启动时流水线先进了闸）：把此刻的状态补报一次（`from == nil`，放行时带上
    /// 锁定起点）——没有回调时的判定不清锁定起点，补报的这一次照样能据它重开回填。
    public func setTransitionHandler(_ handler: @escaping TransitionHandler) {
        transitionHandler = handler
        guard let reported else { return }
        let lockedSince = reported.admitsPipelines ? storedDate(AppCoreConstants.Entitlement.lockedSinceDefaultsKey) : nil
        enqueue(EntitlementTransition(from: nil, to: reported, lockedSince: lockedSince, at: now()))
    }

    // MARK: - 判定

    /// 此刻的状态（没载入过先载入，见类型注释「首次载入」；re-read once on crossing the end of the access last reported, see
    /// "Crossing the end of a period").
    public func state() async -> EntitlementState {
        if purchasesAvailable, override == nil {
            if transactions == nil {
                await loadOnce()
            } else if let lapse = lapsedAccessEnd(), lapse != reloadedForLapse {
                reloadedForLapse = lapse
                await loadBounded(sharingInFlight: true)
            }
        }
        return evaluate()
    }

    /// 代际闸的准入：此刻放行流水线吗（R-P5-B3、B5）。
    public func admitsPipelines() async -> Bool {
        await state().admitsPipelines
    }

    /// 重读 App Store 的交易再判定（购买、恢复、更新流、回前台）。读失败保留之前载入的交易。
    @discardableResult
    public func refresh() async -> EntitlementState {
        guard purchasesAvailable, override == nil else { return evaluate() }
        await loadBounded(sharingInFlight: false)
        return evaluate()
    }

    // MARK: - 购买

    /// 买一件商品；之后照样从交易重算（结果只给付费墙显示用）。
    public func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome {
        let outcome = try await requireStore().purchase(product)
        await refresh()
        return outcome
    }

    /// 恢复购买（`AppStore.sync()`），然后重算。
    public func restore() async throws {
        try await requireStore().restore()
        await refresh()
    }

    /// The paywall's three products (with the yearly plan's free trial when this Apple Account is eligible).
    public func products() async throws -> [EntitlementProductInfo] {
        try await requireStore().products()
    }

    /// `Transaction.updates`：每来一笔就重算。进程里只开一次（重复调用直接返回）；流结束才返回。The purchase-free build has no
    /// stream: returns at once.
    public func listenForUpdates() async {
        guard let store, !listening else { return }
        listening = true
        for await _ in store.updates() {
            await refresh()
        }
    }

    /// 等已排队的转换回调都执行完（测试与组合根的收尾用）。
    public func waitForTransitions() async {
        await handlerTail?.value
    }

    // MARK: - 私有

    /// 首次载入（有上限，见类型注释）。本进程只等一次：StoreKit 挂住时之后的判定直接按缓存，不让每次进闸都等满上限；`refresh()` 照样再试。
    private func loadOnce() async {
        guard !firstLoadAttempted else { return }
        firstLoadAttempted = true
        await loadBounded(sharingInFlight: true)
    }

    /// 读一次交易，最多等 `firstLoadTimeout`（超时不取消，读完照样生效）。`sharingInFlight`：有在飞的读取就等它，而不是另起一次。
    private func loadBounded(sharingInFlight: Bool) async {
        let task: Task<Void, Never>
        if sharingInFlight, let loading {
            task = loading
        } else {
            task = Task { await self.load() }
            loading = task
        }
        let finished: Void? = await withTimeout(seconds: firstLoadTimeout) { await task.value }
        if finished == nil {
            logger.notice("StoreKit 读取交易超过 \(self.firstLoadTimeout, privacy: .public) 秒，先按已有的判定")
        }
        if loading == task { loading = nil }
    }

    private func load() async {
        guard let store else { return }
        do {
            let loaded = try await store.transactions()
            transactions = loaded
            appTransactionSigned = await store.appTransactionSignedDate()
            logger.info("已载入 \(loaded.count, privacy: .public) 笔 App Store 交易")
        } catch {
            logger.error("读取 App Store 交易失败，保留之前的判定：\(String(describing: error), privacy: .public)")
            return
        }
        do {
            renewals = try await store.subscriptionStatuses()
        } catch {
            logger.error(
                "Reading the subscription statuses failed; keeping the ones read before: \(String(describing: error), privacy: .public)"
            )
        }
    }

    /// The end of the access last reported as subscribed, once the effective time has reached it (the plan may have renewed since
    /// the transactions were read); nil otherwise.
    private func lapsedAccessEnd() -> Date? {
        guard case .subscribed(let subscription)? = reported else { return nil }
        let end: Date = subscription.accessEndsAt
        let at: Date = EntitlementPolicy.effectiveNow(
            now: now(), trustedFloor: trustedFloor(), transactions: transactions ?? [], renewals: renewals
        )
        return at >= end ? end : nil
    }

    /// 用此刻与已载入的交易判定（没载入成功过就按缓存，没有缓存按锁定），记账，必要时排一次转换回调。
    private func evaluate() -> EntitlementState {
        let at = now()
        let state: EntitlementState
        if !purchasesAvailable {
            // The purchase-free build: unlocked for good, and nothing written (see the type comment).
            state = .unlocked
        } else if let override {
            state = override
            // DEBUG 覆盖也写缓存：组件按同一个锁定状态画（UI 阶段核对锁定画面）。
            saveCache(state, at: at)
        } else if let transactions {
            state = EntitlementPolicy.evaluate(transactions: transactions, renewals: renewals, now: at, trustedFloor: trustedFloor())
            advanceHighWaterMark(to: at)
            saveCache(state, at: at)
        } else if let cached = EntitlementAccessCache.load(from: defaults) {
            state = cached.state(at: EntitlementPolicy.effectiveNow(now: at, trustedFloor: trustedFloor(), transactions: []))
        } else {
            state = .neverSubscribed
        }
        report(state, at: at)
        return state
    }

    /// 回拨时钟的下限（R-P5-B2）：本机见过的最晚时刻与 `AppTransaction` 的签名时刻（交易自己的签名时刻由 `EntitlementPolicy` 取）。
    private func trustedFloor() -> Date? {
        [storedDate(AppCoreConstants.Entitlement.highWaterMarkDefaultsKey), appTransactionSigned].compactMap { $0 }.max()
    }

    /// 最晚时刻只随设备时刻前进（不随有效时刻：下限不能自己抬自己）。
    private func advanceHighWaterMark(to at: Date) {
        let key = AppCoreConstants.Entitlement.highWaterMarkDefaultsKey
        if let stored = storedDate(key), stored >= at { return }
        defaults.defaults.set(at.timeIntervalSince1970, forKey: key)
    }

    private func saveCache(_ state: EntitlementState, at: Date) {
        if let cached = EntitlementAccessCache.load(from: defaults), cached.state == state { return }
        do {
            try EntitlementAccessCache(state: state, recordedAt: at).save(to: defaults)
        } catch {
            logger.error("权益缓存写入失败：\(String(describing: error), privacy: .public)")
        }
    }

    /// 锁定起点的记与清，状态变化时排转换回调。
    ///
    /// 锁定起点在放行的转换回调**执行完之后**才清（回调里要据它重开回填）：回调执行前进程被杀，下一个进程第一次判定（`from == nil`）
    /// 照样带着它，重开回填是幂等的（`BackfillService.rearm` 只动已完成的回填）。
    private func report(_ state: EntitlementState, at: Date) {
        let key = AppCoreConstants.Entitlement.lockedSinceDefaultsKey
        let lockedSince = storedDate(key)
        if state.isLocked, lockedSince == nil {
            let start = min(state.lockStart ?? at, at)
            defaults.defaults.set(start.timeIntervalSince1970, forKey: key)
        }
        guard state != reported else { return }
        let transition = EntitlementTransition(
            from: reported, to: state, lockedSince: state.admitsPipelines ? lockedSince : nil, at: at
        )
        reported = state
        // 种类公开；带的时刻（订阅期的结束、撤销时刻）是购买记录的精确时刻，不公开（裁定 R-P5-B17）。
        logger.notice(
            "权益：\(Self.kind(of: transition.from), privacy: .public) → \(Self.kind(of: state), privacy: .public)（\(String(describing: state), privacy: .private)）"
        )
        // 还没装回调（启动时流水线先进了闸）：不排队、不清锁定起点，装回调时补报（`setTransitionHandler`）。
        guard transitionHandler != nil else { return }
        enqueue(transition)
    }

    /// 排一次转换回调（串行）；放行的那次执行完才清锁定起点。
    private func enqueue(_ transition: EntitlementTransition) {
        let handler = transitionHandler
        let previous = handlerTail
        handlerTail = Task {
            await previous?.value
            await handler?(transition)
            if let since = transition.lockedSince {
                self.clearLockedSince(ifEqualTo: since)
            }
        }
    }

    /// 放行的转换回调执行完：清掉锁定起点（只清回调看到的那一个——期间又锁定时起点已是新的一段，不能清）。
    private func clearLockedSince(ifEqualTo since: Date) {
        let key = AppCoreConstants.Entitlement.lockedSinceDefaultsKey
        guard let stored = storedDate(key), stored == since, !evaluateQuietly().isLocked else { return }
        defaults.defaults.removeObject(forKey: key)
    }

    /// 只判定、不记账（清锁定起点前核对此刻仍放行）。
    private func evaluateQuietly() -> EntitlementState {
        if !purchasesAvailable { return .unlocked }
        if let override { return override }
        guard let transactions else { return reported ?? .neverSubscribed }
        return EntitlementPolicy.evaluate(transactions: transactions, renewals: renewals, now: now(), trustedFloor: trustedFloor())
    }

    /// The App Store, or `PurchasesUnavailable` in the purchase-free build.
    private func requireStore() throws -> any PurchaseStoreProviding {
        guard let store else { throw PurchasesUnavailable() }
        return store
    }

    private func storedDate(_ key: String) -> Date? {
        guard defaults.defaults.object(forKey: key) != nil else { return nil }
        return Date(timeIntervalSince1970: defaults.defaults.double(forKey: key))
    }

    /// 日志里公开的那一半：只有种类，不带时刻（R-P5-B17）。
    private static func kind(of state: EntitlementState?) -> String {
        switch state {
        case nil: "none"
        case .neverSubscribed: "neverSubscribed"
        case .subscribed(let subscription): subscription.isTrial ? "subscribedTrial" : "subscribed"
        case .expired: "expired"
        case .unlocked: "unlocked"
        case .revoked: "revoked"
        }
    }
}
