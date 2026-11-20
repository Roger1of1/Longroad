import AppCore
import Foundation

/// 阶段 5 B 线：一次性购买的权益与启动时的数据权利续做（接线；判定与删除的逻辑在 AppCore，有测试）。
extension AppEnvironment {

    /// 启动时一次（`shared()`）：先续做上次没做完的删除（墓碑在时闸一直拒绝），再装权益的转换回调、判定一次，开 StoreKit 的更新流。
    /// The purchase-free build has no StoreKit and opens no update stream (`purchasesAvailable`).
    func startEntitlementsAndDataRights() {
        guard entitlementUpdates == nil else { return }
        let entitlements = self.entitlements
        let purchasesAvailable = self.purchasesAvailable
        entitlementUpdates = Task { [weak self] in
            await self?.resumePendingErasure()
            await entitlements.setTransitionHandler { [weak self] transition in
                await self?.entitlementChanged(transition)
            }
            await entitlements.refresh()
            if purchasesAvailable {
                await entitlements.listenForUpdates()
            }
        }
    }

    /// 付费墙上的三件商品（显示名与本地化价格来自 App Store; the yearly plan's free trial when this Apple Account is eligible）。
    func entitlementProducts() async throws -> [EntitlementProductInfo] {
        try await entitlements.products()
    }

    /// Starts the yearly plan (with its free trial for an eligible Apple Account), the monthly plan or the lifetime purchase;
    /// 之后的状态经转换回调到 `entitlement`。购买之后的重算已经排了转换回调：等它写好 `entitlement` 再返回
    ///（阶段 6 Task 4：付费墙据返回之后的权益判断成没成）。家长待批与稍后才到的交易照样经更新流与转换回调到达。
    func purchase(_ product: EntitlementProduct) async throws -> EntitlementPurchaseOutcome {
        let outcome = try await entitlements.purchase(product)
        await entitlements.waitForTransitions()
        return outcome
    }

    /// 恢复购买（`AppStore.sync()`，可能弹 Apple ID 登录）。同上，等转换回调写好 `entitlement` 再返回：付费墙、锁定叠层与设置购买节
    /// 据它判断「恢复到了」还是「没有可恢复的」——不等的话回调还没在主 actor 上跑，恢复到了也会先报一次没有。
    func restorePurchases() async throws {
        try await entitlements.restore()
        await entitlements.waitForTransitions()
    }

    /// 此刻能不能开始新的专注会话（组件按钮与快捷指令，R-P5-B6）：锁定或删除进行中时不能；进行中的照样能结束、自评。
    func allowsNewFocusSessions() async -> Bool {
        guard !erasure.isPending else { return false }
        return await entitlements.admitsPipelines()
    }

    /// 权益此刻是否放行（不看删除）：快捷指令据此分辨不许开新会话的原因（锁定还是删除在做，`FocusIntentHandler`）。
    func entitlementAdmitsPipelines() async -> Bool {
        await entitlements.admitsPipelines()
    }

    /// 墓碑里有没做完的删除：续做，然后按它回到对应的内存状态。续做失败只记日志（墓碑留着，闸继续拒绝，下次启动再续）。
    private func resumePendingErasure() async {
        do {
            switch try await erasure.resumePending() {
            case .deleteAllData:
                await resetAfterErasure()
            case .disconnectWhoopDeletingData:
                await afterWhoopDisconnect(deletedData: true)
            case .disconnectWhoopKeepingHistory:
                await afterWhoopDisconnect(deletedData: false)
            case nil:
                break
            }
        } catch {
            logger.error("续做上次没做完的删除失败，下次启动再试：\(String(describing: error), privacy: .public)")
        }
    }
}
