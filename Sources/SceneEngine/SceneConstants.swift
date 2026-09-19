import Foundation

/// 阶段 3 场景引擎的全部规格常量（规格第 10 节、15 节）。
///
/// 分组按任务扩展：`Forecast`（Task 6，规格 10.3 精神预报）、`Activity`（Task 7，10.4 活动识别）、`Scene`（Task 8，10.1 / 10.2 / 10.6）。
///
/// 规则（阶段 3 计划 Global Constraints「常量集中」）：
/// - 每条带规格章节号、来源与日期。规格版本 2026-09-12；核对日期 2026-09-19。「置信」照抄规格第 15 节。
/// - 规格没给数值的加 `// 裁定值，规格未给：<理由>`，让规格值与工程裁定一眼可分。
/// - 标「待校准」的按初值实现，阶段 4 的校准例程只动 `ForecastParameters` 里的副本，不动这里。
/// - 改变数值结果的改动升 `SceneEngine.version` 的 minor。
public enum SceneConstants {}
