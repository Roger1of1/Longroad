import Foundation

/// 计算引擎的命名空间与版本。
///
/// 规格 11.1：engineState 带语义化 `engineVersion`。计划「命名与版本」表：任何改变状态布局或
/// 数值结果的改动都升 minor；Task 17 的 `EngineService` 发现版本变化即全量重放。
public enum ModelEngine {
    public static let version = "2.0.0"
}
