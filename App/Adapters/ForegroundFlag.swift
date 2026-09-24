import Foundation
import Synchronization

/// app 此刻是否在前台（`scenePhase == .active`；阶段 4 Task 12）。通知协调器在自己的 actor 上同步读它，决定立即送达的急性通知走横幅
/// 还是推送——那里读不了 MainActor 上的 `UIApplication.applicationState`。触发 2 置 true，`scenePhase` 离开 `.active` 置 false。
final class ForegroundFlag: Sendable {
    private let value = Mutex(false)

    var isActive: Bool {
        value.withLock { $0 }
    }

    func set(_ active: Bool) {
        value.withLock { $0 = active }
    }
}
