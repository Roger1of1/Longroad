import AppCore
import Foundation

/// 锁定呈现的判定（阶段 6 第 3.3、3.5 节；裁定 R-P6-8、R-P6-23）：由权益状态求锁定原因。场景屏的锁定叠层（T9 `SceneChrome`）、
/// 设置购买节（`PurchaseStatus`）、锁定叠层的标题与主按钮都按这一张表；锁定与否与 `EntitlementState.isLocked` 同一判据。
public enum LockPresentation {

    /// nil = 不锁；state 为 nil（未判定）也返回 nil（R-P6-23 由场景叠层另判 pending）。
    public static func reason(for state: EntitlementState?) -> LockReason? {
        switch state {
        case .neverSubscribed?: .neverSubscribed
        case .expired(_, let wasTrial)?: wasTrial ? .trialEnded : .subscriptionEnded
        case .revoked?: .refunded
        case .subscribed?, .unlocked?, nil: nil
        }
    }
}
