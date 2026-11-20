import AppCore
import AppPresentation
import Foundation
import Testing

/// 付费墙的模型（阶段 6 第 3.5 节、裁定 R-P6-8，指南 3.1.1、3.1.2; three tiers since 20 November 2026）：报价只来自 App Store、the yearly
/// plan selected by default、its trial only for an eligible Apple Account、拿不到价格就不让买、the per-month equivalent, the anchor
/// and the early-bird label worked out from App Store prices、购买与恢复的结果映射、进行中不重复调用端口。假端口见
/// `Fakes/FakeEntitlementPort`。
@Suite("付费墙模型")
@MainActor
struct PaywallModelTests {

    static let at = Date(timeIntervalSince1970: 1_800_000_000)
    static let trialEnd = at.addingTimeInterval(14 * 86_400)
    static let usd = Locale(identifier: "en_US")

    static func price(_ amount: Decimal, _ currency: String = "USD") -> EntitlementPrice {
        EntitlementPrice(amount: amount, currencyCode: currency, locale: usd)
    }

    static func yearly(price display: String = "$39.99", amount: Decimal = Decimal(string: "39.99")!, trialDays: Int? = 14) -> EntitlementProductInfo {
        EntitlementProductInfo(product: .yearly, displayName: "Yearly", displayPrice: display, price: price(amount), freeTrialDays: trialDays)
    }

    static let monthly = EntitlementProductInfo(
        product: .monthly, displayName: "Monthly", displayPrice: "$7.99", price: price(Decimal(string: "7.99")!)
    )

    static func lifetime(price display: String = "$99.99", amount: Decimal = Decimal(string: "99.99")!) -> EntitlementProductInfo {
        EntitlementProductInfo(product: .lifetime, displayName: "Lifetime", displayPrice: display, price: price(amount))
    }

    static var all: [EntitlementProductInfo] { [yearly(), monthly, lifetime()] }

    static var trialSubscription: EntitlementState {
        .subscribed(EntitlementSubscription(product: .yearly, periodStart: at, expiresAt: trialEnd, isTrial: true, willRenew: true))
    }

    /// 一个已读到商品的付费墙。
    static func loadedModel(
        entitlement: EntitlementState?, products: [EntitlementProductInfo] = all, entryPoint: PaywallEntryPoint = .locked
    ) async -> (PaywallModel, FakeEntitlementPort) {
        let port = FakeEntitlementPort(entitlement: entitlement)
        port.productsResult = .success(products)
        let model = PaywallModel(port: port, entryPoint: entryPoint)
        await model.load()
        return (model, port)
    }

    /// 端口调用（读商品与 `cachedEntitlement` 之外：购买与恢复）。
    static func storeCalls(_ port: FakeEntitlementPort) -> [String] {
        port.calls.filter { $0.hasPrefix("purchase(") || $0 == "restorePurchases" }
    }

    static func purchaseCall(_ product: EntitlementProduct) -> String {
        "purchase(\(product.rawValue))"
    }

    /// 让出主 actor，直到条件成立（有上限，不会挂死测试）。
    static func waitUntil(_ condition: () -> Bool) async {
        var spins = 0
        while !condition(), spins < 1_000 {
            spins += 1
            await Task.yield()
        }
    }

    // MARK: - 报价

    @Test("Offer: three plans in order yearly, monthly, lifetime; the yearly selected by default; prices exactly as the App Store gives them")
    func threePlansYearlySelected() async {
        let (model, _) = await Self.loadedModel(entitlement: .neverSubscribed)
        guard case .ready(let offer) = model.phase else {
            Issue.record("not ready: \(model.phase)")
            return
        }
        #expect(offer.plans.map(\.product) == [.yearly, .monthly, .lifetime])
        #expect(offer.plans.map(\.displayPrice) == ["$39.99", "$7.99", "$99.99"])
        #expect(model.selection == .yearly)
        #expect(model.selectedPlan?.product == .yearly)
        #expect(offer.defaultSelection == .yearly)
    }

    @Test("Offer: the yearly plan's trial only when StoreKit says the Apple Account is eligible; never on monthly or lifetime")
    func trialOnlyForEligibleAccounts() async {
        let (eligible, _) = await Self.loadedModel(entitlement: .neverSubscribed)
        #expect(eligible.offer?.trial?.freeTrialDays == 14)
        #expect(eligible.offer?.plan(.monthly)?.freeTrialDays == nil)
        #expect(eligible.offer?.plan(.lifetime)?.freeTrialDays == nil)
        let (ineligible, _) = await Self.loadedModel(
            entitlement: .expired(endedAt: Self.at, wasTrial: true), products: [Self.yearly(trialDays: nil), Self.monthly, Self.lifetime()]
        )
        #expect(ineligible.offer?.trial == nil)
        #expect(ineligible.offer?.yearly != nil)
        #expect(ineligible.selection == .yearly, "the yearly plan stays the default without its trial")
        let (zero, _) = await Self.loadedModel(entitlement: .neverSubscribed, products: [Self.yearly(trialDays: 0)])
        #expect(zero.offer?.trial == nil, "a zero-day offer is no trial")
    }

    @Test("Offer: the per-month equivalent ($39.99 / 12), the monthly anchor (about 5 months) — worked out from App Store prices")
    func derivedLinesFromStorePrices() async {
        let (model, _) = await Self.loadedModel(entitlement: .neverSubscribed)
        #expect(model.offer?.yearly?.perMonthPrice == "$3.33")
        #expect(model.offer?.plan(.monthly)?.monthsOfYearly == 5)
        #expect(model.offer?.plan(.lifetime)?.perMonthPrice == nil)
        // Another storefront: the same rules on its own prices and currency.
        let euro = EntitlementPrice(amount: 48, currencyCode: "EUR", locale: Locale(identifier: "de_DE"))
        let euroYearly = EntitlementProductInfo(product: .yearly, displayName: "Jährlich", displayPrice: "48,00 €", price: euro)
        let euroMonthly = EntitlementProductInfo(
            product: .monthly, displayName: "Monatlich", displayPrice: "8,00 €",
            price: EntitlementPrice(amount: 8, currencyCode: "EUR", locale: Locale(identifier: "de_DE"))
        )
        let (other, _) = await Self.loadedModel(entitlement: .neverSubscribed, products: [euroYearly, euroMonthly])
        #expect(other.offer?.yearly?.perMonthPrice == euro.formatted(4))
        #expect(other.offer?.plan(.monthly)?.monthsOfYearly == 6)
        // No anchor without the yearly price, or across currencies.
        let (alone, _) = await Self.loadedModel(entitlement: .neverSubscribed, products: [Self.monthly])
        #expect(alone.offer?.plan(.monthly)?.monthsOfYearly == nil)
        let (mixed, _) = await Self.loadedModel(entitlement: .neverSubscribed, products: [euroYearly, Self.monthly])
        #expect(mixed.offer?.plan(.monthly)?.monthsOfYearly == nil)
    }

    @Test("Early-bird: the lifetime's label while its price is below twice the yearly ($59.99), none at the regular $99.99 or without a yearly price")
    func earlyBirdLabel() async {
        let (early, _) = await Self.loadedModel(
            entitlement: .neverSubscribed, products: [Self.yearly(), Self.lifetime(price: "$59.99", amount: Decimal(string: "59.99")!)]
        )
        #expect(early.offer?.plan(.lifetime)?.isEarlyBird == true)
        let (regular, _) = await Self.loadedModel(entitlement: .neverSubscribed)
        #expect(regular.offer?.plan(.lifetime)?.isEarlyBird == false)
        let (alone, _) = await Self.loadedModel(
            entitlement: .neverSubscribed, products: [Self.lifetime(price: "$59.99", amount: Decimal(string: "59.99")!)]
        )
        #expect(alone.offer?.plan(.lifetime)?.isEarlyBird == false, "nothing to measure against")
        #expect(AppCoreConstants.Entitlement.earlyBirdBelowYearlyMultiple == 2)
    }

    @Test("Current plan: a subscriber's plan is marked and not purchasable; the default moves to the next plan; a trial subscriber sees no trial")
    func currentPlanIsMarked() async {
        let (model, port) = await Self.loadedModel(entitlement: Self.trialSubscription, products: [Self.yearly(trialDays: nil), Self.monthly, Self.lifetime()])
        #expect(model.offer?.plan(.yearly)?.isCurrent == true)
        #expect(model.offer?.plan(.monthly)?.isCurrent == false)
        #expect(model.selection == .monthly, "the current plan is not selectable")
        model.select(.yearly)
        #expect(model.selection == .monthly)
        await model.purchase(.yearly)
        #expect(Self.storeCalls(port).isEmpty, "the current plan is not bought again")
        model.select(.lifetime)
        #expect(model.selection == .lifetime)
        let (lifetimeOwner, _) = await Self.loadedModel(entitlement: .unlocked)
        #expect(lifetimeOwner.offer?.plan(.lifetime)?.isCurrent == true)
    }

    @Test("付费墙：商品读取抛错 → unavailable；没有一个方案有价格 → unavailable；one plan priced → that plan alone")
    func unavailableWithoutPrices() async {
        let port = FakeEntitlementPort(entitlement: .neverSubscribed)
        port.productsResult = .failure(FakePortError.scripted)
        let failed = PaywallModel(port: port, entryPoint: .locked)
        #expect(failed.phase == .loading)
        await failed.load()
        #expect(failed.phase == .unavailable)
        #expect(failed.offer == nil)
        #expect(failed.selection == nil)
        #expect(failed.failure == nil, "读不到商品由阶段表达（Retry），不另弹错误")

        let (empty, _) = await Self.loadedModel(entitlement: .neverSubscribed, products: [])
        #expect(empty.phase == .unavailable)
        let (blank, blankPort) = await Self.loadedModel(entitlement: .neverSubscribed, products: [Self.yearly(price: " "), Self.lifetime(price: "")])
        #expect(blank.phase == .unavailable)
        await blank.startTrial()
        await blank.purchaseSelected()
        await blank.purchase(.lifetime)
        #expect(Self.storeCalls(blankPort).isEmpty, "没有价格不许买")
        let (lifetimeOnly, _) = await Self.loadedModel(entitlement: .neverSubscribed, products: [Self.yearly(price: ""), Self.lifetime()])
        #expect(lifetimeOnly.offer?.plans.map(\.product) == [.lifetime])
        #expect(lifetimeOnly.selection == .lifetime)
    }

    @Test("重试：unavailable 时 load 再读一次商品；已就绪时 load 不再读")
    func retryReloadsOnlyWhenUnavailable() async {
        let port = FakeEntitlementPort(entitlement: .neverSubscribed)
        port.productsResult = .failure(FakePortError.scripted)
        let model = PaywallModel(port: port, entryPoint: .locked)
        await model.load()
        #expect(model.phase == .unavailable)
        port.productsResult = .success(Self.all)
        await model.load()
        #expect(model.offer?.plans.count == 3)
        await model.load()
        #expect(port.calls.filter { $0 == "entitlementProducts" }.count == 2)
    }

    // MARK: - 购买

    @Test("Selection: a tap selects the plan; Buy buys the selected one; Start free trial buys the yearly plan")
    func selectionDecidesThePurchase() async {
        let (model, port) = await Self.loadedModel(entitlement: .neverSubscribed)
        port.purchaseResult = .success(.cancelled)
        model.select(.lifetime)
        #expect(model.selection == .lifetime)
        await model.purchaseSelected()
        model.select(.monthly)
        await model.purchaseSelected()
        await model.startTrial()
        #expect(Self.storeCalls(port) == [Self.purchaseCall(.lifetime), Self.purchaseCall(.monthly), Self.purchaseCall(.yearly)])
        #expect(model.selection == .yearly, "starting the trial selects the yearly plan")
        let (ineligible, ineligiblePort) = await Self.loadedModel(
            entitlement: .expired(endedAt: Self.at, wasTrial: true), products: [Self.yearly(trialDays: nil)]
        )
        await ineligible.startTrial()
        #expect(Self.storeCalls(ineligiblePort).isEmpty, "no trial to start for an ineligible Apple Account")
    }

    @Test("购买：purchased 且权益变放行 → done；purchased 但权益未到（等更新流）→ 保持 working 直到转换")
    func purchasedWaitsForTheTransition() async {
        let (admitted, admittedPort) = await Self.loadedModel(entitlement: .neverSubscribed)
        admittedPort.purchaseResult = .success(.purchased)
        admittedPort.onPurchase = { _ in admittedPort.entitlement = Self.trialSubscription }
        await admitted.startTrial()
        #expect(admitted.phase == .done)
        #expect(Self.storeCalls(admittedPort) == [Self.purchaseCall(.yearly)])

        let (waiting, port) = await Self.loadedModel(entitlement: .expired(endedAt: Self.at, wasTrial: true))
        port.purchaseResult = .success(.purchased)
        await waiting.purchase(.lifetime)
        #expect(waiting.phase == .working(.lifetime), "交易到了、权益还没转换：继续转圈")
        #expect(waiting.isWorking)
        await waiting.restore()
        await waiting.purchaseSelected()
        #expect(Self.storeCalls(port) == [Self.purchaseCall(.lifetime)], "等转换期间不再调用端口")
        port.entitlement = .unlocked
        #expect(waiting.phase == .done)
        #expect(!waiting.isWorking)
        #expect(waiting.failure == nil)
    }

    @Test("A subscriber buying the lifetime: purchased → done at once (already admitted, the purchase is verified)")
    func subscriberBuysLifetime() async {
        let (model, port) = await Self.loadedModel(entitlement: Self.trialSubscription, products: [Self.yearly(trialDays: nil), Self.lifetime()])
        port.purchaseResult = .success(.purchased)
        port.onPurchase = { _ in port.entitlement = .unlocked }
        await model.purchase(.lifetime)
        #expect(model.phase == .done)
    }

    @Test("购买：pending → awaitingApproval（批准后权益变了、放行 → done; a subscriber waits for the change too）；cancelled → ready；unverified → purchaseUnverified")
    func purchaseOutcomes() async {
        let (pending, pendingPort) = await Self.loadedModel(entitlement: .expired(endedAt: Self.at, wasTrial: true))
        pendingPort.purchaseResult = .success(.pending)
        await pending.purchaseSelected()
        #expect(pending.phase == .awaitingApproval)
        #expect(pending.failure == nil)
        pendingPort.entitlement = .unlocked
        #expect(pending.phase == .done, "家长批准经更新流到达")

        let (subscriber, subscriberPort) = await Self.loadedModel(entitlement: Self.trialSubscription, products: [Self.yearly(trialDays: nil), Self.lifetime()])
        subscriberPort.purchaseResult = .success(.pending)
        await subscriber.purchase(.lifetime)
        #expect(subscriber.phase == .awaitingApproval, "already admitted: the approval is still awaited")
        subscriberPort.entitlement = .unlocked
        #expect(subscriber.phase == .done)

        let (cancelled, cancelledPort) = await Self.loadedModel(entitlement: .neverSubscribed)
        cancelledPort.purchaseResult = .success(.cancelled)
        await cancelled.startTrial()
        #expect(cancelled.phase == .ready(PaywallOffer(products: Self.all, entitlement: .neverSubscribed)!))
        #expect(cancelled.failure == nil)

        let (unverified, unverifiedPort) = await Self.loadedModel(entitlement: .neverSubscribed)
        unverifiedPort.purchaseResult = .success(.unverified)
        await unverified.startTrial()
        #expect(unverified.failure == .purchaseUnverified)
        #expect(unverified.offer?.trial != nil)
    }

    @Test("购买：端口抛错 → purchaseFailed、回 ready；下一次购买前清掉 failure")
    func purchaseThrows() async {
        let (model, port) = await Self.loadedModel(entitlement: .neverSubscribed)
        port.purchaseResult = .failure(FakePortError.scripted)
        await model.startTrial()
        #expect(model.failure == .purchaseFailed)
        #expect(model.offer?.plans.count == 3)

        await model.purchaseSelected()
        #expect(model.failure == .purchaseFailed)
        port.purchaseResult = .success(.cancelled)
        await model.purchaseSelected()
        #expect(model.failure == nil)
    }

    @Test("购买中再点 startTrial / purchase / select / restore 不再调用端口；恢复中同样")
    func repeatedTapsWhileWorkingAreIgnored() async {
        let (model, port) = await Self.loadedModel(entitlement: .neverSubscribed)
        port.purchaseResult = .success(.purchased)
        port.holdsCalls = true
        let purchase = Task { await model.startTrial() }
        await Self.waitUntil { !Self.storeCalls(port).isEmpty }
        #expect(model.phase == .working(.yearly))
        #expect(model.isWorking)
        await model.startTrial()
        await model.purchase(.lifetime)
        model.select(.monthly)
        #expect(model.selection == .yearly, "no new selection while a purchase runs")
        await model.restore()
        await model.load()
        #expect(Self.storeCalls(port) == [Self.purchaseCall(.yearly)])
        port.entitlement = Self.trialSubscription
        port.resumeHeldCalls()
        await purchase.value
        #expect(model.phase == .done)

        let (restoring, restorePort) = await Self.loadedModel(entitlement: .expired(endedAt: Self.at, wasTrial: true))
        restorePort.holdsCalls = true
        let restore = Task { await restoring.restore() }
        await Self.waitUntil { !Self.storeCalls(restorePort).isEmpty }
        #expect(restoring.phase == .working(nil))
        await restoring.restore()
        await restoring.purchaseSelected()
        #expect(Self.storeCalls(restorePort) == ["restorePurchases"])
        restorePort.resumeHeldCalls()
        await restore.value
        #expect(restoring.failure == .restoreFoundNothing)
    }

    @Test("报价：购买或恢复开始时留住那一刻的报价——权益转为订阅中之后，进行中与放行之后照旧（年度方案不变成「当前方案」）；取消之后照旧现算")
    func offerHeldFromPurchaseStart() async {
        let start = PaywallOffer(products: Self.all, entitlement: .neverSubscribed)
        let (model, port) = await Self.loadedModel(entitlement: .neverSubscribed)
        port.purchaseResult = .success(.purchased)
        port.holdsCalls = true
        let purchase = Task { await model.startTrial() }
        await Self.waitUntil { !Self.storeCalls(port).isEmpty }
        port.entitlement = Self.trialSubscription
        #expect(model.phase == .working(.yearly))
        #expect(model.offer == start, "购买还没返回：方案不换样子")
        port.resumeHeldCalls()
        await purchase.value
        #expect(model.phase == .done)
        #expect(model.offer == start, "放行之后、收起之前")

        let (restoring, restorePort) = await Self.loadedModel(entitlement: .neverSubscribed)
        restorePort.onRestore = { restorePort.entitlement = .unlocked }
        await restoring.restore()
        #expect(restoring.phase == .done)
        #expect(restoring.offer == start, "恢复成终身：收起之前照旧是开始时的报价")

        let (cancelled, cancelledPort) = await Self.loadedModel(entitlement: nil)
        cancelledPort.purchaseResult = .success(.cancelled)
        await cancelled.purchaseSelected()
        cancelledPort.entitlement = Self.trialSubscription
        #expect(cancelled.offer?.plan(.yearly)?.isCurrent == true, "取消回到读商品之后的样子：照旧随权益现算")
    }

    // MARK: - 恢复

    @Test("恢复：成功且放行 → done；成功仍锁 → restoreFoundNothing；抛错 → storeUnavailable")
    func restoreOutcomes() async {
        let (restored, restoredPort) = await Self.loadedModel(entitlement: .expired(endedAt: Self.at, wasTrial: false))
        restoredPort.onRestore = { restoredPort.entitlement = .unlocked }
        await restored.restore()
        #expect(restored.phase == .done)
        #expect(restored.failure == nil)

        let ended = EntitlementState.expired(endedAt: Self.at, wasTrial: true)
        let (nothing, _) = await Self.loadedModel(entitlement: ended)
        await nothing.restore()
        #expect(nothing.failure == .restoreFoundNothing)
        #expect(nothing.phase == .ready(PaywallOffer(products: Self.all, entitlement: ended)!), "回到恢复之前的样子")

        let refunded = EntitlementState.revoked(at: Self.at)
        let (failed, failedPort) = await Self.loadedModel(entitlement: refunded)
        failedPort.restoreResult = .failure(FakePortError.scripted)
        await failed.restore()
        #expect(failed.failure == .storeUnavailable)
        #expect(failed.phase == .ready(PaywallOffer(products: Self.all, entitlement: refunded)!))
    }

    @Test("恢复不需要先读到商品：没读（设置购买节）或读不到（unavailable）时照样能恢复")
    func restoreWithoutProducts() async {
        let port = FakeEntitlementPort(entitlement: .expired(endedAt: Self.at, wasTrial: true))
        port.onRestore = { port.entitlement = .unlocked }
        let settings = PaywallModel(port: port, entryPoint: .settings)
        await settings.restore()
        #expect(port.calls == ["restorePurchases"], "不先读商品")
        #expect(settings.phase == .done)

        let unavailablePort = FakeEntitlementPort(entitlement: .expired(endedAt: Self.at, wasTrial: true))
        unavailablePort.productsResult = .failure(FakePortError.scripted)
        let unavailable = PaywallModel(port: unavailablePort, entryPoint: .locked)
        await unavailable.load()
        await unavailable.restore()
        #expect(unavailable.failure == .restoreFoundNothing)
        #expect(unavailable.phase == .unavailable)
    }

    // MARK: - 入口

    @Test("The entry point only changes whether the sheet scrolls to what is included (lockedIncluded alone), not the offer or phase")
    func entryPointOnlyChangesTheScroll() async {
        var phases: [PaywallModel.Phase] = []
        for entryPoint in [PaywallEntryPoint.onboarding, .locked, .lockedIncluded, .settings, .sceneTap] {
            let (model, _) = await Self.loadedModel(entitlement: .neverSubscribed, entryPoint: entryPoint)
            #expect(model.entryPoint.scrollsToIncluded == (entryPoint == .lockedIncluded), "\(entryPoint)")
            #expect(model.entryPoint == entryPoint)
            phases.append(model.phase)
        }
        #expect(Set(phases.map { "\($0)" }).count == 1, "报价与阶段不随入口变")
    }
}
