import Foundation
import WidgetCore
import WidgetKit

/// WidgetKit 的时间线条目：只包一层 `WidgetCore.SceneWidgetEntry`（内容与全部判定都在那边，有测试）。
struct SceneEntry: TimelineEntry {
    let content: SceneWidgetEntry

    var date: Date { content.date }
}
