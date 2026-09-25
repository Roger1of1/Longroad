import AppCore
import AppPresentation
import Foundation
import Ingestion

/// 阶段 6 第 7.1 节：组合根遵守 `SettingsPort`。只转发（偏好、档案项、VO2 校准在 `AppEnvironment.swift`）。
extension AppEnvironment: SettingsPort {

    /// 三层检测器通知的 readiness（App Group；裁定 R-P6-10 的「Alert Layers (Advanced)」）。每次现读。
    var notificationReadiness: Set<NotificationLayer> {
        NotificationReadiness.load(from: defaults)
    }

    func updateNotificationReadiness(_ layers: Set<NotificationLayer>) {
        NotificationReadiness.save(layers, to: defaults)
    }

    /// 最近一次跨源静息心率一致性状态（裁定 R-P6-14）；引擎没建（档案缺失、HealthKit 未就绪）为 nil。
    func crossSourceStatus() async -> CrossSourceRHRStatus? {
        await engine?.latestCrossSourceStatus()
    }
}
