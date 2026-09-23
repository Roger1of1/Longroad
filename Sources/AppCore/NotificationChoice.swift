import Foundation

/// 引导第五步（规格 10.7「通知权限」）或设置页里本人对通知授权做过的选择。存在 `AppPreferences.notificationChoice`；
/// nil = 没有记录（这版之前走完的引导）。
public enum NotificationChoice: String, Sendable, Equatable, Codable {
    /// 点了「允许通知」或在设置页手动开启：系统弹窗已出过，之后再申请只是查询。
    case requested
    /// 引导里点了「稍后」：不再自动申请，由设置页的手动入口补做。
    case deferred
}
