import AppCore
import Foundation
import Ingestion

/// 设置页的偏好、档案项与通知层（阶段 6 第 7.1 节）。
@MainActor
public protocol SettingsPort: AnyObject {
    var preferences: AppPreferences { get }
    var profileSettings: ProfileSettings { get }
    /// 三层检测器通知的 readiness（`NotificationReadiness`；裁定 R-P6-10 的「Alert Layers (Advanced)」）。
    var notificationReadiness: Set<NotificationLayer> { get }
    func updatePreferences(_ change: (inout AppPreferences) -> Void)
    /// 存并重建引擎一侧（年龄服务持有设置；训练者还会改档案）。
    func updateProfileSettings(_ settings: ProfileSettings)
    func updateNotificationReadiness(_ layers: Set<NotificationLayer>)
    func applyVO2Calibration(_ value: Double?) async -> VO2CalibrationOutcome
    /// 最近一次跨源静息心率一致性状态；引擎未建或没有记录为 nil（裁定 R-P6-14）。
    func crossSourceStatus() async -> CrossSourceRHRStatus?
}
