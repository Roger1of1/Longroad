import AppCore
import Foundation

/// 个人实验的三态显示（规格 9.3，只进方法页；裁定 R-P6-13）。
@MainActor
public protocol ExperimentStatusPort: AnyObject {
    /// Task 1 恒 `.unavailable`，Task 12 实现。
    func experimentStatus() async -> ExperimentDisplay
}
