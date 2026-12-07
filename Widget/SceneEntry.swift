import Foundation
import WidgetCore
import WidgetKit

/// WidgetKit 的时间线条目：只包一层 `WidgetCore.SceneWidgetEntry`（内容与全部判定都在那边，有测试）。
/// `relevance` (WG-1, 1 November 2026): the entry's Smart Stack relevance (`WidgetCore.SceneWidgetRelevance`); nil for the gallery
/// and snapshot entries, which are not part of a timeline. The entry keeps the Sendable `SceneWidgetRelevance` and builds
/// WidgetKit's `TimelineEntryRelevance` when asked: that type is not Sendable in the SDK, and holding it made the entry
/// non-Sendable, which Swift 6 refuses in the previews' static entries (Xcode Cloud build 11, Xcode 27.1).
struct SceneEntry: TimelineEntry {
    let content: SceneWidgetEntry
    var smartStack: SceneWidgetRelevance? = nil
    /// The gallery's sample (`SceneWidgetEntry.gallery(at:)`, made up, no one's data): the entry of `placeholder(in:)` and of the
    /// gallery's snapshot. Drawn unredacted (`unredactedSample(_:)`), so the placeholder WidgetKit shows before the first timeline
    /// is the finished picture, not grey blocks (26 November 2026). False for every timeline entry.
    var isSample: Bool = false

    var date: Date { content.date }

    var relevance: TimelineEntryRelevance? {
        smartStack.map { TimelineEntryRelevance(score: $0.score, duration: $0.duration) }
    }
}
