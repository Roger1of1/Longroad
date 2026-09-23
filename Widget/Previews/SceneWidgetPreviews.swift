#if DEBUG
import SceneEngine
import SceneRendering
import SwiftUI
import WidgetCore
import WidgetKit

// 组件各家族 × 各状态的 #Preview（阶段 3 计划 Task 14「五家族快照各一张（浅深）」：视图在 widget target 里，
// 不进 `swift test`，用预览覆盖；深色在 Xcode 预览画布的外观切换里看）。条目时刻与计时都相对 `Date()`，预览里计时细线会走。

private enum PreviewEntries {
    static let now = Date()

    static func scene(
        _ parameters: SceneParameters, showsAgeLine: Bool = false, focusActive: Bool = false, timer: SceneFocusTimer? = nil
    ) -> SceneEntry {
        SceneEntry(content: SceneWidgetEntry(
            date: now, parameters: parameters, showsAgeLine: showsAgeLine,
            focusActive: focusActive, focusTimer: timer, placeholder: nil
        ))
    }

    static let ordinary = scene(SceneSamples.parameters(slope: .uphill, position: 0.45, projectedPosition: 0.7, weather: .cloudy))
    static let withSubtitle = scene(SceneParameters(
        slopeTier: .gentle, position: 0.3, projectedPosition: nil, weather: .clear, body: .level,
        spirit: SceneSamples.spirit(for: .gentle), posture: .standing, keyframePhase: 0,
        sketch: [.dashedGround], figureOpacity: 1, subtitle: "等待 WHOOP 打分", ageLine: "校准中", sceneVersion: SceneEngine.version
    ))
    static let ageLine = scene(SceneParameters(
        slopeTier: .flat, position: 0.6, projectedPosition: 0.9, weather: .clear, body: SceneSamples.body(tier: 1),
        spirit: SceneSamples.spirit(for: .flat), posture: .walking, keyframePhase: 0,
        sketch: [], figureOpacity: 1, subtitle: "", ageLine: "比实际 −3 岁 (35–39)", sceneVersion: SceneEngine.version
    ), showsAgeLine: true)
    static let reading = scene(
        SceneSamples.parameters(slope: .steep, position: 0.35, projectedPosition: nil, weather: .rain, posture: .reading),
        focusActive: true,
        timer: SceneFocusTimer(kind: .reading, interval: now.addingTimeInterval(-600)...now.addingTimeInterval(900), travel: nil)
    )
    static let walking = scene(
        SceneSamples.parameters(slope: .gentle, position: 0.5, projectedPosition: nil, posture: .walking),
        focusActive: true,
        timer: SceneFocusTimer(
            kind: .walking, interval: now.addingTimeInterval(-60)...now.addingTimeInterval(240),
            travel: .init(interval: now.addingTimeInterval(-60)...now.addingTimeInterval(240), from: 0.5, to: 0.58)
        )
    )
    static let stale = SceneEntry(content: .placeholder(.stale, at: now))
    static let needsUpdate = SceneEntry(content: .placeholder(.needsAppUpdate, at: now))
}

#Preview("小号", as: .systemSmall) {
    SceneWidget()
} timeline: {
    PreviewEntries.ordinary
    PreviewEntries.withSubtitle
    PreviewEntries.ageLine
    PreviewEntries.reading
    PreviewEntries.walking
    PreviewEntries.stale
    PreviewEntries.needsUpdate
}

#Preview("中号", as: .systemMedium) {
    SceneWidget()
} timeline: {
    PreviewEntries.ordinary
    PreviewEntries.ageLine
    PreviewEntries.reading
    PreviewEntries.needsUpdate
}

#Preview("锁屏矩形", as: .accessoryRectangular) {
    SceneWidget()
} timeline: {
    PreviewEntries.ordinary
    PreviewEntries.reading
    PreviewEntries.needsUpdate
}

#Preview("锁屏圆形", as: .accessoryCircular) {
    SceneWidget()
} timeline: {
    PreviewEntries.ordinary
    PreviewEntries.reading
    PreviewEntries.stale
}

#Preview("锁屏一行", as: .accessoryInline) {
    SceneWidget()
} timeline: {
    PreviewEntries.ordinary
    PreviewEntries.withSubtitle
    PreviewEntries.stale
}
#endif
