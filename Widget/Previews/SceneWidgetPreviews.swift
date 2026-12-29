#if DEBUG
import SceneEngine
import SceneRendering
import SwiftUI
import WidgetCore
import WidgetKit

// 锁定屏幕三个家族 × 各状态的 #Preview（阶段 3 计划 Task 14「五家族快照各一张（浅深）」：视图在 widget target 里，
// 不进 `swift test`，用预览覆盖；深色在 Xcode 预览画布的外观切换里看）。The Home Screen's two sizes left this widget in every build on
// 28 December 2026 (D-UI-34). 条目时刻与计时都相对 `Date()`，预览里计时细线会走。
// 字幕与年龄行是 app 进程渲染好放进快照的字，这里用它们的英文样例（阶段 6 Task 11：夹具不写中文字面量）；widget 自己出的字
//（占位句、锁定句、坡度词、按钮）随 widget 进程的语言（`WidgetLanguage`）。锁定条目（`.locked`）每个家族各一张。

private enum PreviewEntries {
    static let now = Date()

    static func scene(
        _ parameters: SceneParameters, session: WidgetFacts.Session? = nil, timer: SceneFocusTimer? = nil
    ) -> SceneEntry {
        SceneEntry(content: SceneWidgetEntry(
            date: now, parameters: parameters, showsAgeLine: false,
            focusActive: session != nil, focusTimer: timer, session: session, placeholder: nil
        ))
    }

    static let ordinary = scene(SceneSamples.parameters(slope: .care, position: 0.45, projectedPosition: 0.7, weather: .cloudy))
    static let withSubtitle = scene(SceneParameters(
        slopeTier: .steady, position: 0.3, projectedPosition: nil, weather: .clear, body: .level,
        spirit: SceneSamples.spirit(for: .steady), posture: .standing, keyframePhase: 0,
        sketch: [.dashedGround], figureOpacity: 1, subtitle: "Waiting on sleep data", ageLine: "Learning your body age", sceneVersion: SceneEngine.version
    ))
    static let reading = scene(
        SceneSamples.parameters(slope: .recover, position: 0.35, projectedPosition: nil, weather: .rain, posture: .reading),
        session: .focusing(until: now.addingTimeInterval(900)),
        timer: SceneFocusTimer(kind: .reading, interval: now.addingTimeInterval(-600)...now.addingTimeInterval(900), travel: nil)
    )
    static let stale = SceneEntry(content: .placeholder(.stale, at: now))
    static let needsUpdate = SceneEntry(content: .placeholder(.needsAppUpdate, at: now))
    static let locked = SceneEntry(content: .locked(at: now))
}

#Preview("锁屏矩形", as: .accessoryRectangular) {
    SceneWidget()
} timeline: {
    PreviewEntries.ordinary
    PreviewEntries.reading
    PreviewEntries.needsUpdate
    PreviewEntries.locked
}

#Preview("锁屏圆形", as: .accessoryCircular) {
    SceneWidget()
} timeline: {
    PreviewEntries.ordinary
    PreviewEntries.reading
    PreviewEntries.stale
    PreviewEntries.locked
}

#Preview("锁屏一行", as: .accessoryInline) {
    SceneWidget()
} timeline: {
    PreviewEntries.ordinary
    PreviewEntries.withSubtitle
    PreviewEntries.stale
    PreviewEntries.locked
}
#endif
