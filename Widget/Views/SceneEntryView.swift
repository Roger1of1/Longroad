import SceneEngine
import SwiftUI
import WidgetCore
import WidgetKit

/// 按家族分派（规格 10.6 家族表）。StandBy 用的就是 systemSmall。
struct SceneEntryView: View {
    let entry: SceneEntry

    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemMedium:
            HomeSceneView(
                entry: entry.content, canvas: .systemMedium,
                maxSubtitleCharacters: SceneConstants.Scene.Subtitle.maxMedium(WidgetLanguage.current), compactButton: false
            )
        case .accessoryRectangular:
            AccessoryRectangularView(entry: entry.content)
        case .accessoryCircular:
            AccessoryCircularView(entry: entry.content)
        case .accessoryInline:
            AccessoryInlineView(entry: entry.content)
        default:
            HomeSceneView(
                entry: entry.content, canvas: .systemSmall,
                maxSubtitleCharacters: SceneConstants.Scene.Subtitle.maxSmall(WidgetLanguage.current), compactButton: true
            )
        }
    }
}
