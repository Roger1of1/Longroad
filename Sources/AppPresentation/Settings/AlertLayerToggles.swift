import AppCore
import Foundation

/// 通知的两层开关（阶段 6 裁定 R-P6-10），纯函数：
///
/// - **Strain Alerts**（设置 › Notifications）= `!AppPreferences.defersAcuteAlertsToWhoop`。来源中立（附录 C）：开关管的是本 app 的负荷提醒
///   本身开不开（`NotificationGuards.acuteDeferredToWhoop` 为真就不推急性），不是「交给 WHOOP」——只戴 Apple Watch 的人没有 WHOOP 可交。
///   偏好，删除 WHOOP 数据时保留。
/// - **Alert Layers (Advanced)** = 三层检测器的 readiness（`NotificationReadiness`）：按 WHOOP 数据校准、在 `whoopDerivedDefaultsKeys` 里，
///   删除 WHOOP 数据时复位，所以不当普通偏好。
///
/// 两者**互不写对方**：拨负荷提醒只改 `defersAcuteAlertsToWhoop`、不碰 readiness；拨某一层只改那一层的 readiness、不碰偏好。
public enum AlertLayerToggles {

    /// 负荷提醒开着吗。
    public static func strainAlertsOn(_ preferences: AppPreferences) -> Bool {
        !preferences.defersAcuteAlertsToWhoop
    }

    /// 拨负荷提醒：只改 `defersAcuteAlertsToWhoop`（取反）。
    public static func setStrainAlerts(_ on: Bool, in preferences: inout AppPreferences) {
        preferences.defersAcuteAlertsToWhoop = !on
    }

    /// 拨一层：只加或减那一层；三层全关也允许（Roger 看过回放后可以只留想要的）。
    public static func toggled(_ layer: NotificationLayer, on: Bool, in layers: Set<NotificationLayer>) -> Set<NotificationLayer> {
        var updated = layers
        if on {
            updated.insert(layer)
        } else {
            updated.remove(layer)
        }
        return updated
    }
}
