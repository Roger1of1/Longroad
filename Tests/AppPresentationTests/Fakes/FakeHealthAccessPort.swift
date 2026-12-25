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

    func startUsingHealth() async {
        calls.append("startUsingHealth")
        if holdsStart {
            await withCheckedContinuation { heldStarts.append($0) }
        }
        onStart?()
        if requested != nil { requested = true }
    }

    // MARK: - Apple's sheet ("Use my data", D-UI-25)

    /// While true, `startUsingHealth` waits after its call is recorded, as while Apple's sheet is up, until `releaseStart()`.
    @ObservationIgnored var holdsStart = false
    /// What the reading finds once the sheet is answered.
    @ObservationIgnored var onStart: (() -> Void)?
    @ObservationIgnored private var heldStarts: [CheckedContinuation<Void, Never>] = []

    func releaseStart() {
        let held = heldStarts
        heldStarts = []
        for continuation in held {
            continuation.resume()
        }
    }

    func reloadHealthFacts() async {
        calls.append("reloadHealthFacts")
    }
}
