import AppCore
import AppPresentation
import Foundation
import Observation

/// 假实验状态端口：显示原样返回。
@Observable @MainActor
final class FakeExperimentStatusPort: ExperimentStatusPort {
    var display = ExperimentDisplay(availability: .unavailable)
    private(set) var calls: [String] = []

    func experimentStatus() async -> ExperimentDisplay {
        calls.append("experimentStatus")
        return display
    }
}
