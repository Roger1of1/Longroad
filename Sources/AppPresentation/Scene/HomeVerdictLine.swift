import Foundation

/// Home's verdict line at one moment, what `TodayLine` draws (D-UI-14: the one sentence under the picture): the today line's
/// state, its margin label (`today` or `now`, `TodayLineLabel`), and while the first backfill fetches history how far the rule
/// under it is filled (A11). Pure.
public struct HomeVerdictLine: Sendable, Equatable {
    public let state: SceneChromeState
    public let label: TodayLineLabel.Kind
    /// 0…1 under `.firstRun(.fetchingHistory)`; nil otherwise (no rule).
    public let backfillFill: Double?
    /// Under `.firstRun(.waitingForFirstScore)`: the watch holds last night, so the first picture arrives today, not after
    /// tomorrow morning's data (UI plan lane 3, `FirstPictureOutlook.picturesToday`). False under every other state.
    public let picturesToday: Bool

    public init(state: SceneChromeState, label: TodayLineLabel.Kind, backfillFill: Double?, picturesToday: Bool = false) {
        self.state = state
        self.label = label
        self.backfillFill = backfillFill
        self.picturesToday = picturesToday
    }

    /// The line under `chrome`; nil when Home draws none: locked or entitlement pending (no today line), or nothing to say
    /// (`.empty`). `backfillFill` = the backfill rule's fill under the same chrome (`SceneScreenModel.backfillFill(under:)`);
    /// `picturesToday` = the first day's outlook says the first picture comes today (kept only under `.waitingForFirstScore`).
    public static func make(chrome: SceneChromeState, backfillFill: Double?, picturesToday: Bool = false) -> HomeVerdictLine? {
        guard chrome != .empty, let label = TodayLineLabel.kind(chrome.todayLine) else { return nil }
        let today: Bool = picturesToday && chrome == .firstRun(.waitingForFirstScore)
        return HomeVerdictLine(state: chrome, label: label, backfillFill: backfillFill, picturesToday: today)
    }
}
