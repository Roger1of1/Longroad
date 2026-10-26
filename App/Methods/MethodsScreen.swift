import AppPresentation
import SwiftUI

/// 方法页（规格 10.6「方法页与免责」、第 16 节诚实清单；阶段 6 Task 12；Field Notebook 样稿 `p-meth`）。从设置的 About 与 DEBUG 直达
///（`-DVScreen methods` / `methodsScorecard` / `experiment`）进入。
///
/// `MethodsScreen()`（`AppRootView` 与设置的 About）或 `MethodsScreen(jumpTo:)`（设置里的「Learn more」，进页滚到那一节）：
/// 从环境取组合根，带着它（`ExperimentStatusPort`）与文案语言构造模型，本体在 `MethodsPage`（与 `SceneScreen` / `SceneScreenContent`
/// 同一做法）。
struct MethodsScreen: View {
    /// 进页即滚到的那一项（`MethodsModel.Item.id`；设置里的「Learn more」带进来）；nil = 页首。
    var jumpTo: String?
    @Environment(AppEnvironment.self) private var environment

    var body: some View {
        MethodsPage(model: MethodsModel(port: environment, language: AppLanguage.current, whoopAvailable: environment.whoopAvailable), jumpTo: jumpTo)
    }
}
