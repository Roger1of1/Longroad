import Foundation
import SceneEngine
import SceneRendering
import SwiftUI
import WidgetKit

/// 组件里的场景：背景层与小人层分开叠（`SceneLayers` 的约定）。小人层加 `.widgetAccentable()`，着色模式与锁屏单色下
/// 小人与坡分成两种色调（规格 10.6「小人用 `.widgetAccentable()` 与坡分离」）；两层坐标一致，全彩时叠起来与一次画全部相同。
///
/// 非全彩渲染（accented 着色、vibrant 锁屏与 StandBy 夜间）一律让渲染实现走单色：信息只靠形状读，不靠颜色（规格 10.6）。
/// 组件不做肢体动画（`SceneRenderContext.widget` 固定 `animatesLimbs: false`，关键帧相位 0）。
///
/// The figure is the day's body (the daily age's phase 2, `WidgetStoreAccess.figureBody`): with only the reference painted, the
/// reference, as before.
///
/// The picture is lit by the local time of the entry's `date` (D-UI-17): the timeline has entries through the twilights
/// (`SceneWidgetPlanner`, `SceneDaylight.moments`), so the sky darkens in the evening within the same timeline, no reload.
struct LayeredSceneView: View {
    let parameters: SceneParameters
    let canvas: SceneCanvas
    var focusTimer: SceneFocusTimer?
    /// The entry's date; nil draws the day.
    var date: Date?

    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        let monochrome = renderingMode != .fullColor
        let daylight: SceneDaylight = date.map { SceneDaylight(at: $0, calendar: .autoupdatingCurrent) } ?? .day
        ZStack {
            SceneView(
                parameters: parameters,
                context: .widget(canvas, focusTimer: focusTimer, monochrome: monochrome, layers: .backdrop, daylight: daylight)
            )
            SceneView(
                parameters: parameters,
                context: .widget(canvas, focusTimer: focusTimer, monochrome: monochrome, layers: .figure, daylight: daylight)
            )
            .widgetAccentable()
        }
        // The day's body (the daily age's phase 2): the snapshot's age in the person's figure family, stills from that body.
        .environment(\.sceneFigureBody, WidgetStoreAccess.figureBody(for: parameters, at: date ?? Date()))
    }
}
