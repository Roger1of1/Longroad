import AppCore
import AppPresentation
import Foundation
import Observation
import SceneEngine

/// 假实验状态端口：显示与记分卡原样返回。
@Observable @MainActor
final class FakeExperimentStatusPort: ExperimentStatusPort {
    var display = ExperimentDisplay(availability: .unavailable)
    var scorecard: ForecastScorecard?
    private(set) var calls: [String] = []

    func experimentStatus() async -> ExperimentDisplay {
        calls.append("experimentStatus")
        return display
    }

    func forecastScorecard() async -> ForecastScorecard? {
        calls.append("forecastScorecard")
        return scorecard
    }
}
