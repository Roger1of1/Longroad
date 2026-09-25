import AppCore
import AppPresentation
import Foundation

/// 阶段 6 第 7.1 节：组合根遵守 `ExperimentStatusPort`。Task 1 恒 `.unavailable`；读取器（`ExperimentStatusReader`）在 Task 12。
extension AppEnvironment: ExperimentStatusPort {

    func experimentStatus() async -> ExperimentDisplay {
        ExperimentDisplay(availability: .unavailable)
    }
}
