import SceneRendering
import SwiftUI
import WidgetCore
import WidgetKit

/// 山坡小人组件（规格 10.6）：五个家族 + StandBy（沿用 systemSmall）。
///
/// - kind 从 Task 1 占位组件起一直沿用，只在改名 Longroad 时随 bundle id 换过一次（裁定 R-P6-33；新 bundle id 本来就是新组件）。
///   此后不再改：已加到桌面的组件升级后原地更新，不用重新添加。
/// - 全组件只有一个 `widgetURL`，指向 app 屏；可点的只有专注按钮与小人（`Button(intent:)`）。权益锁定时两者都没有
///（`SceneWidgetPlaceholder.locked`），点哪里都进 app、落锁定叠层（阶段 6 Task 11）。
/// - 根上注入文案语言与 `\.locale`（`widgetLanguageEnvironment()`，裁定 R-P6-3）。
/// - `contentMarginsDisabled`：场景铺满，天空画到边（StandBy 移除容器背景后仍完整）。
/// - The placeholder is the gallery's sample, drawn unredacted (`unredactedSample(_:)`, 26 November 2026): the painted scene, not
///   the grey blocks WidgetKit masks a placeholder's images and texts into.
struct SceneWidget: Widget {
    static let kind = "com.longroad.app.widget.scene"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: SceneTimelineProvider()) { entry in
            SceneEntryView(entry: entry)
                .unredactedSample(entry.isSample)
                .sceneTint()
                .widgetLanguageEnvironment()
                .widgetURL(WidgetCoreConstants.sceneURL)
                .containerBackground(for: .widget) {
                    SceneContainerBackground()
                }
        }
        // 名字与说明按 widget 进程的语言（阶段 5 copy-en，`WidgetCopy`）。
        .configurationDisplayName(WidgetCopy.displayName.text(WidgetLanguage.current))
        .description(WidgetCopy.description.text(WidgetLanguage.current))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
        .contentMarginsDisabled()
    }
}
