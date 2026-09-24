import Foundation

extension ActionConstants {

    /// 字幕行的时窗（规格 8.3「可接受性门控」、10.6；裁定 R-A11）。钟点都按决定所在的当地日（调用方给的 `Calendar`），
    /// 跨夏令时按当地钟点（不是「零点 + n 小时」）。
    ///
    /// | 决定 | 早窗 | 晚窗 |
    /// |---|---|---|
    /// | A、D、E 巩固句 | 决定 < 12:00 → [决定, 20:00) | 无（20:00 起清空） |
    /// | B、C | 决定 < 12:00 → [决定, 20:00) | [max(20:00, 决定), 次日 04:00)，不受 12:00 门限 |
    /// | E 空行 | 无 | 无 |
    public enum Subtitle {

        /// 早间位的门限：只在结算后至当日 12:00 写入（规格 8.3「可接受性门控」）；决定恰在 12:00 或之后没有早窗。
        public static let morningCutoffHour: Int = 12

        /// 20:00：早窗的末端，也是晚间动作（B、C）再渲染一次的时刻（规格 8.3、10.6「20:00 晚间动作条目」）。
        /// 与 `SceneConstants.Scene.eveningEntryHour` 同值（本包看不见 SceneEngine，Task 16 的常量相等测试钉住）。
        public static let eveningHour: Int = 20

        /// 晚窗的末端：次日 04:00。
        // 裁定值，规格未给：晚间动作显示到何时（裁定 R-A11）。04:00 保证昨晚的「前躺下」不带进今天（规格 10.6「绝不用旧值冒充
        // 今日值」），残留至多一次刷新间隔、且在夜里。进校准清单第 30 条。
        public static let overnightClearHour: Int = 4
    }
}
