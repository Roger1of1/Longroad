import Foundation
import WidgetCore
import WidgetKit

/// 组件的 timeline provider（规格 10.6「刷新」、11.6）：标记比对 → 只读最新快照与进行中的会话 → 展开到有效期终点 → `.atEnd`。
/// 占位（版本不符、没有快照、快照过期）→ `.never`，等主 app 写完快照显式 reload；库暂时打不开 → 30 分钟后再要。
/// Each timeline entry carries its Smart Stack relevance (WG-1, `WidgetCore.SceneWidgetRelevance`): high while the morning's new
/// picture is fresh, low otherwise; it changes nothing drawn.
///
/// The placeholder and the gallery's snapshot are the gallery's sample (`SceneEntry.isSample`), drawn unredacted (26 November
/// 2026): WidgetKit masks a placeholder's every image and text into grey blocks, and the sample holds no one's data.
///
/// 用 `StaticConfiguration` + `TimelineProvider`（计划原稿写 `AppIntentTimelineProvider`）：组件没有任何可配置项，
/// 按钮交互（`Button(intent:)`）不需要配置 intent；配一个空的 `WidgetConfigurationIntent` 只会在编辑组件时多一页空白。
struct SceneTimelineProvider: TimelineProvider {

    func placeholder(in context: Context) -> SceneEntry {
        SceneEntry(content: .gallery(at: Date()), isSample: true)
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (SceneEntry) -> Void) {
        if context.isPreview {
            completion(SceneEntry(content: .gallery(at: Date()), isSample: true))
            return
        }
        Task {
            let timeline = await WidgetStoreAccess.loader().timeline()
            completion(SceneEntry(content: timeline.entries.first ?? .placeholder(.noScene, at: Date())))
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<SceneEntry>) -> Void) {
        Task {
            let timeline = await WidgetStoreAccess.loader().timeline()
            completion(Timeline(entries: Self.entries(timeline), policy: Self.policy(timeline.policy)))
        }
    }

    /// The timeline's entries with their Smart Stack relevance (WG-1, `SceneWidgetTimeline.relevances`, one per entry). Also the
    /// Internal and Beta builds' drawn-figure prototype's (`DrawnFigureTimelineProvider`).
    static func entries(_ timeline: SceneWidgetTimeline) -> [SceneEntry] {
        let relevances: [SceneWidgetRelevance] = timeline.relevances
        var entries: [SceneEntry] = []
        entries.reserveCapacity(timeline.entries.count)
        for (content, relevance) in zip(timeline.entries, relevances) {
            entries.append(SceneEntry(content: content, smartStack: relevance))
        }
        return entries
    }

    private static func policy(_ policy: SceneWidgetTimeline.ReloadPolicy) -> TimelineReloadPolicy {
        switch policy {
        case .atEnd: .atEnd
        case .never: .never
        case .after(let date): .after(date)
        }
    }
}
