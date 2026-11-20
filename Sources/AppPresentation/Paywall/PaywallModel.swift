import AppCore
import Foundation
import Observation
import os

/// 付费墙的模型（阶段 6 第 3.5 节、裁定 R-P6-8；指南 3.1.1、3.1.2; three tiers since 20 November 2026）：读 App Store 的商品组成报价
///（`PaywallOffer`: yearly, monthly, lifetime）、选一个方案（the yearly plan is selected by default）、开始年度方案的免费试用、买所选的方案、
/// 恢复购买。付费墙（`PaywallSheet`）、引导的试用步（T5）与设置购买节（只用恢复）共用。
///
/// **报价随权益现算**：`offer` / `phase` 每次读都用读到的商品与端口此刻的 `entitlement` 组成——权益在付费墙开着时才判定出来（冷启动
/// ≤ 5 s）或变了，当前方案的标记随之变；视图读 `phase` 时连带观察端口的 `entitlement`。购买或恢复一开始就留住那一刻的报价，直到回到
/// 读商品之后的样子（取消、失败、恢复没找到）：成交后权益一变，现算的报价里方案就成了「当前方案」，付费墙收起、引导的试用一页翻走之前
/// 不换样子。
///
/// **成没成看权益，不看购买结果**：`purchased` 之后等转换回调把端口的 `entitlement` 变为放行才算 `done`（之前保持 `working`；
/// 交易可能稍后才经更新流到达）；`pending`（家长批准）在权益变了且放行时到 `done`（a subscriber who asked for another plan is already
/// admitted, so the approval is what changes the entitlement）。恢复购买成功后仍锁定 = 没有可恢复的。
///
/// 端口调用进行中（读商品、购买、恢复、等转换）重复点按不再调用端口。
@Observable @MainActor
public final class PaywallModel {

    public enum Phase: Sendable, Equatable {
        /// 正在读商品（或还没读）。
        case loading
        /// 可以买（the yearly plan's trial only for an eligible Apple Account）。
        case ready(PaywallOffer)
        /// 读不到商品或没有一个方案有价格：不让买，给 Retry；恢复购买照常可用。
        case unavailable
        /// 购买（带商品）或恢复（nil）进行中；购买已成交、权益还没转换时也是它。
        case working(EntitlementProduct?)
        /// 等家长批准（Ask to Buy）。
        case awaitingApproval
        /// 权益已放行（付费墙收起）。
        case done
    }

    /// 内部进度；对外的 `phase` 由它与端口此刻的权益合成。
    private enum Step: Equatable {
        /// 还没读商品（设置购买节只用恢复，不读）。
        case idle
        case loading
        case loaded
        case failedToLoad
        case working(EntitlementProduct?)
        /// 购买已成交，等权益的转换回调。
        case awaitingAccess(EntitlementProduct)
        /// Waiting for a parent's approval; the entitlement when the purchase started (approval is when it changes).
        case awaitingApproval(EntitlementState?)
        case done
    }

    public let entryPoint: PaywallEntryPoint
    public private(set) var failure: PaywallFailure?
    private var step: Step = .idle
    private var products: [EntitlementProductInfo] = []
    /// 购买或恢复开始那一刻的报价（`offer` 在进行中、等转换、等批准与放行之后给它；没读到报价时为 nil）。
    private var heldOffer: PaywallOffer?
    /// The plan the person tapped; nil = the offer's default (the yearly plan). See `selection`.
    private var chosen: EntitlementProduct?
    @ObservationIgnored private let port: any EntitlementPort
    @ObservationIgnored private let logger = Logger(subsystem: "com.longroad.app", category: "paywall")

    public init(port: any EntitlementPort, entryPoint: PaywallEntryPoint) {
        self.port = port
        self.entryPoint = entryPoint
    }

    // MARK: - 状态

    public var phase: Phase {
        switch step {
        case .idle, .loading:
            return .loading
        case .loaded:
            return offer.map(Phase.ready) ?? .unavailable
        case .failedToLoad:
            return .unavailable
        case .working(let product):
            return .working(product)
        case .awaitingAccess(let product):
            return admitsPipelines ? .done : .working(product)
        case .awaitingApproval(let before):
            return admitsPipelines && port.entitlement != before ? .done : .awaitingApproval
        case .done:
            return .done
        }
    }

    /// The selected plan's product: the one tapped while it is in the offer and purchasable, otherwise the offer's default (the
    /// yearly plan); nil without an offer or when nothing can be bought.
    public var selection: EntitlementProduct? {
        guard let offer else { return nil }
        if let chosen, let plan = offer.plan(chosen), !plan.isCurrent {
            return chosen
        }
        return offer.defaultSelection
    }

    /// The selected plan (see `selection`).
    public var selectedPlan: PaywallPlan? {
        guard let selection else { return nil }
        return offer?.plan(selection)
    }

    /// 读到的商品按此刻的权益组成的报价（见 `PaywallOffer`）；没读到或没有一个方案有价格为 nil。购买进行中照样给——条款与价格不因
    /// 按钮转圈而消失。购买或恢复开始之后给开始那一刻的那一份（`heldOffer`；那期间商品不重读，只有当前方案的标记会随权益变）：
    /// 不留的话，试用成交、权益转为订阅中之后现算的年度方案就成了「当前方案」，翻走 / 收起之前的那一下会换样子。
    public var offer: PaywallOffer? {
        switch step {
        case .idle, .loading, .loaded, .failedToLoad:
            PaywallOffer(products: products, entitlement: port.entitlement)
        case .working, .awaitingAccess, .awaitingApproval, .done:
            heldOffer
        }
    }

    /// 端口调用进行中（按钮转圈、操作按钮不可用）：读商品、购买、恢复，或购买已成交、权益还没到。
    public var isWorking: Bool {
        switch step {
        case .loading, .working:
            true
        case .awaitingAccess:
            !admitsPipelines
        case .idle, .loaded, .failedToLoad, .awaitingApproval, .done:
            false
        }
    }

    // MARK: - 操作

    /// 读商品（首次出现与 Retry）。只在还没读、读失败或读到的不成报价时读；进行中与已就绪时什么也不做。
    public func load() async {
        switch step {
        case .idle, .failedToLoad:
            break
        case .loaded where offer == nil:
            break
        case .loaded, .loading, .working, .awaitingAccess, .awaitingApproval, .done:
            return
        }
        step = .loading
        do {
            products = try await port.entitlementProducts()
            step = .loaded
        } catch {
            logger.error("付费墙读取商品失败：\(String(describing: error), privacy: .public)")
            products = []
            step = .failedToLoad
        }
    }

    /// Selects a plan (a tap on its row). Only a plan in the offer that is not the current one; not while a call is in flight.
    public func select(_ product: EntitlementProduct) {
        guard step == .loaded, let plan = offer?.plan(product), !plan.isCurrent else { return }
        chosen = product
    }

    /// Starts the yearly plan's free trial through Apple's sheet (only when the offer carries it: StoreKit says this Apple Account
    /// is eligible). It is the yearly plan's purchase: Apple applies the introductory offer, and the plan renews into the yearly
    /// price unless cancelled.
    public func startTrial() async {
        guard step == .loaded, let trial = offer?.trial else { return }
        chosen = trial.product
        await perform(trial.product)
    }

    /// Buys the selected plan (`selection`).
    public func purchaseSelected() async {
        guard let selection else { return }
        await purchase(selection)
    }

    /// Buys `product` (only a plan in the offer with a price that is not the current one: 拿不到价格就不让买).
    public func purchase(_ product: EntitlementProduct) async {
        guard step == .loaded, let plan = offer?.plan(product), !plan.isCurrent else { return }
        chosen = product
        await perform(product)
    }

    /// 恢复购买。不需要先读到商品（设置购买节不读、读不到商品时也能恢复）；结束后回到恢复之前的样子，除非权益已放行。
    public func restore() async {
        let resting: Step
        switch step {
        case .idle, .loaded, .failedToLoad, .awaitingApproval, .done:
            resting = step
        case .loading, .working, .awaitingAccess:
            return
        }
        failure = nil
        heldOffer = offer
        step = .working(nil)
        do {
            try await port.restorePurchases()
        } catch {
            logger.error("恢复购买失败：\(String(describing: error), privacy: .public)")
            failure = .storeUnavailable
            step = resting
            return
        }
        if admitsPipelines {
            step = .done
        } else {
            failure = .restoreFoundNothing
            step = resting
        }
    }

    // MARK: - 私有

    private var admitsPipelines: Bool {
        port.entitlement?.admitsPipelines ?? false
    }

    private func perform(_ product: EntitlementProduct) async {
        failure = nil
        heldOffer = offer
        let before: EntitlementState? = port.entitlement
        step = .working(product)
        do {
            switch try await port.purchase(product) {
            case .purchased:
                step = .awaitingAccess(product)
            case .pending:
                step = .awaitingApproval(before)

            case .cancelled:
                step = .loaded
            case .unverified:
                failure = .purchaseUnverified
                step = .loaded
            }
        } catch {
            logger.error("购买没有完成：\(String(describing: error), privacy: .public)")
            failure = .purchaseFailed
            step = .loaded
        }
    }
}
