import AppPresentation
import SwiftUI

/// 付费墙失败的说法（模型只给语义枚举，视图在这里 `switch` 成目录键；裁定 R-P6-2）。付费墙与设置购买节共用。
extension PaywallFailure {

    var titleKey: LocalizedStringKey {
        switch self {
        case .storeUnavailable: "paywall.failure.storeUnavailable.title"
        case .purchaseUnverified: "paywall.failure.purchaseUnverified.title"
        case .restoreFoundNothing: "paywall.failure.restoreFoundNothing.title"
        case .purchaseFailed: "paywall.failure.purchaseFailed.title"
        }
    }

    var messageKey: LocalizedStringKey {
        switch self {
        case .storeUnavailable: "paywall.failure.storeUnavailable.message"
        case .purchaseUnverified: "paywall.failure.purchaseUnverified.message"
        case .restoreFoundNothing: "paywall.failure.restoreFoundNothing.message"
        case .purchaseFailed: "paywall.failure.purchaseFailed.message"
        }
    }
}
