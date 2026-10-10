import AppPresentation
import SwiftUI

/// WHOOP 连接结果的说法（模型只给语义枚举，视图在这里 `switch` 成目录键；裁定 R-P6-2）。引导的夜间数据一页与设置的 WHOOP 页共用（`WhoopConnectPanel`）。
extension WhoopConnectOutcome {

    var messageKey: LocalizedStringKey {
        switch self {
        case .connected: "onboarding.whoop.connected"
        case .cancelled: "onboarding.whoop.outcome.cancelled"
        case .rejected(let status): "onboarding.whoop.outcome.rejected \(status)"
        case .credentialsNotSaved: "onboarding.whoop.outcome.credentialsNotSaved"
        case .failed: "onboarding.whoop.outcome.failed"
        }
    }
}
