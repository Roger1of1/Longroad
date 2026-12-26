import ActionEngine
import Foundation
import Insights
import VitalsCore

/// What stands behind the day's sentence ("Take a 25-min walk") when it is touched (D-UI-25, 25 December 2026; the plan's 3.4 and
/// 3.10 b): the page its advice comes from and, where there is one, the fact that shows under it first. Without a fact the first
/// touch opens the page; without a page (a sentence that is no advice) the sentence opens Details.
public struct SceneDayAdvice: Sendable, Equatable {
    public let fact: CatalogLine?
    public let page: HomeLayout.Entry?

    public init(fact: CatalogLine?, page: HomeLayout.Entry?) {
        self.fact = fact
        self.page = page
    }

    /// What the sentence opens: its page, or every reading at once.
    public var opening: SceneTouch.Opening {
        page.map(SceneTouch.Opening.page) ?? .details
    }

    /// Nothing behind the sentence.
    public static let none = SceneDayAdvice(fact: nil, page: nil)

    /// `sentence`: the words Home shows; `action`: today's report's line of advice. The two are matched by writing the advice out
    /// again, so that a fact never stands under another sentence (a state of the system, the advice of a day before).
    /// `road`: today's steps as the Steps page has them. `typicalSteps`: the person's typical day (`TypicalSteps.of`).
    /// `pages`: the pages Home offers (`HomeLayout.Layout.entries`); one that is missing opens Details instead.
    public static func make(
        sentence: String, action: ActionLineFact?, slope: SlopeReadout.State, road: RoadReadout.State, typicalSteps: Double?,
        pages: [HomeLayout.Entry]
    ) -> SceneDayAdvice {
        guard let advised = advised(sentence, action) else { return .none }
        let fact: CatalogLine? = switch advised.action {
        case .walk where !advised.isKeptUp: walkFact(action, road: road, typicalSteps: typicalSteps)
        case .easyDay where !advised.isKeptUp: easyDayFact(action, slope: slope)
        default: nil
        }
        let page: HomeLayout.Entry? = page(of: advised.action).flatMap { pages.contains($0) ? $0 : nil }
        return SceneDayAdvice(fact: page == nil ? nil : fact, page: page)
    }

    /// Home's `sentence` keeps yesterday's walk up ("Good walk. Same today"). The day's report names no action then, so only the words say it.
    public static func keepsUpTheWalk(_ sentence: String) -> Bool {
        advised(sentence, nil).map { $0.action == .walk && $0.isKeptUp } ?? false
    }

    /// The page an action's advice comes from: Steps for a walk, Recovery for an easy day, You today for the evening's two.
    private static func page(of action: ActionID) -> HomeLayout.Entry? {
        switch action {
        case .walk: .road
        case .easyDay: .slope
        case .bedtime, .extraSleep: .figureAge
        case .hold, .weeklyAerobic: nil
        }
    }

    /// Which action `sentence` is about: the report's own line, or a day that keeps yesterday's up ("Good walk. Same today").
    private static func advised(_ sentence: String, _ fact: ActionLineFact?) -> (action: ActionID, isKeptUp: Bool)? {
        if let fact, let action = ActionID(rawValue: fact.actionKey) {
            let parameters: ActionParameters = parameters(of: fact, action)
            let isShown: Bool = CopyLanguage.allCases.contains { language in
                ActionCopy.render(action, parameters: parameters, variant: fact.variant, language: language) == sentence
            }
            if isShown { return (action, false) }
        }
        for (action, sentences) in ActionConstants.Copy.consolidation {
            let isShown: Bool = sentences.contains { copy in CopyLanguage.allCases.contains { copy.text($0) == sentence } }
            if isShown { return (action, true) }
        }
        return nil
    }

    private static func parameters(of fact: ActionLineFact, _ action: ActionID) -> ActionParameters {
        guard let number = fact.parameter, number.isFinite, abs(number) < 100_000 else { return .none }
        let value = Int(number)
        return switch action {
        case .walk: ActionParameters(walkMinutes: value)
        case .bedtime: ActionParameters(bedtimeMinuteOfDay: value)
        case .extraSleep: ActionParameters(extraSleepMinutes: value)
        case .easyDay, .hold, .weeklyAerobic: .none
        }
    }

    /// "That brings today to about 8,300 steps": where today is heading, with the walk in it, to the hundred ("makes" was read as the
    /// steps of the walk alone). It is a sum about today, so it is true whatever gave the walk its length, in the first months too.
    /// Until later on 25 December 2026 it was a typical day's sum said as today's: with 9,400 steps by the evening it named fewer.
    private static func walkFact(_ action: ActionLineFact?, road: RoadReadout.State, typicalSteps: Double?) -> CatalogLine? {
        guard let minutes = action?.parameter, let total = stepsWithWalk(minutes: minutes, road: road, typicalSteps: typicalSteps) else { return nil }
        return CatalogLine("scene.answer.fact.steps \(CatalogLine.text)", .count(total))
    }

    /// Where today comes to with a walk of `minutes`, which the Steps page says with it (`StepsPage`); nil where nothing says where today
    /// comes to by itself.
    public static func stepsWithWalk(minutes: Double, road: RoadReadout.State, typicalSteps: Double?) -> Int? {
        guard minutes.isFinite, let today = withoutTheWalk(road, typicalSteps: typicalSteps) else { return nil }
        return StepsCurve.estimate(today + minutes * ActionConstants.Parameters.walkStepsPerMinute)
    }

    /// Where today comes to by itself: the number the Steps page gives for bedtime (`RoadReadout.heading`). Where there is none (no
    /// pace, no usual bedtime, or that has passed) a typical day, and never less than there are steps already; nil without either.
    private static func withoutTheWalk(_ road: RoadReadout.State, typicalSteps: Double?) -> Double? {
        switch road {
        case .waiting:
            return typicalSteps
        case .reading(let today):
            if let heading = today.heading { return Double(heading) }
            return typicalSteps.map { max($0, Double(today.steps)) }
        }
    }

    /// The hill's own answer, on a day whose advice comes from it: the week's heart fell below the usual, or last night's did.
    private static func easyDayFact(_ action: ActionLineFact?, slope: SlopeReadout.State) -> CatalogLine? {
        guard let source = action?.sourceKey.flatMap(TriggerSource.init), source == .hrvBelowBand || source == .hrvDailyDrop,
              case .reading(let reading) = slope, reading.tier == .care || reading.tier == .recover else { return nil }
        return SceneAnswer.hill(slope, percent: nil).sentence
    }
}
