import Foundation
import os
import Synchronization

/// 触发流水线的代际闸（阶段 4b 收口尾项）：档案变化时组合根重建引擎服务、年龄服务、结算编排器、动作服务、通知协调器与触发中枢
///（一「代」），旧的只是换掉引用——旧一代在飞的流水线（后台刷新结算到一半、引擎重放到一半、首次回填）照样往下跑，新一代又立刻开始
///（档案变了，新引擎的第一次运行就是 `profileChanged` 全量重放）。两个 `EngineService` 实例于是交错写 `engineRun` 事件、快照与
/// 状态行（`_checkpoint.<i>`、`_calibrationMemo`），两个编排器交错写结算。这些实例各自的串行（编排器的在飞合并、引擎的运行队列、
/// 动作服务与通知协调器的队列）都只管得到自己。
///
/// 这个闸由组合根**只建一次**、交给每一代触发中枢；中枢里凡是会碰引擎或结算的入口（前台、解锁、睡眠观察者的结算、后台刷新、首次回填）
/// 都先拿通行证再跑：
/// - **同一代并发放行**：代内的并发本来就由上面那几层串行与合并管着（解锁即回前台两个触发拿同一次结算），闸不改变它们。
/// - **代与代不重叠**：新一代的第一段流水线等更早各代的通行证全部交还才开始；通行证要等它**持有**的在飞工作（`PipelinePass.hold`：
///   BG 限时后仍在跑的结算与回填、限时后仍在跑的动作一步）也结束才算交还。
/// - **签发即取代**：新一代一签发（中枢构造时 `issueGeneration()`），更早的代就不再开始新的流水线（`enter` 返回 nil，入口什么也不做）；
///   已在跑的照常跑完。
/// - **不会永远等**：旧一代挂住（HealthKit 或网络请求不返回）时，新一代最多等 `handoverTimeout`，到时记一条 notice、不再等那些旧代
///   （之后的进入也不再等它们）——退回重建之前的行为，而不是让新一代永远不结算。
///
/// 放在 AppCore 是为了能单测；组合根（app target）只持有一个实例。
public actor PipelineGate {
    /// 一个在等交接的进入。
    private struct Waiter {
        let generation: UInt64
        let continuation: CheckedContinuation<Bool, Never>
        let timer: Task<Void, Never>
    }

    private let handoverTimeout: TimeInterval
    /// 最近签发的代（签发即生效，见类型注释「签发即取代」）。中枢构造时在调用方的线程上同步签发，所以不走 actor。
    private let latest = Mutex<UInt64>(0)
    /// 在飞的通行证数，按代。
    private var active: [UInt64: Int] = [:]
    /// 交接超时后不再等的代的上界：小于它的代的在飞通行证不挡进入。
    private var abandonedBelow: UInt64 = 0
    private var waiters: [UInt64: Waiter] = [:]
    private var nextWaiterID: UInt64 = 0
    /// 交接计数（诊断包，阶段 5 C 线）：进程内、自启动起算。
    private var counters = PipelineGateStatistics()
    private let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "pipeline-gate")

    /// - `handoverTimeout`：新一代最多等旧一代多久（秒，默认 `AppCoreConstants.Pipeline.handoverTimeout`）；测试可缩短。
    public init(handoverTimeout: TimeInterval = AppCoreConstants.Pipeline.handoverTimeout) {
        self.handoverTimeout = handoverTimeout
    }

    /// 签发新的一代（严格递增，从 1 起）。签发之后更早的代不再被放行。
    public nonisolated func issueGeneration() -> UInt64 {
        latest.withLock { value in
            value += 1
            return value
        }
    }

    /// 拿一张通行证：`generation` 已被更新的代取代 → nil（调用方不跑）；更早的代还有在飞的通行证 → 等它们交还（最多 `handoverTimeout`）；
    /// 否则立即放行。同一代的并发进入互不等待。
    func enter(generation: UInt64) async -> PipelinePass? {
        wakeWaiters()
        guard generation >= latestIssued else {
            counters.supersededEntries += 1
            return nil
        }
        guard isBlocked(generation) else {
            admit(generation)
            return PipelinePass(generation: generation)
        }
        counters.handoverWaits += 1
        let id = nextWaiterID
        nextWaiterID &+= 1
        let timeout = handoverTimeout
        let admitted = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            let timer = Task {
                try? await Task.sleep(for: .seconds(timeout))
                guard !Task.isCancelled else { return }
                self.handoverTimedOut(waiter: id)
            }
            waiters[id] = Waiter(generation: generation, continuation: continuation, timer: timer)
        }
        if !admitted { counters.supersededEntries += 1 }
        return admitted ? PipelinePass(generation: generation) : nil
    }

    /// 交接计数（诊断包）：签发过的代数、等交接、交接超时、被取代的进入。
    public func statistics() -> PipelineGateStatistics {
        var snapshot = counters
        snapshot.generationsIssued = latestIssued
        return snapshot
    }

    /// 交还通行证：它持有的在飞工作全部结束之后才算交还（见 `PipelinePass`），调用方不等这一步。
    nonisolated func release(_ pass: PipelinePass) {
        Task {
            await pass.drain()
            await self.leave(generation: pass.generation)
        }
    }

    // MARK: - 私有

    private var latestIssued: UInt64 {
        latest.withLock { $0 }
    }

    private func leave(generation: UInt64) {
        let remaining = (active[generation] ?? 0) - 1
        active[generation] = remaining > 0 ? remaining : nil
        wakeWaiters()
    }

    /// 等交接超时：不再等更早的代（记下上界），放行这一代的全部等待者。等待者自己已被取代时只把它拒掉。
    private func handoverTimedOut(waiter id: UInt64) {
        guard let waiter = waiters[id] else { return }
        if waiter.generation >= latestIssued, waiter.generation > abandonedBelow {
            abandonedBelow = waiter.generation
            counters.handoverTimeouts += 1
            logger.notice(
                "新一代（\(waiter.generation, privacy: .public)）等旧一代交还通行证超过 \(self.handoverTimeout, privacy: .public) 秒，不再等（旧一代可能挂住，之后可能与它重叠）"
            )
        }
        wakeWaiters()
    }

    /// 已被取代的等待者拒掉；不再被挡的放行（先记在飞，再恢复，计数与放行在同一段 actor 执行里完成）。
    private func wakeWaiters() {
        let latest = latestIssued
        for id in waiters.keys.sorted() {
            guard let waiter = waiters[id] else { continue }
            if waiter.generation < latest {
                waiters[id] = nil
                waiter.timer.cancel()
                waiter.continuation.resume(returning: false)
            } else if !isBlocked(waiter.generation) {
                waiters[id] = nil
                waiter.timer.cancel()
                admit(waiter.generation)
                waiter.continuation.resume(returning: true)
            }
        }
    }

    /// 更早、且还在等的范围内（≥ `abandonedBelow`）的代有在飞的通行证。
    private func isBlocked(_ generation: UInt64) -> Bool {
        active.contains { $0.key < generation && $0.key >= abandonedBelow }
    }

    private func admit(_ generation: UInt64) {
        active[generation, default: 0] += 1
    }
}
