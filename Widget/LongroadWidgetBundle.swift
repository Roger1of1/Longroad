import SwiftUI
import WidgetKit

/// widget extension 入口（阶段 3 Task 14）：山坡小人组件（五家族 + StandBy）与专注会话的 Live Activity。
///
/// 进程约束（规格 11.1）：只读 `SceneSnapshot` 最新一行与进行中的 `FocusSession`，不跑引擎、不调 WHOOP API；
/// 只链接 Storage、SceneEngine、FocusSession、SceneRendering、VitalsCore 与它们之上的 WidgetCore（见 project.yml）, plus FigureRig
/// through SceneRendering since 28 October 2026 (the figure's pose: pure values, no engine).
/// 会改状态的按钮（开始 / 结束专注、自评）是 `LiveActivityIntent`，在主 app 进程执行；点小人的年龄行只在本进程写一个标志。
/// The Internal and Beta builds (`LONGROAD_FREE`) add the drawn-figure prototype (`DrawnFigureWidget`, D-UI-21, 17 November 2026)
/// and, since the night of 18 November 2026, its ungated motion test (`MotionTestWidget`); the public Release build registers and
/// compiles none of it. Those two builds also note when the extension's code first runs (`init`), the zero of the drawn widgets'
/// stopwatch (27 November 2026, `DrawnFigureStopwatchLog`).
@main
struct LongroadWidgetBundle: WidgetBundle {
    init() {
        #if LONGROAD_FREE
        DrawnFigureStopwatchLog.noteLaunch()
        #endif
    }

    var body: some Widget {
        SceneWidget()
        #if LONGROAD_FREE
        DrawnFigureWidget()
        MotionTestWidget()
        #endif
        FocusLiveActivity()
    }
}
