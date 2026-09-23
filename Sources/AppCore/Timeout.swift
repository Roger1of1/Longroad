import Foundation
import Synchronization

/// 超时包裹（规格 11.4 触发 4「任务内网络超时 20 秒」）：`operation` 在 `seconds` 内完成给结果，否则返回 nil、取消它，**不等它结束**。
///
/// 不用任务组：`withTaskGroup` 在 body 返回后仍要等所有子任务结束，`cancelAll()` 只打取消标记；而生产的
/// `SettlementCoordinator.settle` 把工作放在非结构化的在飞任务里再 `await task.value`，取消传不进去——计时先到也得等整次结算
///（WHOOP 请求、追赶分页、引擎重放）跑完，20 秒上限形同虚设，BG 窗口到期、末尾的重新提交可能永远走不到。
/// 这里操作与计时各跑一个非结构化任务，先到者经一次性续体交回结果；输的一方被取消、不再等待。超时后在飞的结算继续在后台跑完
///（它本来就是编排器共享的在飞任务，跑完会清掉自己）。调用方所在任务被取消时同样立即返回 nil。
func withTimeout<T: Sendable>(
    seconds: TimeInterval, operation: @escaping @Sendable () async -> T
) async -> T? {
    let race = TimeoutRace<T>()
    return await withTaskCancellationHandler {
        await withCheckedContinuation { continuation in
            race.start(continuation: continuation, seconds: seconds, operation: operation)
        }
    } onCancel: {
        race.finish(with: nil)
    }
}

/// `withTimeout` 的一次性赛跑：续体只 resume 一次，先到的一方赢，另一方被取消。
private final class TimeoutRace<T: Sendable>: Sendable {
    private struct State {
        var continuation: CheckedContinuation<T?, Never>?
        var isFinished = false
        var work: Task<Void, Never>?
        var timer: Task<Void, Never>?
    }

    private let state = Mutex(State())

    func start(continuation: CheckedContinuation<T?, Never>, seconds: TimeInterval, operation: @escaping @Sendable () async -> T) {
        let finishedEarly = state.withLock { state -> Bool in
            if state.isFinished { return true }
            state.continuation = continuation
            return false
        }
        // 调用方在进来之前就被取消了。
        if finishedEarly {
            continuation.resume(returning: nil)
            return
        }
        let work = Task {
            let value = await operation()
            self.finish(with: value)
        }
        let timer = Task {
            try? await Task.sleep(for: .seconds(seconds))
            self.finish(with: nil)
        }
        let finishedMeanwhile = state.withLock { state -> Bool in
            state.work = work
            state.timer = timer
            return state.isFinished
        }
        if finishedMeanwhile {
            work.cancel()
            timer.cancel()
        }
    }

    func finish(with value: T?) {
        let taken = state.withLock { state -> (CheckedContinuation<T?, Never>?, Task<Void, Never>?, Task<Void, Never>?)? in
            guard !state.isFinished else { return nil }
            state.isFinished = true
            defer { state.continuation = nil }
            return (state.continuation, state.work, state.timer)
        }
        guard let (continuation, work, timer) = taken else { return }
        work?.cancel()
        timer?.cancel()
        continuation?.resume(returning: value)
    }
}
