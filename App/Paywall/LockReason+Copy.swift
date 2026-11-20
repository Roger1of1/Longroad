import AppPresentation
import SwiftUI

/// 锁定原因的说法（锁定叠层与设置购买节共用；模型只给语义枚举，视图在这里 `switch` 成目录键，裁定 R-P6-2）。来源中立：说「每晚的
/// 数据同步」，不点名 WHOOP（R-P6-36）。
extension LockReason {

    /// 标题：开始你的免费试用 / 你的免费试用已结束 / 你的订阅已结束 / 购买已退款，访问暂停。
    var titleKey: LocalizedStringKey {
        switch self {
        case .neverSubscribed: "locked.title.neverSubscribed"
        case .trialEnded: "locked.title.trialEnded"
        case .subscriptionEnded: "locked.title.subscriptionEnded"
        case .refunded: "locked.title.refunded"
        }
    }

    var messageKey: LocalizedStringKey {
        switch self {
        case .neverSubscribed: "locked.message.neverSubscribed"
        case .trialEnded, .subscriptionEnded: "locked.message.ended"
        case .refunded: "locked.message.refunded"
        }
    }

    /// 主按钮（开付费墙）：从没买过是「Start free trial」，否则「See plans」（`offersTrial`）。
    var primaryActionKey: LocalizedStringKey {
        offersTrial ? "paywall.action.startTrial" : "paywall.action.seePlans"
    }
}
