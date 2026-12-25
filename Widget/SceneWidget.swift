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
/// - Its sizes by build (18 December 2026; Roger, asked which widget is the finished one: "只留会动的"). The public Release build
///   offers all five, as before (Debug too). The Internal and Beta builds (`LONGROAD_FREE`) offer the three Lock Screen sizes
///   only: their two Home Screen sizes, StandBy's among them, are the drawn figure's widget (`DrawnFigureWidget`, the figure that
///   moves), which carries this widget's name there, with a sentence of its own since 25 December 2026. So those builds' Home
///   Screen gallery has one Hillside Walker, the moving one, and not a still one beside it. A still Hillside Walker already on a
///   tester's Home Screen loses its size with the update: it goes blank or disappears and is removed by hand
///   (docs/release/pilot-tester-guide.md). The kind stays as it is in every build.
struct SceneWidget: Widget {
    static let kind = "com.longroad.app.widget.scene"

    #if LONGROAD_FREE
    /// The Lock Screen sizes: the Home Screen's are the drawn figure's widget in the Internal and Beta builds.
    static var families: [WidgetFamily] { [.accessoryRectangular, .accessoryCircular, .accessoryInline] }
    #else
    static var families: [WidgetFamily] { [.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline] }
    #endif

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
        .supportedFamilies(Self.families)
        .contentMarginsDisabled()
    }
}
