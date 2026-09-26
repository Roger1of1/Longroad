#if DEBUG
import Foundation
import os
import VitalsCore

/// UI 测试的 HealthKit 授权（裁定 R-P6-17）：不弹系统授权页；「请求过没有」记在内存里，请求一次即为真。
final class StubHealthAuthorizer: HealthAuthorizing, Sendable {
    private let requested: OSAllocatedUnfairLock<Bool>

    init(requested: Bool) {
        self.requested = OSAllocatedUnfairLock(initialState: requested)
    }

    func requestAuthorization(nightSource: NightSource) async {
        requested.withLock { $0 = true }
    }

    func authorizationRequested(nightSource: NightSource) async -> Bool? {
        requested.withLock { $0 }
    }
}
#endif
