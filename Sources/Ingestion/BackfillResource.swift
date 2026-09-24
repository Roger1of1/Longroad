import Foundation

/// 首次启动回填拉的三类 WHOOP 资源（规格 11.3）。`allCases` 的顺序就是拉取顺序：**睡眠 → recovery → 周期**。
///
/// 周期最后落库：引擎只按库里的周期建行（睡眠按周期配对、recovery 按周期号查），半途停下（限流、BG 窗口到期、进程被回收）时
/// 库里多出来的只会是「睡眠与 recovery 已齐、周期还没来」的孤儿记录——引擎看不见它们；周期一页页落下来时，那几天已经是整天齐全的。
/// 反过来先落周期，中途停下后的那几次结算就会把「有周期、没睡眠、没 recovery」的空行喂给引擎，写出一批注定被回填完成时的重放推翻的事件。
/// 与追赶的「先睡眠、后周期」（`SettlementCoordinator.performCatchUp`）同一个理由。
///
/// 日常路径不拉锻炼（`WorkoutRecord` 不进引擎），回填也不拉：规格 11.3 的「约 16 次」按四类各 4 页估，这里三类合计上限正好 16 页。
public enum BackfillResource: String, Sendable, Codable, CaseIterable {
    case sleeps
    case recoveries
    case cycles

    /// 这一类最多拉几页（每页 25 条，`BackfillPlanner.pageSize`）。合计 = `BackfillPlanner.requestAllotment`（16，规格 11.3「约 16 次」）。
    /// - 周期、recovery：90 天窗内每天约一条（跨时区旅行偶有多一条），91 条要 4 页，4 页装得下 100 条。
    /// - 睡眠：90 条主睡眠 + 小睡。裁定值，规格未给：8 页 = 200 条，容得下平均每天 1.2 条小睡；再多就截掉最早的那些
    ///   （降序分页，截掉的是窗口最前面的几天——那几天配不到主睡眠，日聚合记「不可用」，引擎行照建）。（2026-09-23）
    public var pageCap: Int {
        switch self {
        case .sleeps: 8
        case .recoveries: 4
        case .cycles: 4
        }
    }

    /// 调试页里的名字。
    public var displayName: String {
        switch self {
        case .sleeps: "睡眠"
        case .recoveries: "recovery"
        case .cycles: "周期"
        }
    }
}
