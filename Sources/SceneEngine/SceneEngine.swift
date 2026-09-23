import Foundation

/// 场景引擎的命名空间与版本（规格第 10 节：山坡小人）。
///
/// 计划「命名与版本」表起于 3.0.0。3.1.0（阶段 3 第二波优化）：`SceneParameters` 不再编码 `slopeDegrees`（改为坡度档的派生量）；
/// 时间线展开以快照 `generatedAt` 为 Δu 累积原点、最后一个姿态区间之后画站着；运动结束只认 `step` 的真转换（`ActivityRecognizer.advance`）。
/// 版本号随每张画的 `sceneVersion` 写进快照。
/// 依赖边界：只 import Foundation、VitalsCore（不依赖 ModelEngine，widget 进程因此更轻）。
public enum SceneEngine {
    public static let version = "3.1.0"
}
