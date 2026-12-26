import AppPresentation
import Foundation
import SceneEngine

/// What the parts of the scene Home's picture stand for (D-UI-25, 25 December 2026), from the readouts the picture is drawn with.
extension HomeFrame {

    /// The parts that have something to say, each with a page of its own: none until Home's readings have been read.
    var readParts: [ScenePart] {
        readouts.isLoaded ? layout.parts : []
    }

    /// What a part says of its reading: the headline of a day without a sentence of its own (`SceneHomeOverlay`).
    func answer(_ part: ScenePart, calendar: Calendar) -> SceneAnswer {
        switch part {
        case .sky: .sky(readouts.weather, spirit: readouts.energy, at: readouts.now, calendar: calendar)
        case .hill: .hill(readouts.slope, percent: readouts.recoveryPercent)
        case .you: .you(readouts.figureAge, sleep: readouts.sleep)
        }
    }
}
