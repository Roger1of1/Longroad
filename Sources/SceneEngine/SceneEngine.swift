import Foundation

/// 场景引擎的命名空间与版本（规格第 10 节：山坡小人）。
///
/// 计划「命名与版本」表起于 3.0.0。3.1.0（阶段 3 第二波优化）：`SceneParameters` 不再编码 `slopeDegrees`（改为坡度档的派生量）；
/// 时间线展开以快照 `generatedAt` 为 Δu 累积原点、最后一个姿态区间之后画站着；运动结束只认 `step` 的真转换（`ActivityRecognizer.advance`）。
/// 3.2.0（阶段 4 Task 11）：精神预报的自评校准（`ForecastCalibrator`）——天气时刻表与 E(t) 改用个人参数（场景服务注入，
/// 没校准过时即规格初值，与 3.1.0 逐位相同）。
/// 3.3.0（阶段 4b Task 16）：快照加 `eveningSubtitle`（20:00 晚间条目起的字幕行，动作引擎的晚间动作与 20:00 清空），时间线展开
/// ≥ `eveningEntryAt` 的条目用它；旧快照没有这个键，解出 nil，展开与 3.2.0 逐位相同。
/// 3.4.0（阶段 7 Task 7，裁定 R-P7-33）：拄杖阈值 +4 / 收杖 +3.5 → +5 / +4.5，与身体年龄呈现类别的「±4 持平」对齐；用户关闭身体年龄
///（`SettlementFacts.bodyAgeOptOut`）时体型锁持平（`lockedBody`）、不画年龄的线稿、不透明度全实、年龄行空。平滑 Δ 不在 [4, 5) 的体型与
/// 3.3.0 逐位相同（只有 `sceneVersion` 不同）。
/// 版本号随每张画的 `sceneVersion` 写进快照。
/// 依赖边界：只 import Foundation、VitalsCore（不依赖 ModelEngine，widget 进程因此更轻）。
public enum SceneEngine {
    public static let version = "3.4.0"
}
