import Foundation

/// 通知的送达通道（规格 7.4「app 前台时改为 in-app 横幅」）。呈现属 UI；这里只给通道。
public enum DeliveryChannel: String, Sendable, Codable {
    /// 系统本地通知（app 不在前台，或顺延到之后的时刻）。
    case push
    /// app 在前台、立即送达：横幅。目前经系统通知送出，由 app 的通知中心代理（`NotificationResponseAdapter` 的 `willPresent`）
    /// 在前台以横幅呈现。
    case banner
}
