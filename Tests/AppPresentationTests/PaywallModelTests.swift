import AppCore
import AppPresentation
import Foundation
import Testing

/// 付费墙的模型（阶段 6 第 3.5 节、裁定 R-P6-8，指南 3.1.1）：报价只来自 App Store、试用项只在从没试用过时给、拿不到价格就不让买、
/// 购买与恢复的结果映射、进行中不重复调用端口。假端口见 `Fakes/FakeEntitlementPort`。
@Suite("付费墙模型")
@MainActor
struct PaywallModelTests {

    static let at = Date(timeIntervalSince1970: 1_800_000_000)
    static let trialEnd = at.addingTimeInterval(AppCoreConstants.Entitlement.trialLength)

    static func unlock(price: String = "$8.99") -> EntitlementProductInfo {
        EntitlementProductInfo(product: .unlock, displayName: "Unlock Longroad", displayPrice: price)
    }

    static let trial = EntitlementProductInfo(product: .trial, displayName: "14-Day Free Trial", displayPrice: "$0.00")

    /// 一个已读到商品的付费墙。
    static func loadedModel(
        entitlement: EntitlementState?, products: [EntitlementProductInfo] = [unlock(), trial], entryPoint: PaywallEntryPoint = .locked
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

    /// 让出主 actor，直到条件成立（有上限，不会挂死测试）。
    static func waitUntil(_ condition: () -> Bool) async {
        var spins = 0
        while !condition(), spins < 1_000 {
            spins += 1
            await Task.yield()
        }
    }

    // MARK: - 报价

    @Test("付费墙：trialAvailable 给试用与解锁两项；试用用过（trialExpired / revoked）只给解锁")
    func trialOfferedOnlyBeforeFirstTrial() async {
        let (fresh, _) = await Self.loadedModel(entitlement: .trialAvailable)
        #expect(fresh.phase == .ready(PaywallOffer(trial: Self.trial, unlock: Self.unlock())))

        for used in [EntitlementState.trialExpired(endedAt: Self.at), .revoked(at: Self.at)] {
            let (model, _) = await Self.loadedModel(entitlement: used)
            #expect(model.phase == .ready(PaywallOffer(trial: nil, unlock: Self.unlock())), "\(used)")
            #expect(model.offer?.trial == nil, "\(used)")
        }
    }

    @Test("付费墙：试用中、已解锁、未判定（nil）也只给解锁；权益判定为 trialAvailable 之后报价随之给出试用项")
    func trialFollowsLiveEntitlement() async {
        for state in [EntitlementState.trialActive(until: Self.trialEnd), .unlocked] {
            let (model, _) = await Self.loadedModel(entitlement: state)
            #expect(model.offer == PaywallOffer(trial: nil, unlock: Self.unlock()), "\(state)")
        }
        let (model, port) = await Self.loadedModel(entitlement: nil)
        #expect(model.offer?.trial == nil, "未判定不给试用项")
        port.entitlement = .trialAvailable
        #expect(model.phase == .ready(PaywallOffer(trial: Self.trial, unlock: Self.unlock())))
    }

    @Test("付费墙：商品读取抛错 → unavailable；只有试用没有解锁 → unavailable")
    func unavailableWithoutUnlock() async {
        let port = FakeEntitlementPort(entitlement: .trialAvailable)
        port.productsResult = .failure(FakePortError.scripted)
        let failed = PaywallModel(port: port, entryPoint: .locked)
        #expect(failed.phase == .loading)
        await failed.load()
        #expect(failed.phase == .unavailable)
        #expect(failed.offer == nil)
        #expect(failed.failure == nil, "读不到商品由阶段表达（Retry），不另弹错误")

        let (trialOnly, _) = await Self.loadedModel(entitlement: .trialAvailable, products: [Self.trial])
        #expect(trialOnly.phase == .unavailable)
        let (empty, _) = await Self.loadedModel(entitlement: .trialAvailable, products: [])
        #expect(empty.phase == .unavailable)
    }

    @Test("付费墙：价格原样来自 displayPrice（假店给「$8.99」「¥68.00」）；价格是空的 → unavailable（拿不到价格就不让买）")
    func priceComesOnlyFromTheStore() async {
        for price in ["$8.99", "¥68.00"] {
            let (model, _) = await Self.loadedModel(entitlement: .trialExpired(endedAt: Self.at), products: [Self.unlock(price: price)])
            #expect(model.offer?.unlock.displayPrice == price)
            #expect(model.phase == .ready(PaywallOffer(trial: nil, unlock: Self.unlock(price: price))))
        }
        for blank in ["", "  "] {
            let (model, port) = await Self.loadedModel(entitlement: .trialAvailable, products: [Self.unlock(price: blank), Self.trial])
            #expect(model.phase == .unavailable, "「\(blank)」")
            await model.unlock()
            await model.startTrial()
            #expect(Self.storeCalls(port).isEmpty, "没有价格不许买")
        }
    }

    @Test("重试：unavailable 时 load 再读一次商品；已就绪时 load 不再读")
    func retryReloadsOnlyWhenUnavailable() async {
        let port = FakeEntitlementPort(entitlement: .trialAvailable)
        port.productsResult = .failure(FakePortError.scripted)
        let model = PaywallModel(port: port, entryPoint: .locked)
        await model.load()
        #expect(model.phase == .unavailable)
        port.productsResult = .success([Self.unlock(), Self.trial])
        await model.load()
        #expect(model.phase == .ready(PaywallOffer(trial: Self.trial, unlock: Self.unlock())))
        await model.load()
        #expect(port.calls.filter { $0 == "entitlementProducts" }.count == 2)
    }

    // MARK: - 购买

    @Test("购买：purchased 且权益变放行 → done；purchased 但权益未到（等更新流）→ 保持 working 直到转换")
    func purchasedWaitsForTheTransition() async {
        let (admitted, admittedPort) = await Self.loadedModel(entitlement: .trialAvailable)
        admittedPort.purchaseResult = .success(.purchased)
        admittedPort.onPurchase = { _ in admittedPort.entitlement = .trialActive(until: Self.trialEnd) }
        await admitted.startTrial()
        #expect(admitted.phase == .done)
        #expect(Self.storeCalls(admittedPort) == ["purchase(\(EntitlementProduct.trial.rawValue))"])

        let (waiting, port) = await Self.loadedModel(entitlement: .trialExpired(endedAt: Self.at))
        port.purchaseResult = .success(.purchased)
        await waiting.unlock()
        #expect(waiting.phase == .working(.unlock), "交易到了、权益还没转换：继续转圈")
        #expect(waiting.isWorking)
        await waiting.restore()
        await waiting.unlock()
        #expect(Self.storeCalls(port) == ["purchase(\(EntitlementProduct.unlock.rawValue))"], "等转换期间不再调用端口")
        port.entitlement = .unlocked
        #expect(waiting.phase == .done)
        #expect(!waiting.isWorking)
        #expect(waiting.failure == nil)
    }

    @Test("购买：pending → awaitingApproval（批准后权益放行 → done）；cancelled → ready 且 failure nil；unverified → purchaseUnverified")
    func purchaseOutcomes() async {
        let (pending, pendingPort) = await Self.loadedModel(entitlement: .trialExpired(endedAt: Self.at))
        pendingPort.purchaseResult = .success(.pending)
        await pending.unlock()
        #expect(pending.phase == .awaitingApproval)
        #expect(pending.failure == nil)
        pendingPort.entitlement = .unlocked
        #expect(pending.phase == .done, "家长批准经更新流到达")

        let (cancelled, cancelledPort) = await Self.loadedModel(entitlement: .trialAvailable)
        cancelledPort.purchaseResult = .success(.cancelled)
        await cancelled.startTrial()
        #expect(cancelled.phase == .ready(PaywallOffer(trial: Self.trial, unlock: Self.unlock())))
        #expect(cancelled.failure == nil)

        let (unverified, unverifiedPort) = await Self.loadedModel(entitlement: .trialAvailable)
        unverifiedPort.purchaseResult = .success(.unverified)
        await unverified.startTrial()
        #expect(unverified.failure == .purchaseUnverified)
        #expect(unverified.phase == .ready(PaywallOffer(trial: Self.trial, unlock: Self.unlock())))
    }

    @Test("购买：端口抛错 → purchaseFailed、回 ready；下一次购买前清掉 failure")
    func purchaseThrows() async {
        let (model, port) = await Self.loadedModel(entitlement: .trialAvailable)
        port.purchaseResult = .failure(FakePortError.scripted)
        await model.startTrial()
        #expect(model.failure == .purchaseFailed)
        #expect(model.phase == .ready(PaywallOffer(trial: Self.trial, unlock: Self.unlock())))

        await model.unlock()
        #expect(model.failure == .purchaseFailed)
        port.purchaseResult = .success(.cancelled)
        await model.unlock()
        #expect(model.failure == nil)
    }

    @Test("购买中再点 startTrial / unlock / restore 不再调用端口；恢复中同样")
    func repeatedTapsWhileWorkingAreIgnored() async {
        let (model, port) = await Self.loadedModel(entitlement: .trialAvailable)
        port.purchaseResult = .success(.purchased)
        port.holdsCalls = true
        let purchase = Task { await model.startTrial() }
        await Self.waitUntil { !Self.storeCalls(port).isEmpty }
        #expect(model.phase == .working(.trial))
        #expect(model.isWorking)
        await model.startTrial()
        await model.unlock()
        await model.restore()
        await model.load()
        #expect(Self.storeCalls(port) == ["purchase(\(EntitlementProduct.trial.rawValue))"])
        port.entitlement = .trialActive(until: Self.trialEnd)
        port.resumeHeldCalls()
        await purchase.value
        #expect(model.phase == .done)

        let (restoring, restorePort) = await Self.loadedModel(entitlement: .trialExpired(endedAt: Self.at))
        restorePort.holdsCalls = true
        let restore = Task { await restoring.restore() }
        await Self.waitUntil { !Self.storeCalls(restorePort).isEmpty }
        #expect(restoring.phase == .working(nil))
        await restoring.restore()
        await restoring.unlock()
        #expect(Self.storeCalls(restorePort) == ["restorePurchases"])
        restorePort.resumeHeldCalls()
        await restore.value
        #expect(restoring.failure == .restoreFoundNothing)
    }

    @Test("报价：购买或恢复开始时留住那一刻的报价——交易先到、权益转为试用中，进行中与放行之后照旧有试用项；取消之后照旧现算")
    func offerHeldFromPurchaseStart() async {
        let both = PaywallOffer(trial: Self.trial, unlock: Self.unlock())
        let (model, port) = await Self.loadedModel(entitlement: .trialAvailable)
        port.purchaseResult = .success(.purchased)
        port.holdsCalls = true
        let purchase = Task { await model.startTrial() }
        await Self.waitUntil { !Self.storeCalls(port).isEmpty }
        port.entitlement = .trialActive(until: Self.trialEnd)
        #expect(model.phase == .working(.trial))
        #expect(model.offer == both, "购买还没返回：条款不换成解锁的价格")
        port.resumeHeldCalls()
        await purchase.value
        #expect(model.phase == .done)
        #expect(model.offer == both, "放行之后、收起之前")

        let (restoring, restorePort) = await Self.loadedModel(entitlement: .trialAvailable)
        restorePort.onRestore = { restorePort.entitlement = .unlocked }
        await restoring.restore()
        #expect(restoring.phase == .done)
        #expect(restoring.offer == both, "恢复成已解锁：收起之前照旧是开始时的报价")

        let (cancelled, cancelledPort) = await Self.loadedModel(entitlement: nil)
        cancelledPort.purchaseResult = .success(.cancelled)
        await cancelled.unlock()
        cancelledPort.entitlement = .trialAvailable
        #expect(cancelled.offer == both, "取消回到读商品之后的样子：照旧随权益现算")
    }

    // MARK: - 恢复

    @Test("恢复：成功且放行 → done；成功仍锁 → restoreFoundNothing；抛错 → storeUnavailable")
    func restoreOutcomes() async {
        let (restored, restoredPort) = await Self.loadedModel(entitlement: .trialExpired(endedAt: Self.at))
        restoredPort.onRestore = { restoredPort.entitlement = .unlocked }
        await restored.restore()
        #expect(restored.phase == .done)
        #expect(restored.failure == nil)

        let (nothing, _) = await Self.loadedModel(entitlement: .trialExpired(endedAt: Self.at))
        await nothing.restore()
        #expect(nothing.failure == .restoreFoundNothing)
        #expect(nothing.phase == .ready(PaywallOffer(trial: nil, unlock: Self.unlock())), "回到恢复之前的样子")

        let (failed, failedPort) = await Self.loadedModel(entitlement: .revoked(at: Self.at))
        failedPort.restoreResult = .failure(FakePortError.scripted)
        await failed.restore()
        #expect(failed.failure == .storeUnavailable)
        #expect(failed.phase == .ready(PaywallOffer(trial: nil, unlock: Self.unlock())))
    }

    @Test("恢复不需要先读到商品：没读（设置购买节）或读不到（unavailable）时照样能恢复")
    func restoreWithoutProducts() async {
        let port = FakeEntitlementPort(entitlement: .trialExpired(endedAt: Self.at))
        port.onRestore = { port.entitlement = .unlocked }
        let settings = PaywallModel(port: port, entryPoint: .settings)
        await settings.restore()
        #expect(port.calls == ["restorePurchases"], "不先读商品")
        #expect(settings.phase == .done)

        let unavailablePort = FakeEntitlementPort(entitlement: .trialExpired(endedAt: Self.at))
        unavailablePort.productsResult = .failure(FakePortError.scripted)
        let unavailable = PaywallModel(port: unavailablePort, entryPoint: .locked)
        await unavailable.load()
        await unavailable.restore()
        #expect(unavailable.failure == .restoreFoundNothing)
        #expect(unavailable.phase == .unavailable)
    }

    // MARK: - 入口

    @Test("入口不同只影响「Not Now」是否出现（onboarding 有、locked 无）与打开时滚不滚到功能表（只有 lockedIncluded）")
    func entryPointOnlyChangesNotNow() async {
        var phases: [PaywallModel.Phase] = []
        for entryPoint in [PaywallEntryPoint.onboarding, .locked, .lockedIncluded, .settings, .sceneTap] {
            let (model, _) = await Self.loadedModel(entitlement: .trialAvailable, entryPoint: entryPoint)
            #expect(model.offersNotNow == (entryPoint == .onboarding), "\(entryPoint)")
            #expect(model.entryPoint.scrollsToIncluded == (entryPoint == .lockedIncluded), "\(entryPoint)")
            #expect(model.entryPoint == entryPoint)
            phases.append(model.phase)
        }
        #expect(Set(phases.map { "\($0)" }).count == 1, "报价与阶段不随入口变")
    }

    @Test("试用天数取权益判定的同一个常量（条款里的天数）")
    func trialDaysFollowTheEntitlementConstant() {
        #expect(PaywallOffer.trialDays == 14)
        #expect(Double(PaywallOffer.trialDays) * 86_400 == AppCoreConstants.Entitlement.trialLength)
    }
}
