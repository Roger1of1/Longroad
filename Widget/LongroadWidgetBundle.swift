import SwiftUI
import WidgetKit

/// widget extension 入口（阶段 3 Task 14）：山坡小人组件（五家族 + StandBy）与专注会话的 Live Activity。
///
/// 进程约束（规格 11.1）：只读 `SceneSnapshot` 最新一行与进行中的 `FocusSession`，不跑引擎、不调 WHOOP API；
/// 只链接 Storage、SceneEngine、FocusSession、SceneRendering、VitalsCore 与它们之上的 WidgetCore（见 project.yml）, plus FigureRig
/// through SceneRendering since 28 October 2026 (the figure's pose: pure values, no engine).
/// 会改状态的按钮（开始 / 结束专注、自评）是 `LiveActivityIntent`，在主 app 进程执行；点小人的年龄行只在本进程写一个标志。
/// The Hillside Walker is two widgets under one name: on the Home Screen the drawn figure who moves (`DrawnFigureWidget`, D-UI-21, 17
/// November 2026; Roger chose it as the finished one on 18 December 2026, "只留会动的"), on the Lock Screen the painted scene
/// (`SceneWidget`). Both are in every build since 28 December 2026 (D-UI-34); until then the public one had the painted scene alone, in
/// all five sizes. Beside them the Internal build alone (`LONGROAD_MOTION_TEST`, project.yml) has the touch test (`TouchTestWidget`), the
/// drawn widget over a made-up morning, which the simulator check touches (tools/widget-sim-check.sh); no other build's gallery has a
/// test widget (Roger, 17 December 2026: "把多余的widget删掉就只剩下成品"). The Internal build also notes when the extension's code
/// first runs (`init`), the zero of the drawn widgets' stopwatch (27 November 2026, `DrawnFigureStopwatchLog`).
@main
struct LongroadWidgetBundle: WidgetBundle {
    init() {
        #if LONGROAD_MOTION_TEST
        DrawnFigureStopwatchLog.noteLaunch()
        #endif
    }

    var body: some Widget {
        SceneWidget()
        DrawnFigureWidget()
        #if LONGROAD_MOTION_TEST
        TouchTestWidget()
        #endif
        FocusLiveActivity()
    }
}
