import AppPresentation
import Foundation
import SceneEngine

/// What the scene Home says when it is touched (D-UI-25, 25 December 2026), from the readouts its picture is drawn with: the key
/// row's cells, the answer of each part, and what stands behind the day's sentence.
extension HomeFrame {

    /// The parts that can answer now, in the key row's order: none until Home's readings have been read.
    var answeringParts: [ScenePart] {
        readouts.isLoaded ? layout.parts : []
    }

    func answer(_ part: ScenePart, calendar: Calendar) -> SceneAnswer {
        switch part {
        case .sky: .sky(readouts.weather, spirit: readouts.energy, at: readouts.now, calendar: calendar)
        case .hill: .hill(readouts.slope, percent: readouts.recoveryPercent)
        case .you: .you(readouts.figureAge, sleep: readouts.sleep)
        }
    }

    func keyCells(calendar: Calendar) -> [SceneKeyCell] {
        answeringParts.map { part in
            let answer: SceneAnswer = answer(part, calendar: calendar)
            return switch part {
            case .sky: SceneKeyCell.sky(readouts.weather, spirit: readouts.energy, answer: answer)
            case .hill: SceneKeyCell.hill(readouts.slope, answer: answer)
            case .you: SceneKeyCell.you(readouts.figureAge, answer: answer)
            }
        }
    }

    /// What stands behind the day's sentence; nil while the words are something else (a state of the system, something to set up,
    /// the first run) or the readings are not in.
    var dayAdvice: SceneDayAdvice? {
        guard readouts.isLoaded, let state = verdict?.state, case .subtitle(let sentence) = state,
              state.todayLine == .subtitle(isSystemState: false) else { return nil }
        return SceneDayAdvice.make(
            sentence: sentence, action: readouts.action, slope: readouts.slope, road: readouts.road,
            typicalSteps: readouts.typicalSteps, pages: layout.entries
        )
    }
}
