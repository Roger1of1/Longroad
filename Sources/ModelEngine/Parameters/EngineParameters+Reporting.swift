import Foundation

// 发现的计数与去重口径（阶段 4 计划 Task 1 定义、随 Task 12 落地）。规格没给数值，按 `EngineParameters` 的规则放在扩展里。
extension EngineParameters {

    /// 发现（长期层、行为层）的计数与去重。消费方：`AppCore.WeeklyDigestPolicy` 的周报去重；回放与 Mac 工具的年发生率计数用同一口径。
    public enum Reporting {
        /// 同层同键同方向在这么多天内的重复发现算一条：周报 56 天内送过同一 (层, 键, 方向) 就不再送。
        // 裁定值，规格未给：两个长期层评估窗（规格 7.2 每 4 周评估一次）的跨度——持续的同一段变化在相邻两次评估里各出一次，
        // 56 天内的重复不是新消息。阶段 4 计划 Task 1（2026-09-24）；与行为层 8 周窗（`Behavior.windowWeeks`）等长。
        public static let findingDedupDays: Int = 56
    }
}
