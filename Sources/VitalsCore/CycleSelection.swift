import Foundation

/// 从一批 WHOOP 周期里挑出「要结算的那一个」。
///
/// WHOOP 的周期是「醒来开始、下次入睡结束」。清晨触发结算时，WHOOP 早已开好
/// 今天这个**进行中**的周期（`end == nil`，start 等于今早起床时刻），而昨夜那觉
/// 属于**刚刚闭合**的上一个周期。要结算的是后者 —— 它的行为窗口是昨天白天，
/// 它的 recovery 就是今早这一份。
public enum CycleSelection {

    /// 最近一个**已闭合**的周期：`isOpen == false` 之中 `start` 最大的那条。
    ///
    /// 按条件挑而不是取数组首尾 —— WHOOP 没有承诺 `/v2/cycle` 的排列方向，
    /// 升序降序都必须挑中同一条。全是开放周期时返回 nil（此时不该结算）。
    public static func latestClosed(in cycles: [CycleRecord]) -> CycleRecord? {
        cycles.filter { !$0.isOpen }.max { $0.start < $1.start }
    }
}
