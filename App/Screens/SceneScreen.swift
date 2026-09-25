import SwiftUI

/// 打开 app 只有这一屏（规格 10.6 app 屏）。阶段 6 Task 1：顶层屏幕无参、从环境取组合根（`AppRootView` 注入）；
/// 场景屏的模型要在构造时带着组合根，故本体在 `SceneScreenContent`。Task 9 重建。
struct SceneScreen: View {
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        SceneScreenContent(environment: environment)
    }
}
