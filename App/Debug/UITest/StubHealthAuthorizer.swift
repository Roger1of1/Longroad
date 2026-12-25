#if DEBUG
import Foundation
import ModelEngine
import os
import VitalsCore

/// UI 测试的 HealthKit 授权（裁定 R-P6-17）：不弹系统授权页；「请求过没有」记在内存里，请求一次即为真（不分性别与夜间来源）。
/// `dismissesFirstSheet`: the first request ends without an answer, as when Apple's sheet is swiped away, and iOS would still ask
/// (`DebugLaunchScreen.dismissesHealthSheet`).
final class StubHealthAuthorizer: HealthAuthorizing, Sendable {
    private let requested: OSAllocatedUnfairLock<Bool>
    private let dismissesNext: OSAllocatedUnfairLock<Bool>

    init(requested: Bool, dismissesFirstSheet: Bool = false) {
        self.requested = OSAllocatedUnfairLock(initialState: requested)
        dismissesNext = OSAllocatedUnfairLock(initialState: dismissesFirstSheet)
    }

    func requestAuthorization(sex: Sex?, nightSource: NightSource) async {
        let isDismissed: Bool = dismissesNext.withLock { dismisses in
            defer { dismisses = false }
            return dismisses
        }
        if !isDismissed {
            requested.withLock { $0 = true }
        }
        await UITestRequests.shared.askedForHealth()
    }

    func authorizationRequested(nightSource: NightSource) async -> Bool? {
        requested.withLock { $0 }
    }

    func additionsRequested(sex: Sex) async -> Bool? {
        requested.withLock { $0 }
    }
}
#endif
