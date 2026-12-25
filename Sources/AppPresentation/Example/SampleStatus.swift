import Foundation

/// What the headline over the sample day says while the person's own first picture is on its way (D-UI-25, 25 December 2026;
/// `docs/plans/2026-12-24-clear-first-minute.md`, sections 3.2, 3.10 f and 3.12 c): one honest sentence about their own day, worked
/// out from what their own Home knows (`SceneScreenModel`: its chrome, the probe's outlook, the reading), never from the sample.
/// Pure; tested on Linux too.
///
/// The first of these that holds:
///
/// 1. **What Home says in any state:** something that did not start or was not saved (three seconds), something only the person
///    can do, the trial's last day. The birthday and the sex are asked for only once there are nights: HealthKit gives a refused
///    detail as "not set", so whoever refused everything in Apple's sheet was sent to fill in two details they may have filled in
///    long ago, and never read that no night was found (a review, 25 December 2026). Not while the probe is still looking either.
/// 2. **No night on record.** Nothing can be drawn, and the link under the sentence says what is needed. It comes before the
///    reading: that goes on for minutes with steps and workouts alone, and ends without a picture.
/// 3. **Nights, but not last night,** or not a whole one: the first picture follows tonight's. Before the reading for the same
///    reason, a rule that fills up would promise a picture today.
/// 4. **The history is being read,** or nothing is known yet: their own day is being drawn, with how far it is where that is known.
///    No minutes are promised.
/// 5. **Last night is on record and everything is read:** the picture comes today.
public enum SampleStatus: Sendable, Equatable {
    /// `progress`: how far the reading of the history is (0...1); nil where nobody knows.
    case drawing(progress: Double?)
    case today
    case tomorrow
    case noNights
    case setup(SetupPrompt)
    case notice(SceneNotice)
    case trialEndingSoon

    /// The status under the person's own `chrome`; nil while Health has not been asked for (`isHealthAsked` false): nothing is on
    /// its way, so nothing is said.
    ///
    /// `outlook`: what the probe found; `.checking` while it cannot say, nil for nights that come from WHOOP, which it does not read.
    /// `fill`: the reading's rule (`SceneScreenModel.backfillFill(under:)`); nil when nothing is being read or nobody knows.
    public static func make(
        isHealthAsked: Bool, chrome: SceneChromeState, outlook: FirstPictureOutlook?, fill: Double?
    ) -> SampleStatus? {
        guard isHealthAsked else { return nil }
        var isFetching = false
        switch chrome {
        case .notice(let notice): return .notice(notice)
        case .setup(let prompt):
            if prompt != .completeProfileInHealth || outlook == nil || outlook?.history != nil { return .setup(prompt) }
        case .trialEndingSoon: return .trialEndingSoon
        case .firstRun(let status): isFetching = status == .fetchingHistory
        case .pendingEntitlement, .locked, .subtitle, .empty: break
        }
        switch outlook {
        case .noHistory:
            return .noNights
        case .history(let history):
            guard history.hasLastNight else { return .tomorrow }
            return isFetching || history.reading != .done ? .drawing(progress: fill) : .today
        case .checking, nil:
            return .drawing(progress: fill)
        }
    }

    /// The thin rule under the sentence; nil for none.
    public var progress: Double? {
        if case .drawing(let progress) = self { return progress }
        return nil
    }

    /// The link under the sentence, "What do I need?": only where the person has no nights.
    public var offersNeeds: Bool {
        self == .noNights
    }

    /// Where a touch on the sentence goes: the two that ask for something the person does elsewhere. Nil: plain words.
    public enum Destination: Sendable, Equatable {
        /// The page of Settings that helps with the prompt.
        case setup
        case paywall
    }

    public var destination: Destination? {
        switch self {
        case .setup: .setup
        case .trialEndingSoon: .paywall
        case .drawing, .today, .tomorrow, .noNights, .notice: nil
        }
    }

    /// The sentence's key in the string catalogue. What Home says elsewhere too keeps Home's words.
    public var key: String {
        switch self {
        case .drawing: "scene.sample.status.drawing"
        case .today: "scene.sample.status.today"
        case .tomorrow: "scene.sample.status.tomorrow"
        case .noNights: "scene.sample.status.noNights"
        case .setup(.completeProfileInHealth): "scene.sample.status.profile"
        case .setup(.connectWhoop): "scene.setup.connectWhoop"
        case .setup(.reconnectWhoop): "scene.setup.reconnectWhoop"
        case .notice(.startFailed): "scene.notice.startFailed"
        case .notice(.endFailed): "scene.notice.endFailed"
        case .notice(.ratingNotSaved): "scene.notice.ratingNotSaved"
        case .trialEndingSoon: "scene.trialEndingSoon"
        }
    }
}
