import Foundation
import Synchronization

/// 「身体不适」标签改了之后要做的事（2026-10-08）：`UserStateTagService` 只建一次，触发中枢随档案重建，所以服务的 `onChange` 经这一层
/// 转到此刻的中枢。组合根在初始化之后装上（`install`：经 `AppEnvironment.userStateTagsChanged()`）；装上之前改的标签只等下一次结算。
final class UserStateTagChangeRelay: Sendable {
    private let action = Mutex<(@Sendable () async -> Void)?>(nil)

    func install(_ newAction: @escaping @Sendable () async -> Void) {
        action.withLock { $0 = newAction }
    }

    /// 转给此刻装上的那一个，不等它做完：重跑引擎要排在在飞的结算之后拿通行证、再从检查点续跑，服务的 `onChange` 等着的话，
    /// 「我的感觉」页的按钮一直是灰的、标签也一直不刷新。
    func fire() {
        guard let current = action.withLock({ $0 }) else { return }
        Task { await current() }
    }
}
