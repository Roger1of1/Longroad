import Foundation

/// 场景引擎的命名空间与版本（规格第 10 节：山坡小人）。
///
/// 计划「命名与版本」表：`SceneEngine.version = "3.0.0"`。
/// 依赖边界：只 import Foundation、VitalsCore（不依赖 ModelEngine，widget 进程因此更轻）；
/// 本任务只立包，内容由 Task 6–8 填。
public enum SceneEngine {
    public static let version = "3.0.0"
}
