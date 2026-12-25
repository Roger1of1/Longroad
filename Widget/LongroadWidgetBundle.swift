import SwiftUI
import WidgetKit

/// widget extension 入口（阶段 3 Task 14）：山坡小人组件（五家族 + StandBy）与专注会话的 Live Activity。
///
/// 进程约束（规格 11.1）：只读 `SceneSnapshot` 最新一行与进行中的 `FocusSession`，不跑引擎、不调 WHOOP API；
/// 只链接 Storage、SceneEngine、FocusSession、SceneRendering、VitalsCore 与它们之上的 WidgetCore（见 project.yml）, plus FigureRig
/// through SceneRendering since 28 October 2026 (the figure's pose: pure values, no engine).
/// 会改状态的按钮（开始 / 结束专注、自评）是 `LiveActivityIntent`，在主 app 进程执行；点小人的年龄行只在本进程写一个标志。
/// The Internal and Beta builds (`LONGROAD_FREE`) add the drawn-figure widget (`DrawnFigureWidget`, D-UI-21, 17 November 2026; a
/// prototype until 18 December 2026, when Roger chose it as the finished one, "只留会动的": since then it is those builds'
/// Hillside Walker on the Home Screen, under that name, and `SceneWidget` keeps the Lock Screen sizes there);
/// the public Release build registers and compiles none of it. Its ungated motion test (`MotionTestWidget`, the night of 18
/// November 2026) is a test widget: in Internal and Beta until 17 December 2026 (Roger: "把多余的widget删掉就只剩下成品"), since
/// then registered and compiled in the Internal build alone (`LONGROAD_MOTION_TEST`, project.yml), where the simulator check
/// films it beside the prototype (tools/widget-sim-check.sh); the gallery of the Beta, the build testers get, has no test
/// widget. Beside it since 25 December 2026 the words test (`WordsTestWidget`, D-UI-25), the drawn widget over a made-up morning, for the
/// touch. The Internal build also notes when the extension's code first runs (`init`), the zero of the drawn widgets' stopwatch
/// (27 November 2026, `DrawnFigureStopwatchLog`; the Beta did too until 25 December 2026, D-UI-25).
@main
struct LongroadWidgetBundle: WidgetBundle {
    init() {
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
        DrawnFigureStopwatchLog.noteLaunch()
        #endif
    }

    var body: some Widget {
        SceneWidget()
        #if LONGROAD_FREE
        DrawnFigureWidget()
        #endif
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
        MotionTestWidget()
        WordsTestWidget()
        #endif
        FocusLiveActivity()
    }
}
