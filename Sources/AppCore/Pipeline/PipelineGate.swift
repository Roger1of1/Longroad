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
///
/// **准入**（阶段 5 B 线，R-P5-B5、B12）：组合根装一个准入判定（`installAdmission`：权益放行、且没有数据删除在进行），每次进入先问它；
/// 拒绝时不发通行证（`admit` 返回 `.paused`），与「被取代」一样入口什么也不做。拿到通行证（记进在飞）之后再问一次（判定本身会挂起，
/// 挂起时可能锁了或开始删除——见 `admit`）。**排空**（`drain`）：数据删除先让准入拒绝，再等全部在飞的通行证交还（含通行证持有的
/// 限时任务），有上限。中枢里会写库的入口都拿通行证（含只刷场景的观察者，阶段 5 收口闸），排空因此等得到每一个。
/// `admits(generation:)` 只答「此刻放不放行」、不拿通行证（入口在做昂贵的前置检查之前先问一声）。没装准入 = 恒放行。
///
/// **本机维护**（`performLocalMaintenance`，阶段 5 收尾，裁定 R-P5-B15）：备份与 journal 导入写库、写 App Group、整段重放引擎，
/// 是本人在设置页的本机操作、从不调 WHOOP。它拿一张**独占**的维护通行证：
/// - **与流水线串行**（不分代）：登记之后不再发任何通行证（进入答 `.maintenance`，等交接的进入就地拒绝），先等全部在飞的通行证
///   （每一代、含它们持有的限时任务）交还——上限 `handoverTimeout` (or the caller's shorter limit, `waitingAtMost`)，到时不等、
///   拒绝维护（`pipelinesBusy`），绝不与它们重叠——再跑；
///   维护之间先来先办。
/// - **只认删除、不认权益**：维护有自己的准入（`installLocalMaintenanceAdmission`，组合根只装「没有删除在做」）；锁定时照做
///  （锁定只停呈现与 WHOOP，本机的导入与重放不产出呈现，解锁时引擎状态已经对了）。墓碑在就拒绝（`erasurePending`）；登记之后、
///   开跑之前再问一次（等排空时可能开始了删除）。
/// - **删除的排空等得到它**：维护登记着就不算排空（`drain`），删除在导入写完之后才删。
/// 维护之间与维护期间，代的签发照常（导入写回档案项时组合根重建一代）：维护结束时更早的代一张在飞的通行证都没有，新一代直接开始。
public actor PipelineGate {
    /// 一个在等交接的进入。
    private struct Waiter {
        let generation: UInt64
        let continuation: CheckedContinuation<HandoverOutcome, Never>
        let timer: Task<Void, Never>
    }

    /// 等交接的进入醒来时的结局。
    private enum HandoverOutcome {
        case admitted
        case superseded
        /// 等的时候登记了本机维护：不跑。
        case maintenance
    }

    /// `takePass` 的结局（代际部分与维护）。
    private enum TakeOutcome {
        case pass(PipelinePass)
        case superseded
        case maintenance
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
    /// 准入判定（见类型注释「准入」）；nil = 恒放行。组合根在构造时装，不走 actor。
    private let admission = Mutex<(@Sendable () async -> Bool)?>(nil)
    /// 在等排空的（`drain`）。
    private var drainWaiters: [UInt64: (continuation: CheckedContinuation<Bool, Never>, timer: Task<Void, Never>)] = [:]
    /// 本机维护的准入（类型注释「本机维护」）；nil = 恒放行。**同步**判定：与维护的登记、开跑在同一段 actor 执行里，中间没有挂起点。
    private let maintenanceAdmission = Mutex<(@Sendable () -> Bool)?>(nil)
    /// The system's background-task assertions, one per pass (D9, `PipelineAssertionProviding`); nil = none (tests, previews).
    /// Installed by the composition root at construction, not through the actor.
    private let assertions = Mutex<(any PipelineAssertionProviding)?>(nil)
    /// 有本机维护登记着（在等在飞的通行证交还，或正在跑）：登记着就不发通行证，排空也不算排完。
    private var maintenanceHeld = false
    /// 排队等前一个维护结束的维护，先来先办（执行权直接交给队首，`maintenanceHeld` 保持 true）。
    private var maintenanceQueue: [CheckedContinuation<Void, Never>] = []
    /// 登记着的维护在等在飞的通行证交还（有上限）。
    private var maintenanceDrain: (continuation: CheckedContinuation<Bool, Never>, timer: Task<Void, Never>)?
    /// 交接计数（诊断包，阶段 5 C 线）：进程内、自启动起算。
    private var counters = PipelineGateStatistics()
    private let logger = Logger(subsystem: "com.longroad.app", category: "pipeline-gate")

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

    /// 装准入判定（见类型注释「准入」）。组合根只装一次；再装覆盖。
    public nonisolated func installAdmission(_ check: @escaping @Sendable () async -> Bool) {
        admission.withLock { $0 = check }
    }

    /// 装本机维护的准入（类型注释「本机维护」；组合根装「没有删除在做」，**不含**权益）。只装一次；再装覆盖。
    public nonisolated func installLocalMaintenanceAdmission(_ check: @escaping @Sendable () -> Bool) {
        maintenanceAdmission.withLock { $0 = check }
    }

    /// Installs the background-task assertions (D9): from then on every pass admitted holds one from its admission to its release
    /// (`PipelineAssertionProviding`). The composition root installs it once; a later install replaces it for later passes.
    public nonisolated func installBackgroundAssertions(_ provider: any PipelineAssertionProviding) {
        assertions.withLock { $0 = provider }
    }

    /// 拿一张通行证：被取代或准入拒绝 → nil（调用方不跑）。见 `admit(generation:)`。
    func enter(generation: UInt64) async -> PipelinePass? {
        if case .pass(let pass) = await admit(generation: generation) { return pass }
        return nil
    }

    /// 准入拒绝 → `.paused`；`generation` 已被更新的代取代 → `.superseded`；更早的代还有在飞的通行证 → 等它们交还
    ///（最多 `handoverTimeout`）；否则立即放行。同一代的并发进入互不等待。
    ///
    /// **拿到通行证（已记在飞）之后再问一次准入**，拒绝就当场交还（阶段 5 收口闸）。准入判定会挂起（生产的判定要跳到权益服务的 actor），
    /// 闸在等它时什么都不持有：第一次判定读到「放行」之后、回到闸上之前，删除可能已经写了墓碑并排空——那一刻没有在飞的通行证，排空
    /// 立刻报告排完，这次进入若照发通行证，流水线就在删除认定「已排空」之后开跑、删完再写回。先记在飞再问：第二次判定若在墓碑之前读，
    /// 墓碑之后的排空看得见这张通行证、会等它；若在之后读，它拒绝、通行证交还。等交接的进入同样靠这一次（等的时候可能锁了）。
    /// 第一次判定仍保留：拒绝时不必等交接，也不计交接。
    ///
    /// 本机维护登记着 → `.maintenance`（类型注释「本机维护」）。第二次判定挂起期间登记了维护，同样当场交还：维护在等在飞的通行证，
    /// 这张还没开跑的不该让它等。
    func admit(generation: UInt64) async -> PipelineAdmission {
        guard await admissionAllows() else { return .paused }
        let pass: PipelinePass
        switch await takePass(generation: generation) {
        case .pass(let taken): pass = taken
        case .superseded: return .superseded
        case .maintenance: return .maintenance
        }
        if await !admissionAllows() {
            // 判定之后准入变了（锁定、开始删数据）：通行证当场交还，不跑。
            pass.endAssertion()
            leave(generation: generation)
            return .paused
        }
        if maintenanceHeld {
            pass.endAssertion()
            leave(generation: generation)
            return .maintenance
        }
        return .pass(pass)
    }

    /// 此刻放不放行（不拿通行证）：本代没被取代、没有本机维护登记着，且准入放行。入口在昂贵的前置检查之前先问一声；真正跑之前仍要 `admit`。
    func admits(generation: UInt64) async -> Bool {
        guard generation >= latestIssued, !maintenanceHeld else { return false }
        return await admissionAllows()
    }

    /// 在当前这一代里跑一段不属于任何触发中枢的流水线（组合根里没有中枢时的首次回填）：与中枢的进入同一套准入、交接与排空。
    /// 准入拒绝、被取代或本机维护登记着时不跑，返回 nil。
    public func perform<Value: Sendable>(_ body: @Sendable () async -> Value) async -> Value? {
        guard case .pass(let pass) = await admit(generation: latestIssued) else { return nil }
        let value = await body()
        release(pass)
        return value
    }

    /// 本机维护（类型注释「本机维护」，裁定 R-P5-B15）：独占地跑 `body`——与每一代的流水线串行、删除的排空等它、墓碑在时拒绝，
    /// 权益锁定不拦。拒绝时 `body` 一步也不跑，抛 `PipelineMaintenanceRefusal`；`body` 抛的错照原样抛出（维护通行证照样交还）。
    ///
    /// 顺序：问维护准入 → 登记（排在前一个维护之后）→ 拒掉等交接的进入 → 再问一次准入 → 等在飞的通行证交还（上限 `handoverTimeout`）
    /// → 再问一次准入 → 跑 → 交还。三次准入判定都是同步的、与登记在同一段 actor 执行里：判定之后不会有删除在它和开跑之间插进来而不被看见——
    /// 删除写墓碑在开跑之前，最后那一次看得见；在开跑之后，删除的排空等这次维护做完。
    ///
    /// `waitingAtMost`: how long to wait for the passes in flight, nil = `handoverTimeout` (31 October 2026: the time-zone swap
    /// waits less, `AppCoreConstants.Pipeline.timeZoneSwapWait`, because every entry is refused as `.maintenance` while it
    /// waits); 0 = only when none is in flight. Past it, `pipelinesBusy` as above.
    public func performLocalMaintenance<Value: Sendable>(
        waitingAtMost wait: TimeInterval? = nil, _ body: @Sendable () async throws -> Value
    ) async throws -> Value {
        guard maintenanceAllowed() else { throw PipelineMaintenanceRefusal.erasurePending }
        await acquireMaintenance()
        wakeWaiters()
        guard maintenanceAllowed() else {
            releaseMaintenance()
            throw PipelineMaintenanceRefusal.erasurePending
        }
        let limit = wait ?? handoverTimeout
        guard await drainForMaintenance(timeout: limit) else {
            releaseMaintenance()
            logger.notice("在飞的流水线 \(limit, privacy: .public) 秒内没交还，本机维护不与它们重叠、这次不做")
            throw PipelineMaintenanceRefusal.pipelinesBusy
        }
        guard maintenanceAllowed() else {
            releaseMaintenance()
            throw PipelineMaintenanceRefusal.erasurePending
        }
        do {
            let value = try await body()
            releaseMaintenance()
            return value
        } catch {
            releaseMaintenance()
            throw error
        }
    }

    /// 等全部在飞的通行证交还（含它们持有的限时任务）与登记着的本机维护结束；`timeout` 秒内排空返回 true，否则 false（不再等，
    /// 调用方自己决定怎么补）。调用方先让准入拒绝（本机维护的准入也随墓碑拒绝），排空之后才不会有新的进来。
    public func drain(timeout: TimeInterval) async -> Bool {
        guard !isIdle else { return true }
        let id = nextWaiterID
        nextWaiterID &+= 1
        return await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            let timer = Task {
                try? await Task.sleep(for: .seconds(timeout))
                guard !Task.isCancelled else { return }
                self.drainTimedOut(id)
            }
            drainWaiters[id] = (continuation, timer)
        }
    }

    private func admissionAllows() async -> Bool {
        guard let check = admission.withLock({ $0 }) else { return true }
        return await check()
    }

    private func maintenanceAllowed() -> Bool {
        guard let check = maintenanceAdmission.withLock({ $0 }) else { return true }
        return check()
    }

    /// 代际部分（R-A27）与本机维护：被取代 → `.superseded`；维护登记着 → `.maintenance`；要等交接就等，醒来被取代或维护登记了照样不放行。
    private func takePass(generation: UInt64) async -> TakeOutcome {
        wakeWaiters()
        guard generation >= latestIssued else {
            counters.supersededEntries += 1
            return .superseded
        }
        guard !maintenanceHeld else { return .maintenance }
        guard isBlocked(generation) else {
            recordActive(generation)
            return .pass(makePass(generation: generation))
        }
        counters.handoverWaits += 1
        let id = nextWaiterID
        nextWaiterID &+= 1
        let timeout = handoverTimeout
        let outcome = await withCheckedContinuation { (continuation: CheckedContinuation<HandoverOutcome, Never>) in
            let timer = Task {
                try? await Task.sleep(for: .seconds(timeout))
                guard !Task.isCancelled else { return }
                self.handoverTimedOut(waiter: id)
            }
            waiters[id] = Waiter(generation: generation, continuation: continuation, timer: timer)
        }
        switch outcome {
        case .admitted:
            return .pass(makePass(generation: generation))
        case .superseded:
            counters.supersededEntries += 1
            return .superseded
        case .maintenance:
            return .maintenance
        }
    }

    /// 交接计数（诊断包）：签发过的代数、等交接、交接超时、被取代的进入。
    public func statistics() -> PipelineGateStatistics {
        var snapshot = counters
        snapshot.generationsIssued = latestIssued
        return snapshot
    }

    /// 交还通行证：它持有的在飞工作全部结束之后才算交还（见 `PipelinePass`），调用方不等这一步。The pass's background-task
    /// assertion (D9) ends there too, after the work it holds.
    nonisolated func release(_ pass: PipelinePass) {
        Task {
            await pass.drain()
            pass.endAssertion()
            await self.leave(generation: pass.generation)
        }
    }

    // MARK: - 私有

    private var latestIssued: UInt64 {
        latest.withLock { $0 }
    }

    /// 没有在飞的通行证、也没有本机维护登记着（排空的判据）。
    private var isIdle: Bool {
        active.isEmpty && !maintenanceHeld
    }

    private func leave(generation: UInt64) {
        let remaining = (active[generation] ?? 0) - 1
        active[generation] = remaining > 0 ? remaining : nil
        wakeWaiters()
        if active.isEmpty, let drain = maintenanceDrain {
            maintenanceDrain = nil
            drain.timer.cancel()
            drain.continuation.resume(returning: true)
        }
        resumeDrainWaitersIfIdle()
    }

    private func resumeDrainWaitersIfIdle() {
        guard isIdle else { return }
        for (_, waiter) in drainWaiters {
            waiter.timer.cancel()
            waiter.continuation.resume(returning: true)
        }
        drainWaiters.removeAll()
    }

    /// 排空超时：这一个等待者按没排空返回。
    private func drainTimedOut(_ id: UInt64) {
        drainWaiters.removeValue(forKey: id)?.continuation.resume(returning: false)
    }

    // MARK: - 私有：本机维护

    /// 登记一次维护；已有维护登记着就排队，前一个交还时把执行权直接交过来。
    private func acquireMaintenance() async {
        guard maintenanceHeld else {
            maintenanceHeld = true
            return
        }
        await withCheckedContinuation { maintenanceQueue.append($0) }
    }

    /// 交还维护：有排队的交给队首（`maintenanceHeld` 保持 true）；否则放开，此刻空闲就放行等排空的删除。
    private func releaseMaintenance() {
        guard maintenanceQueue.isEmpty else {
            maintenanceQueue.removeFirst().resume()
            return
        }
        maintenanceHeld = false
        resumeDrainWaitersIfIdle()
    }

    /// 等全部在飞的通行证交还（每一代，含持有的限时任务；维护登记着，不会有新的），上限 `timeout`（≤ 0：不等）。
    private func drainForMaintenance(timeout: TimeInterval) async -> Bool {
        guard !active.isEmpty else { return true }
        guard timeout > 0 else { return false }
        return await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            let timer = Task {
                try? await Task.sleep(for: .seconds(timeout))
                guard !Task.isCancelled else { return }
                self.maintenanceDrainTimedOut()
            }
            maintenanceDrain = (continuation, timer)
        }
    }

    private func maintenanceDrainTimedOut() {
        guard let drain = maintenanceDrain else { return }
        maintenanceDrain = nil
        drain.continuation.resume(returning: false)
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

    /// 已被取代的等待者拒掉；本机维护登记着就全部拒掉（不跑）；不再被挡的放行（先记在飞，再恢复，计数与放行在同一段 actor 执行里完成）。
    private func wakeWaiters() {
        let latest = latestIssued
        for id in waiters.keys.sorted() {
            guard let waiter = waiters[id] else { continue }
            if waiter.generation < latest {
                waiters[id] = nil
                waiter.timer.cancel()
                waiter.continuation.resume(returning: .superseded)
            } else if maintenanceHeld {
                waiters[id] = nil
                waiter.timer.cancel()
                waiter.continuation.resume(returning: .maintenance)
            } else if !isBlocked(waiter.generation) {
                waiters[id] = nil
                waiter.timer.cancel()
                recordActive(waiter.generation)
                waiter.continuation.resume(returning: .admitted)
            }
        }
    }

    /// 更早、且还在等的范围内（≥ `abandonedBelow`）的代有在飞的通行证。
    private func isBlocked(_ generation: UInt64) -> Bool {
        active.contains { $0.key < generation && $0.key >= abandonedBelow }
    }

    private func recordActive(_ generation: UInt64) {
        active[generation, default: 0] += 1
    }

    /// A pass of `generation`, recorded in flight already, with its background-task assertion (D9) when a provider is installed.
    private func makePass(generation: UInt64) -> PipelinePass {
        let provider = assertions.withLock { $0 }
        return PipelinePass(generation: generation, assertion: provider?.beginAssertion(named: "Longroad pipeline pass"))
    }
}
