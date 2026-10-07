import AppCore
import Foundation

/// 锁定的呈现（阶段 6 第 3.5 节）：权益状态 → 锁定原因（锁定叠层的标题与主按钮、设置购买节、场景叠层按它选）。纯函数。
///
/// | 权益 | 原因 |
/// |---|---|
/// | `trialAvailable` | `.trialAvailable`（从没开始过试用） |
/// | `trialExpired` | `.trialEnded` |
/// | `revoked` | `.refunded` |
/// | `trialActive`、`unlocked`、nil | 不锁（nil） |
///
/// 车道 C（Task 9）按 Task 4 Interfaces 的签名与映射先建的副本，好让场景屏在自己的分支上编得过；与车道 A 合并时以 Task 4 的为准、删掉本副本。
public enum LockPresentation {
    /// nil = 不锁；state 为 nil（未判定）也返回 nil（R-P6-23 由场景叠层另判 pending）。
    public static func reason(for state: EntitlementState?) -> LockReason? {
        switch state {
        case .trialAvailable?: .trialAvailable
        case .trialExpired?: .trialEnded
        case .revoked?: .refunded
        case .trialActive?, .unlocked?, nil: nil
        }
    }
}
