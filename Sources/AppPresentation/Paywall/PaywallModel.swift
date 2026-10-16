import AppCore
import Foundation
import Observation
import os

/// 付费墙的模型（阶段 6 第 3.5 节、裁定 R-P6-8；指南 3.1.1）：读 App Store 的商品组成报价、开始试用、解锁、恢复购买。
/// 付费墙（`PaywallSheet`）、引导的试用步（T5）与设置购买节（只用恢复）共用。
///
/// **报价随权益现算**：`offer` / `phase` 每次读都用读到的商品与端口此刻的 `entitlement` 组成（`PaywallOffer`）——权益在付费墙开着时
/// 才判定出来（冷启动 ≤ 5 s）或变了，试用项随之出现或消失；视图读 `phase` 时连带观察端口的 `entitlement`。购买或恢复一开始就留住
/// 那一刻的报价，直到回到读商品之后的样子（取消、失败、恢复没找到）：成交后权益一变，现算的报价里试用项就消失，付费墙收起、
/// 引导的试用一页翻走之前不换成解锁的条款、价格与导语。
///
/// **成没成看权益，不看购买结果**：`purchased` 之后等转换回调把端口的 `entitlement` 变为放行才算 `done`（之前保持 `working`；
/// 交易可能稍后才经更新流到达）；`pending`（家长批准）同理，批准后到 `done`。恢复购买成功后仍锁定 = 没有可恢复的。
///
/// 端口调用进行中（读商品、购买、恢复、等转换）重复点按不再调用端口。
@Observable @MainActor
public final class PaywallModel {

    public enum Phase: Sendable, Equatable {
        /// 正在读商品（或还没读）。
        case loading
        /// 可以买（试用项只在从没试用过时有）。
        case ready(PaywallOffer)
        /// 读不到商品、缺解锁商品或缺价格：不让买，给 Retry；恢复购买照常可用。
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
        case awaitingApproval
        case done
    }

    public let entryPoint: PaywallEntryPoint
    public private(set) var failure: PaywallFailure?
    private var step: Step = .idle
    private var products: [EntitlementProductInfo] = []
    /// 购买或恢复开始那一刻的报价（`offer` 在进行中、等转换、等批准与放行之后给它；没读到报价时为 nil）。
    private var heldOffer: PaywallOffer?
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
        case .awaitingApproval:
            return admitsPipelines ? .done : .awaitingApproval
        case .done:
            return .done
        }
    }

    /// 读到的商品按此刻的权益组成的报价（见 `PaywallOffer`）；没读到、缺解锁商品或缺价格为 nil。购买进行中照样给——条款与价格不因
    /// 按钮转圈而消失。购买或恢复开始之后给开始那一刻的那一份（`heldOffer`；那期间商品不重读，报价有没有与权益无关，只有试用项会变）：
    /// 不留的话，试用成交、权益转为试用中之后现算的就没了试用项，翻走 / 收起之前的那一下会画成解锁。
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

    /// 有没有「Not Now」（只有引导的试用步，见 `PaywallEntryPoint.offersNotNow`）。
    public var offersNotNow: Bool {
        entryPoint.offersNotNow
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

    /// 开始 14 天试用（只在报价有试用项时）。
    public func startTrial() async {
        guard step == .loaded, let trial = offer?.trial else { return }
        await purchase(trial.product)
    }

    /// 买解锁（只在有报价时：拿不到价格就不让买）。
    public func unlock() async {
        guard step == .loaded, let unlock = offer?.unlock else { return }
        await purchase(unlock.product)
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

    private func purchase(_ product: EntitlementProduct) async {
        failure = nil
        heldOffer = offer
        step = .working(product)
        do {
            switch try await port.purchase(product) {
            case .purchased:
                step = .awaitingAccess(product)
            case .pending:
                step = .awaitingApproval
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
