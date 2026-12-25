import Foundation

/// Home's verdict line at one moment, what `TodayLine` draws (D-UI-14: the one sentence under the picture): the today line's
/// state, its margin label (`today` or `now`, `TodayLineLabel`), and while the first backfill fetches history how far the rule
/// under it is filled (A11). Pure.
public struct HomeVerdictLine: Sendable, Equatable {
    public let state: SceneChromeState
    public let label: TodayLineLabel.Kind
    /// 0…1 under `.firstRun(.fetchingHistory)`; nil otherwise (no rule).
    public let backfillFill: Double?
    /// Under `.firstRun(.waitingForFirstScore)` with a history on the watch: when the first picture arrives, in the onboarding's
    /// last page's words (UI plan lane 3, `FirstPictureOutlook.firstPictureDay`): today or tomorrow. nil without a history and
    /// under every other state (the line says what it said).
    public let firstPictureDay: FirstPictureOutlook.FirstPictureDay?

    public init(
        state: SceneChromeState, label: TodayLineLabel.Kind, backfillFill: Double?, firstPictureDay: FirstPictureOutlook.FirstPictureDay? = nil
    ) {
        self.state = state
        self.label = label
        self.backfillFill = backfillFill
        self.firstPictureDay = firstPictureDay
    }

    /// The line under `chrome`; nil when Home draws none: locked or entitlement pending (no today line), or nothing to say
    /// (`.empty`; the scene Home lets a part of its picture speak then, `SceneAnswer.speaker`). `backfillFill` = the backfill rule's
    /// fill under the same chrome (`SceneScreenModel.backfillFill(under:)`); `firstPictureDay` = the first day's outlook's (kept only
    /// under `.waitingForFirstScore`).
    public static func make(
        chrome: SceneChromeState, backfillFill: Double?, firstPictureDay: FirstPictureOutlook.FirstPictureDay? = nil
    ) -> HomeVerdictLine? {
        guard chrome != .empty, let label = TodayLineLabel.kind(chrome.todayLine) else { return nil }
        let day: FirstPictureOutlook.FirstPictureDay? = chrome == .firstRun(.waitingForFirstScore) ? firstPictureDay : nil
        return HomeVerdictLine(state: chrome, label: label, backfillFill: backfillFill, firstPictureDay: day)
    }
}
