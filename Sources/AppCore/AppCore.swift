import AgeEngine
import FocusSession
import Foundation
import HealthKitSource
import Ingestion
import SceneEngine
import Storage

/// 主 app 进程的服务层命名空间（规格 11.2：Settlement → SceneEngine → 组件 / app 屏 / Live Activity）。
///
/// 依赖边界：可 import 全部包，但**不** import ActivityKit / WidgetKit / BackgroundTasks / UserNotifications——
/// 那些只在 app target 的薄适配器里。场景服务（`SceneService`）、触发中枢（`TriggerHub`）、专注会话服务（`FocusSessionService`）、
/// 后台刷新（`BackgroundRefreshRunner`）都在这个包里，由 app 的组合根装配。
public enum AppCore {
    public static let version = "3.0.0"
}
