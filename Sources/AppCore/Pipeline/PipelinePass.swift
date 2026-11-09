import Synchronization

/// 代际闸（`PipelineGate`）发给一段流水线的通行证。流水线跑完时交还（`PipelineGate.release`），但闸要等通行证**持有**的任务
/// 也都结束才真正放行下一代：触发中枢里限时的几步（BG 的结算与回填、动作一步）超时后调用方不再等，工作却还在跑——
/// 它们照样写引擎状态、结算与事件，必须算在这一代里。
///
/// D9 (8 November 2026): the pass also carries the background-task assertion the gate began when it admitted it
/// (`PipelineAssertionProviding`), ended once when the pass is handed back (`endAssertion`).
final class PipelinePass: Sendable {
    /// 签发这张通行证的那一代（`PipelineGate.issueGeneration()`）。
    let generation: UInt64
    /// 持有的在飞工作（每项等一个任务结束）。
    private let held = Mutex<[@Sendable () async -> Void]>([])
    /// The system's assertion for this pass (D9); nil = none (no provider installed, or the system granted none) or ended.
    private let assertion: Mutex<(any PipelineAssertion)?>

    init(generation: UInt64, assertion: (any PipelineAssertion)? = nil) {
        self.generation = generation
        self.assertion = Mutex(assertion)
    }

    /// 让通行证持有 `task`：它结束之前这一代不算交还。
    func hold<Value: Sendable>(_ task: Task<Value, Never>) {
        held.withLock { $0.append { _ = await task.value } }
    }

    /// 等持有的任务全部结束（等的过程中新持有的也等：持有只会由还在跑的任务追加，它结束之前追加的都在表里）。
    func drain() async {
        while let next = held.withLock({ $0.popLast() }) {
            await next()
        }
    }

    /// Ends the pass's assertion, once (D9).
    func endAssertion() {
        let taken = assertion.withLock { value -> (any PipelineAssertion)? in
            defer { value = nil }
            return value
        }
        taken?.end()
    }
}
