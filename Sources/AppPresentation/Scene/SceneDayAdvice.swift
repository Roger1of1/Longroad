import ActionEngine
import Foundation
import VitalsCore

/// The walk in the day's sentence on Home, for the Steps page (`StepsPage.Day`): whether the sentence keeps yesterday's up, and where today
/// comes to with the one it asks for. Pure.
///
/// Until later on 25 December 2026 it was what stood behind the sentence when it was touched, a fact and a page (D-UI-25, D-UI-29).
public enum SceneDayAdvice {

    /// Home's `sentence` keeps yesterday's walk up ("Good walk. Same today"), in either language. The day's report names no action then, so
    /// only the words say it.
    public static func keepsUpTheWalk(_ sentence: String) -> Bool {
        let sentences: [LocalizedCopy] = ActionConstants.Copy.consolidation[.walk] ?? []
        return sentences.contains { copy in CopyLanguage.allCases.contains { language in copy.text(language) == sentence } }
    }

    /// Where today comes to with a walk of `minutes`, to the hundred, for the one question the page asks of it: does the walk reach the goal
    /// ("Take a 25-min walk and you'll reach your goal.")? A sum about today, so it is true whatever gave the walk its length, in the first
    /// months too. nil where nothing says where today comes to by itself. `road`: today's steps as the Steps page has them; `typicalSteps`: the person's typical day (`TypicalSteps.of`).
    public static func stepsWithWalk(minutes: Double, road: RoadReadout.State, typicalSteps: Double?) -> Int? {
        guard minutes.isFinite, let today = withoutTheWalk(road, typicalSteps: typicalSteps) else { return nil }
        return StepsCurve.estimate(today + minutes * ActionConstants.Parameters.walkStepsPerMinute)
    }

    /// Where today comes to by itself: where its pace leads by bedtime (`RoadReadout.heading`, also where the Steps page does not say it).
    /// Where there is no such number (no pace, no usual bedtime, or that has passed) a typical day, and never less than there are steps
    /// already; nil without either.
    private static func withoutTheWalk(_ road: RoadReadout.State, typicalSteps: Double?) -> Double? {
        switch road {
        case .waiting:
            return typicalSteps
        case .reading(let today):
            if let heading = today.heading { return Double(heading) }
            return typicalSteps.map { max($0, Double(today.steps)) }
        }
    }
}
