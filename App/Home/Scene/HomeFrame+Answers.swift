import AppPresentation
import Foundation
import SceneEngine

/// What the parts of the scene Home's picture stand for (D-UI-25, 25 December 2026), from the readouts the picture is drawn with.
extension HomeFrame {

    /// The parts that have something to say, each with a page of its own: none until Home's readings have been read.
    var readParts: [ScenePart] {
        readouts.isLoaded ? layout.parts : []
    }

    /// The day in one sentence, in the app's language (`DayLine`): its own, or on a day without one what a part of the picture says of its
    /// reading. Nil: nothing is known yet.
    func dayWords(_ locale: Locale, calendar: Calendar) -> String? {
        switch dayLine {
        case .sentence(let words)?: words
        case .part(let part)?: answer(part, calendar: calendar).sentence.words(locale)
        case nil: nil
        }
    }

    /// What a part says of its reading.
    func answer(_ part: ScenePart, calendar: Calendar) -> SceneAnswer {
        switch part {
        case .sky: .sky(readouts.weather, at: readouts.now, calendar: calendar)
        case .hill: .hill(readouts.slope)
        case .you: .you(readouts.figureAge, sleep: readouts.sleep)
        }
    }
}
