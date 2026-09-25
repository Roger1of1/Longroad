import Foundation

/// 通知决定时的抑制与收紧条件（阶段 4 Task 12）。由 `NotificationCoordinator` 每次从库与 App Group 读出：
/// 跨源偏移变化（Task 6 `EngineService.latestCrossSourceStatus()?.suppressesRHRAlerts`，阶段 7 Task 5）、`AppPreferences.defersAcuteAlertsToWhoop`、
/// `NotificationReadiness`、`DetectorTightening.levels(feedback:)`、app 是否在前台。纯值，决策函数只读它。
public struct NotificationGuards: Sendable, Equatable {
    /// 「设备不一致」（规格 4.4 / 12）：抑制睡眠 RHR 相关通知——急性红色（主通道是睡眠 RHR）与睡眠 RHR 的长期发现。
    /// 取 `CrossSourceRHRStatus.suppressesRHRAlerts`：阶段 7 Task 5 起只在两源之差偏离个人偏移（`shifted`）时为真（裁定 R-P7-22）。
    public let deviceInconsistent: Bool
    /// 「急性预警交给 WHOOP，本 app 只看长期」（规格 7.1）。
    public let acuteDeferredToWhoop: Bool
    /// 可以推送的层（默认三层全开；Roger 看过真实数据回放后可关）。
    public let readiness: Set<NotificationLayer>
    /// 各层的 PPV 收紧级（0–2；缺键为 0）。
    public let tightening: [NotificationLayer: Int]
    /// app 此刻在前台（立即送达的急性走横幅通道）。
    public let appInForeground: Bool

    public init(
        deviceInconsistent: Bool = false,
        acuteDeferredToWhoop: Bool = false,
        readiness: Set<NotificationLayer> = Set(NotificationLayer.allCases),
        tightening: [NotificationLayer: Int] = [:],
        appInForeground: Bool = false
    ) {
        self.deviceInconsistent = deviceInconsistent
        self.acuteDeferredToWhoop = acuteDeferredToWhoop
        self.readiness = readiness
        self.tightening = tightening
        self.appInForeground = appInForeground
    }

    /// 该层的收紧级，夹在 0…`Tightening.maximumLevel`。
    public func level(_ layer: NotificationLayer) -> Int {
        min(max(tightening[layer] ?? 0, 0), AppCoreConstants.Notification.Tightening.maximumLevel)
    }
}
