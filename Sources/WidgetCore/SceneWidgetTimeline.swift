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

    public init(entries: [SceneWidgetEntry], policy: ReloadPolicy) {
        self.entries = entries
        self.policy = policy
    }

    /// 单条占位的时间线。
    public static func placeholder(
        _ reason: SceneWidgetPlaceholder, at date: Date, focusActive: Bool = false, policy: ReloadPolicy = .never
    ) -> SceneWidgetTimeline {
        SceneWidgetTimeline(entries: [.placeholder(reason, at: date, focusActive: focusActive)], policy: policy)
    }
}
