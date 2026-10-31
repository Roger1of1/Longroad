import Foundation
import Storage
import SwiftUI
import WidgetCore
import WidgetKit

/// 专注会话的 Live Activity 与灵动岛（规格 10.5「Live Activity」、10.6 家族表最后一行；D-UI-9 Field Notebook，样稿 focus-and-feeling p9、p10）。
///
/// 内容状态是 `FocusSession.LiveActivityContent`（`Shared/FocusActivityAttributes.swift`），画什么由
/// `WidgetCore.FocusActivityPresentation` 决定（有测试）：`isStale` 时自己换到下一段，不需要 app 醒来 `update`；
/// 读书会话的走动段放五个分段自评小人（`RateSegmentIntent`，对着刚结束的读段，阶段 6 裁定 R-P6-11）；
/// 收尾时成本句 + 五个评分小人（`RateFocusIntent`，A3）。设置里关掉自评时两组小人都不放（`SelfRatingPreference`，读 App Group 的偏好）。
///
/// - **锁屏**是笔记本的一条：纸色底（`activityBackgroundTint`，随系统外观取浅、深两档的纸）、方格与双页边线、页边里的姿势小人。
/// - **灵动岛**：墨变成黑底上的粉笔色（各区 `focusIslandEnvironment()`）。紧凑态左边永远是此刻姿势的小人，右边是圆环、下一次天色或一个勾；
///   最小态只有小人；展开态与锁屏同样四部分。
/// - 锁屏与灵动岛同一个姿势。点哪里都进 app 屏。文案语言与 `\.locale`（裁定 R-P6-3）在锁屏视图的根上注入一次，灵动岛逐区注入。
struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            FocusActivityLockScreenView(
                presentation: Self.presentation(content: context.state, isStale: context.isStale), sessionID: context.attributes.sessionID
            )
            .activityBackgroundTint(NotebookColor.paper.color)
            .activitySystemActionForegroundColor(NotebookColor.ink.color)
            .widgetLanguageEnvironment()
            .widgetURL(WidgetCoreConstants.sceneURL)
        } dynamicIsland: { context in
            let presentation = Self.presentation(content: context.state, isStale: context.isStale)
            let sessionID = context.attributes.sessionID
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    FocusIslandFigure(presentation: presentation)
                        .focusIslandEnvironment()
                }
                DynamicIslandExpandedRegion(.trailing) {
                    FocusIslandWeather(presentation: presentation)
                        .focusIslandEnvironment()
                }
                DynamicIslandExpandedRegion(.center) {
                    FocusIslandCaption(presentation: presentation)
                        .focusIslandEnvironment()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    FocusActivityDetail(presentation: presentation, sessionID: sessionID, inIsland: true)
                        .focusIslandEnvironment()
                }
            } compactLeading: {
                FocusPoseMark(presentation: presentation)
                    .frame(width: FocusActivityMetrics.compactFigureWidth, height: FocusActivityMetrics.compactFigureHeight)
                    .focusIslandEnvironment()
            } compactTrailing: {
                FocusCompactTrailing(presentation: presentation)
                    .focusIslandEnvironment()
            } minimal: {
                FocusPoseMark(presentation: presentation)
                    .frame(width: FocusActivityMetrics.compactFigureWidth, height: FocusActivityMetrics.compactFigureHeight)
                    .focusIslandEnvironment()
            }
            .widgetURL(WidgetCoreConstants.sceneURL)
        }
    }

    /// 此刻画什么：内容状态 + 是否过期 + 设置里的自评开关（App Group 拿不到按开，与 `AppPreferences` 的缺省相同）。
    /// The moment drawn for is the clock when the system renders the activity: `ActivityViewContext` carries no date, and the
    /// system renders again when the content changes or goes stale, which is when a passed weather change has to drop off. A
    /// stale drawing is the last one until the app sends a new content, so it names no weather change at all.
    private nonisolated static func presentation(content: FocusActivityAttributes.ContentState, isStale: Bool) -> FocusActivityPresentation {
        let selfRatingEnabled = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier).map(SelfRatingPreference.isEnabled(in:)) ?? true
        return FocusActivityPresentation(content: content, isStale: isStale, now: Date(), selfRatingEnabled: selfRatingEnabled)
    }
}
