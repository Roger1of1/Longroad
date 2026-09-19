import SwiftUI
import WidgetKit

/// widget extension 入口。本任务只有占位组件；timeline provider、五家族 + StandBy、AppIntent 按钮、
/// Live Activity 视图由 Task 14 填。
///
/// 进程约束（规格 11.1）：只读 `SceneSnapshot` 最新一行与进行中的 `FocusSession`，不跑引擎、不调 WHOOP API；
/// 只链接 Storage、SceneEngine、FocusSession、SceneRendering、VitalsCore（见 project.yml）。
@main
struct DualVitalsWidgetBundle: WidgetBundle {
    var body: some Widget {
        DualVitalsWidget()
    }
}
