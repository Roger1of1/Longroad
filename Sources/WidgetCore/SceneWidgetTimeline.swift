import Foundation

/// What a snapshot knows of the person's own day, for him in the Home Screen widget alone: no picture shows any of it and no word says it. nil: not
/// known.
struct SceneWidgetPersonDay: Sendable, Equatable {
    /// The usual bedtime on the snapshot's day (`SceneWidgetPlanner.bedtime(of:calendar:)`).
    var bedtime: Date?
    /// When the settlement was that made the day's picture, some minutes after the night's record came.
    var settledAt: Date?
    /// When the person got up last: the end of the last settled night's main sleep.
    var wokeAt: Date?
    /// When the person last said in the app how much energy they have: they were up then.
    var saidAt: Date?
    /// Until when the body recovers from a hard or a long workout.
    var recoversUntil: Date?
    /// When the energy the day is predicted to have goes down, and there is little of it from then on.
    var drops: [Date] = []
}

/// 一次 `getTimeline` 的结果：条目 + 要不要、何时再要一次（widget target 译成 `TimelineReloadPolicy`）。
public struct SceneWidgetTimeline: Sendable, Equatable {

    public enum ReloadPolicy: Sendable, Equatable {
        /// 末条过去后再要（末条是有效期终点的过期占位，或条目封顶时的最后一条）。
        case atEnd
        /// 不自己要：等主 app 写完快照显式 reload（规格 10.6「由主 app 显式 reload」）。
        case never
        /// 到点再要（库暂时打不开）。
        case after(Date)
    }

    public let entries: [SceneWidgetEntry]
    public let policy: ReloadPolicy
    /// WG-1 (1 November 2026): the window in which today's picture is new (`FreshPictureMark`); nil = none. Only the entries'
    /// Smart Stack relevance reads it (`relevances`), never the drawing.
    public let freshPicture: DateInterval?
    /// 25 December 2026 (D-UI-25): until when what VoiceOver says over the Home Screen widget is last night before it is the day's sentence
    /// (`WidgetFacts.morningEnds`); nil: not on this day, or no longer. Only `spoken(at:)` reads it.
    public let morningEnds: Date?
    /// What the snapshot knows of the person's own day, for him in the Home Screen widget, who sleeps and gets up with them (`DrawnFilmDay`).
    let person: SceneWidgetPersonDay

    public init(entries: [SceneWidgetEntry], policy: ReloadPolicy, freshPicture: DateInterval? = nil, morningEnds: Date? = nil) {
        self.init(entries: entries, policy: policy, freshPicture: freshPicture, morningEnds: morningEnds, person: SceneWidgetPersonDay())
    }

    init(
        entries: [SceneWidgetEntry], policy: ReloadPolicy, freshPicture: DateInterval? = nil, morningEnds: Date? = nil, person: SceneWidgetPersonDay
    ) {
        self.entries = entries
        self.policy = policy
        self.freshPicture = freshPicture
        self.morningEnds = morningEnds
        self.person = person
    }

    /// One Smart Stack relevance per entry, in order (`SceneWidgetRelevance.relevances(for:freshPicture:)`).
    public var relevances: [SceneWidgetRelevance] {
        SceneWidgetRelevance.relevances(for: entries, freshPicture: freshPicture)
    }

    /// The same timeline with `freshPicture` as its window.
    public func withFreshPicture(_ freshPicture: DateInterval?) -> SceneWidgetTimeline {
        SceneWidgetTimeline(entries: entries, policy: policy, freshPicture: freshPicture, morningEnds: morningEnds, person: person)
    }

    /// The same timeline with other entries, asked for again when `policy` says it: what else it knows stays.
    func replacing(entries: [SceneWidgetEntry], policy: ReloadPolicy) -> SceneWidgetTimeline {
        SceneWidgetTimeline(entries: entries, policy: policy, freshPicture: freshPicture, morningEnds: morningEnds, person: person)
    }

    /// 单条占位的时间线。
    public static func placeholder(
        _ reason: SceneWidgetPlaceholder, at date: Date, focusActive: Bool = false, policy: ReloadPolicy = .never
    ) -> SceneWidgetTimeline {
        SceneWidgetTimeline(entries: [.placeholder(reason, at: date, focusActive: focusActive)], policy: policy)
    }
}
