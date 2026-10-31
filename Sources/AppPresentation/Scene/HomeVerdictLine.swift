import Foundation

/// Home's verdict line at one moment, what `TodayLine` draws (D-UI-14: the one sentence under the picture): the today line's
/// state, its margin label (`today` or `now`, `TodayLineLabel`), and while the first backfill fetches history how far the rule
/// under it is filled (A11). Pure.
public struct HomeVerdictLine: Sendable, Equatable {
    public let state: SceneChromeState
    public let label: TodayLineLabel.Kind
    /// 0…1 under `.firstRun(.fetchingHistory)`; nil otherwise (no rule).
    public let backfillFill: Double?

    /// The line under `chrome`; nil when Home draws none: locked or entitlement pending (no today line), or nothing to say
    /// (`.empty`). `backfillFill` = the backfill rule's fill under the same chrome (`SceneScreenModel.backfillFill(under:)`).
    public static func make(chrome: SceneChromeState, backfillFill: Double?) -> HomeVerdictLine? {
        guard chrome != .empty, let label = TodayLineLabel.kind(chrome.todayLine) else { return nil }
        return HomeVerdictLine(state: chrome, label: label, backfillFill: backfillFill)
    }
}
