import Foundation

/// 首次启动回填拉的四类 WHOOP 资源（规格 11.3）。`allCases` 的顺序就是拉取顺序：**睡眠 → recovery → 周期 → 锻炼**。
///
/// 进引擎的三类里周期最后落库：引擎只按库里的周期建行（睡眠按周期配对、recovery 按周期号查），半途停下（限流、BG 窗口到期、
/// 进程被回收）时库里多出来的只会是「睡眠与 recovery 已齐、周期还没来」的孤儿记录——引擎看不见它们；周期一页页落下来时，那几天已经是
/// 整天齐全的。反过来先落周期，中途停下后的那几次结算就会把「有周期、没睡眠、没 recovery」的空行喂给引擎，写出一批注定被回填完成时的
/// 重放推翻的事件。与追赶的「先睡眠、后周期」（`SettlementCoordinator.performCatchUp`）同一个理由。
///
/// 锻炼（阶段 4 收口）不进引擎，只供动作 D 的采纳判定与近期回看，排在最后：先把引擎要的三类拉完。它的落库不算「改变了历史」
///（不触发回填后的全量重放与重结算）。这一类加进来之前就已完成回填的库，在下一次触发单独补拉一次近 90 天的锻炼（`BackfillService`
/// 类型注释「锻炼补拉」）。
public enum BackfillResource: String, Sendable, Codable, CaseIterable {
    case sleeps
    case recoveries
    case cycles
    case workouts

    /// 这一类最多拉几页（每页 25 条，`BackfillPlanner.pageSize`）。合计 = `BackfillPlanner.requestAllotment`（20）。
    /// 规格 11.3 的「约 16 次」按四类各 4 页估；睡眠放宽到 8 页之后三类已是 16，加锻炼一类后是 20（规格 11.3 同步改成「至多 20 次」）。
    /// - 周期、recovery：90 天窗内每天约一条（跨时区旅行偶有多一条），91 条要 4 页，4 页装得下 100 条。
    /// - 睡眠：90 条主睡眠 + 小睡。裁定值，规格未给：8 页 = 200 条，容得下平均每天 1.2 条小睡；再多就截掉最早的那些
    ///   （降序分页，截掉的是窗口最前面的几天——那几天配不到主睡眠，日聚合记「不可用」，引擎行照建）。（2026-09-23）
    /// - 锻炼：裁定值，规格未给：4 页 = 100 条，平均每天 1.1 次锻炼；再多就截掉窗口最前面的那些——锻炼只供动作 D 的采纳判定
    ///   （看当天）与近几周的回看，最早几周截掉不影响任何判定。（2026-09-24）
    public var pageCap: Int {
        switch self {
        case .sleeps: 8
        case .recoveries: 4
        case .cycles: 4
        case .workouts: 4
        }
    }

    /// 调试页里的名字。
    public var displayName: String {
        switch self {
        case .sleeps: "睡眠"
        case .recoveries: "recovery"
        case .cycles: "周期"
        case .workouts: "锻炼"
        }
    }
}
