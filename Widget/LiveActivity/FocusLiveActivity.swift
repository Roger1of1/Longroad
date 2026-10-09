import Foundation
import SceneRendering
import Storage
import SwiftUI
import WidgetCore
import WidgetKit

/// 专注会话的 Live Activity 与灵动岛（规格 10.5「Live Activity」、10.6 家族表最后一行）。
///
/// 内容状态是 `FocusSession.LiveActivityContent`（`Shared/FocusActivityAttributes.swift`），画什么由
/// `WidgetCore.FocusActivityPresentation` 决定（有测试）：`isStale` 时自己换到下一段，不需要 app 醒来 `update`；
/// 读书会话的走动段放五个分段自评按钮（`RateSegmentIntent`，对着刚结束的读段，阶段 6 裁定 R-P6-11）；
/// 收尾时成本句 + 五个自评按钮（`RateFocusIntent`）。设置里关掉自评时两种按钮都不放（`SelfRatingPreference`，读 App Group 的偏好）。
/// 锁屏与灵动岛显示同一姿态快照。点击进 app 屏。
/// 文案语言与 `\.locale`（裁定 R-P6-3）在锁屏视图的根上注入一次；`DynamicIsland` 不是视图，灵动岛逐区注入（`widgetLanguageEnvironment()`）。
struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            FocusActivityLockScreenView(
                presentation: Self.presentation(content: context.state, isStale: context.isStale), sessionID: context.attributes.sessionID
            )
            .sceneTint()
            .widgetLanguageEnvironment()
            .widgetURL(WidgetCoreConstants.sceneURL)
        } dynamicIsland: { context in
            let presentation = Self.presentation(content: context.state, isStale: context.isStale)
            let sessionID = context.attributes.sessionID
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    FocusFigureGlyph(presentation: presentation)
                        .frame(width: 44, height: 44)
                        .widgetLanguageEnvironment()
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let weather = presentation.upcomingWeather, presentation.ending == nil {
                        UpcomingWeatherLabel(weather: weather)
                            .widgetLanguageEnvironment()
                    }
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(presentation.caption(language: WidgetLanguage.current))
                        .font(.headline)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .widgetLanguageEnvironment()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    FocusActivityDetail(presentation: presentation, sessionID: sessionID)
                        .sceneTint()
                        .widgetLanguageEnvironment()
                }
            } compactLeading: {
                FocusFigureGlyph(presentation: presentation)
                    .frame(width: 24, height: 24)
                    .widgetLanguageEnvironment()
            } compactTrailing: {
                FocusCompactTrailing(presentation: presentation)
                    .sceneTint()
                    .widgetLanguageEnvironment()
            } minimal: {
                FocusFigureGlyph(presentation: presentation)
                    .frame(width: 22, height: 22)
                    .widgetLanguageEnvironment()
            }
            .widgetURL(WidgetCoreConstants.sceneURL)
        }
    }

    /// 此刻画什么：内容状态 + 是否过期 + 设置里的自评开关（App Group 拿不到按开，与 `AppPreferences` 的缺省相同）。
    private nonisolated static func presentation(content: FocusActivityAttributes.ContentState, isStale: Bool) -> FocusActivityPresentation {
        let selfRatingEnabled = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier).map(SelfRatingPreference.isEnabled(in:)) ?? true
        return FocusActivityPresentation(content: content, isStale: isStale, selfRatingEnabled: selfRatingEnabled)
    }
}
