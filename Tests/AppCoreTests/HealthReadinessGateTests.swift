import Foundation
import Testing
@testable import AppCore

/// 组合根的 HealthKit 就绪闸门：锁屏冷启动不能把「读不到」定成永久的「档案缺失」。
@Suite("HealthKit 就绪闸门（锁屏冷启动不锁死）")
@MainActor
struct HealthReadinessGateTests {

    /// 记录准备步骤被调了几次；`results` 依次给每次调用的返回值（用完取最后一个）。
    @MainActor
    final class Preparer {
        private(set) var calls = 0
        var results: [Bool]
        var delay: Duration?

        init(results: [Bool], delay: Duration? = nil) {
            self.results = results
            self.delay = delay
        }

        func prepare() async -> Bool {
            calls += 1
            if let delay { try? await Task.sleep(for: delay) }
            return results.count > 1 ? results.removeFirst() : (results.first ?? false)
        }
    }

    /// 锁屏开关。
    @MainActor
    final class Lock {
        var unlocked = false
    }

    @Test("锁屏时不跑准备步骤、不记为就绪；解锁后跑一次并记为就绪，之后不再跑")
    func lockedDeviceDefersPreparation() async {
        let lock = Lock()
        let gate = HealthReadinessGate { lock.unlocked }
        let preparer = Preparer(results: [true])

        #expect(await gate.ensureReady { await preparer.prepare() } == false)
        #expect(preparer.calls == 0, "锁屏时不去读档案（读到的只会是错误）")
        #expect(!gate.isReady)

        lock.unlocked = true
        #expect(await gate.ensureReady { await preparer.prepare() })
        #expect(gate.isReady)
        #expect(await gate.ensureReady { await preparer.prepare() })
        #expect(preparer.calls == 1, "就绪后不再重复准备")
    }

    @Test("准备失败（读到一半撞上锁屏、来源缓存没刷上）不记为就绪，下一个触发再试")
    func failedPreparationIsRetried() async {
        let gate = HealthReadinessGate { true }
        let preparer = Preparer(results: [false, true])

        #expect(await gate.ensureReady { await preparer.prepare() } == false)
        #expect(!gate.isReady)
        #expect(await gate.ensureReady { await preparer.prepare() })
        #expect(gate.isReady)
        #expect(preparer.calls == 2)
    }

    @Test("并发进来的调用（前台与后台任务同时）合并成一次准备，都拿到同一个结果")
    func concurrentCallsShareOnePreparation() async {
        let gate = HealthReadinessGate { true }
        let preparer = Preparer(results: [true], delay: .milliseconds(100))

        async let first = gate.ensureReady { await preparer.prepare() }
        async let second = gate.ensureReady { await preparer.prepare() }
        let results = await [first, second]

        #expect(results == [true, true])
        #expect(preparer.calls == 1)
    }
}
