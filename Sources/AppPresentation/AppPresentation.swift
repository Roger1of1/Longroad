import Foundation

/// 呈现层的命名空间（阶段 6 灰盒 UI，裁定 R-P6-1）。
///
/// `@Observable @MainActor` 视图模型与纯函数的呈现判定（路由、叠层、错误映射、校验、按钮可用性、结果文案的选择）都在这里，
/// 有单测；它们经 `Ports/` 里的十二个端口协议读写组合根（`AppEnvironment` 在 app target 的 `App/Ports/` 里逐个遵守），
/// 测试用 `Tests/AppPresentationTests/Fakes/` 的假端口。
///
/// 依赖边界：Foundation、Observation、os、AppCore、Ingestion、Insights、Storage、SceneEngine、FocusSession、Experiment、VitalsCore、WhoopClient；
/// **不** import SwiftUI、UIKit、HealthKit、StoreKit、ActivityKit、WidgetKit、UserNotifications。模型不出字：只给语义枚举，
/// 视图把它们 `switch` 成 String Catalog 的语义键；后端句子由模型按注入的 `CopyLanguage` 渲染（裁定 R-P6-2）。
public enum AppPresentation {
    public static let version = "1.0.0"
}
