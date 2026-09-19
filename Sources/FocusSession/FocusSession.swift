import Foundation

/// 专注会话包的命名空间与版本（规格 10.5：读书专注）。
///
/// 依赖边界：只 import Foundation、VitalsCore；纯值语义，不依赖 ActivityKit。
/// 本任务只立包，状态机、节奏表、成本四量由 Task 9 填。
public enum FocusSession {
    public static let version = "3.0.0"
}
