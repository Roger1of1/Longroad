import Foundation
import Synchronization
import Testing
@testable import AppCore

/// 删 app 之后 Keychain 里的残留（阶段 5 B 线，裁定 R-P5-B13），与删除全部数据之后回到首启（R-P5-B11）。
@Suite("安装标记：全新安装清残留凭据；删除全部数据之后回到首启")
struct InstallMarkerTests {

    private let at = Date(timeIntervalSince1970: 1_790_000_000)

    @Test("全新安装（没有标记、引导没走完）：删残留凭据、写标记；之后不再删")
    func freshInstallSweeps() {
        let defaults = makeDefaults()
        let removals = Mutex(0)
        let first = InstallMarker.run(defaults: defaults, onboardingCompleted: false, at: at) { removals.withLock { $0 += 1 } }
        #expect(first == .sweptLeftovers)
        let second = InstallMarker.run(defaults: defaults, onboardingCompleted: false, at: at) { removals.withLock { $0 += 1 } }
        #expect(second == .alreadyMarked)
        #expect(removals.withLock { $0 } == 1)
    }

    @Test("升级上来的老安装（引导已走完）：只写标记，不删凭据")
    func upgradeDoesNotSweep() {
        let defaults = makeDefaults()
        let removals = Mutex(0)
        let outcome = InstallMarker.run(defaults: defaults, onboardingCompleted: true, at: at) { removals.withLock { $0 += 1 } }
        #expect(outcome == .markedExistingInstall)
        #expect(removals.withLock { $0 } == 0)
    }

    @Test("删失败：不写标记，下次再试")
    func failureRetries() {
        let defaults = makeDefaults()
        let failed = InstallMarker.run(defaults: defaults, onboardingCompleted: false, at: at) { throw FakeFailure(message: "locked") }
        #expect(failed == .sweepFailed)
        #expect(InstallMarker.run(defaults: defaults, onboardingCompleted: false, at: at) {} == .sweptLeftovers)
    }

    @MainActor
    @Test("HealthKit 就绪闸复位：复位后重新准备；复位之前开始的准备不再记为就绪")
    func readinessGateReset() async {
        let gate = HealthReadinessGate { true }
        let prepares = Mutex(0)
        #expect(await gate.ensureReady { prepares.withLock { $0 += 1 }; return true })
        #expect(await gate.ensureReady { prepares.withLock { $0 += 1 }; return true })
        #expect(prepares.withLock { $0 } == 1)
        gate.reset()
        #expect(gate.isReady == false)
        #expect(await gate.ensureReady { prepares.withLock { $0 += 1 }; return true })
        #expect(prepares.withLock { $0 } == 2)

        gate.reset()
        let slow = Task { @MainActor in
            await gate.ensureReady {
                try? await Task.sleep(for: .milliseconds(100))
                return true
            }
        }
        try? await Task.sleep(for: .milliseconds(20))
        gate.reset()
        #expect(await slow.value)
        #expect(gate.isReady == false, "复位之前开始的准备不记为就绪")
    }
}
