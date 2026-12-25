import Foundation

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
    /// 25 December 2026 (D-UI-25): until when the Home Screen widget's line says why he has today's age before it says the day's
    /// (`WidgetFacts.whyLeadsUntil`); nil: not on this day, or no longer. Only `withWords` reads it.
    public let whyLeadsUntil: Date?

    public init(entries: [SceneWidgetEntry], policy: ReloadPolicy, freshPicture: DateInterval? = nil, whyLeadsUntil: Date? = nil) {
        self.entries = entries
        self.policy = policy
        self.freshPicture = freshPicture
        self.whyLeadsUntil = whyLeadsUntil
    }

    /// One Smart Stack relevance per entry, in order (`SceneWidgetRelevance.relevances(for:freshPicture:)`).
    public var relevances: [SceneWidgetRelevance] {
        SceneWidgetRelevance.relevances(for: entries, freshPicture: freshPicture)
    }

    /// The same timeline with `freshPicture` as its window.
    public func withFreshPicture(_ freshPicture: DateInterval?) -> SceneWidgetTimeline {
        SceneWidgetTimeline(entries: entries, policy: policy, freshPicture: freshPicture, whyLeadsUntil: whyLeadsUntil)
    }

    /// 单条占位的时间线。
    public static func placeholder(
        _ reason: SceneWidgetPlaceholder, at date: Date, focusActive: Bool = false, policy: ReloadPolicy = .never
    ) -> SceneWidgetTimeline {
        SceneWidgetTimeline(entries: [.placeholder(reason, at: date, focusActive: focusActive)], policy: policy)
    }
}
