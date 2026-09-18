import Foundation

/// 从一批 WHOOP 周期里挑出「要结算的那一个」。
///
/// 规格 4.3（2026-09-17 按 developer.whoop.com 三处原文核实，见阶段 2 计划 R-1-1）：
/// WHOOP 周期 = 主睡眠**入睡** → 下一次主睡眠入睡；recovery 由周期**首**那一觉算出，
/// 起床后 SCORED。所以清晨触发结算时，要算的就是 WHOOP 当前**进行中**的周期
/// （`end == nil`）：它的主睡眠是昨夜那觉，它的 recovery 是今早这份，它的 strain
/// 今天才开始累积。「刚闭合」的上一个周期属于前天的 recovery，不是结算对象。
///
/// ```
/// WHOOP 周期 N = [主睡眠 N 入睡 ─────────────────────────── 主睡眠 N+1 入睡)
///                 ├── 主睡眠 N ──┤├──── 白天 N（strain_N、steps_N 累积）────┤
///                 recovery_N 由主睡眠 N 算出，起床后 SCORED
/// ```
public enum CycleSelection {

    /// `start` 最大的那个周期，**不看开闭**。
    ///
    /// 按条件挑而不是取数组首尾 —— WHOOP 没有承诺 `/v2/cycle` 的排列方向，
    /// 升序降序都必须挑中同一条。空数组返回 nil。
    public static func latest(in cycles: [CycleRecord]) -> CycleRecord? {
        cycles.max { $0.start < $1.start }
    }
}
