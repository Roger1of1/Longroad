import Foundation

/// 最新结算相对「现在」的新鲜度（规格 10.6「绝不用旧值冒充今日值」）。由 `SceneInputsBuilder.freshness` 判定，
/// `SceneInputsBuilder.facts` 据此改写事实位。
public enum SettlementFreshness: Sendable, Equatable {
    /// 最新结算就是当前周期的：事实位照抄。
    case current
    /// 库里已有比结算更新的周期（今晨的 recovery 还没打分，但周期与主睡眠已拉回）：按「未 SCORED」画线稿，
    /// `hasSleepRecord` 是今晨主睡眠是否已在库里（预报只需要睡眠记录，天空照常）。
    case pendingNewerCycle(hasSleepRecord: Bool)
    /// 结算距今超过 `AppCoreConstants.Scene.settlementStaleAfter`（WHOOP 断连 / 需重授权）：未 SCORED + 无睡眠记录。
    case stale
}
