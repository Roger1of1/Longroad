import Foundation
import WidgetCore
import WidgetKit

/// WidgetKit 的时间线条目：只包一层 `WidgetCore.SceneWidgetEntry`（内容与全部判定都在那边，有测试）。
/// `relevance` (WG-1, 1 November 2026): the entry's Smart Stack relevance (`WidgetCore.SceneWidgetRelevance`); nil for the gallery
/// and snapshot entries, which are not part of a timeline.
struct SceneEntry: TimelineEntry {
    let content: SceneWidgetEntry
    var relevance: TimelineEntryRelevance? = nil

    var date: Date { content.date }
}
