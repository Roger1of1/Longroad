import AppCore
import AppPresentation
import Foundation
import Observation

/// 假健康端口：档案事实与标志可改；「是否已请求」可编排（nil = 设备不支持），请求之后变 true。
@Observable @MainActor
final class FakeHealthAccessPort: HealthAccessPort {
    var healthFacts: HealthProfileFacts?
    var needsProfile = false
    var hasWhoopStepWrites = false
    var requested: Bool? = false
    private(set) var calls: [String] = []

    func healthAuthorizationRequested() async -> Bool? {
        calls.append("healthAuthorizationRequested")
        return requested
    }

    func requestHealthAccess() async {
        calls.append("requestHealthAccess")
        if requested != nil { requested = true }
    }

    func reloadHealthFacts() async {
        calls.append("reloadHealthFacts")
    }
}
