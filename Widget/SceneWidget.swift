import SceneRendering
import SwiftUI
import WidgetCore
import WidgetKit

/// 山坡小人组件（规格 10.6）：五个家族 + StandBy（沿用 systemSmall）。
///
/// - kind 沿用 Task 1 占位组件的字符串：已加到桌面的组件升级后原地换成场景，不用重新添加。
/// - 全组件只有一个 `widgetURL`，指向 app 屏；可点的只有专注按钮与小人（`Button(intent:)`）。
/// - `contentMarginsDisabled`：场景铺满，天空画到边（StandBy 移除容器背景后仍完整）。
struct SceneWidget: Widget {
    static let kind = "com.thinkspace.dualvitals.widget.scene"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: SceneTimelineProvider()) { entry in
            SceneEntryView(entry: entry)
                .sceneTint()
                .widgetURL(WidgetCoreConstants.sceneURL)
                .containerBackground(for: .widget) {
                    SceneContainerBackground()
                }
        }
        .configurationDisplayName("山坡小人")
        .description("今天的坡、走到了哪、接下来的精神。")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
        .contentMarginsDisabled()
    }
}
