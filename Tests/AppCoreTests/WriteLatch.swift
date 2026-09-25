import Synchronization

/// 一次性的挂起点：`arm()` 之后第一个经过 `pass()` 的调用停在那里，告诉测试「到了」（`waitUntilReached`），等测试 `release()` 才往下走。
/// 没上膛时 `pass()` 直接过。
final class WriteLatch: Sendable {
    private let armed = Mutex(false)
    private let reached: AsyncStream<Void>
    private let reachedContinuation: AsyncStream<Void>.Continuation
    private let released: AsyncStream<Void>
    private let releaseContinuation: AsyncStream<Void>.Continuation

    init() {
        (reached, reachedContinuation) = AsyncStream<Void>.makeStream()
        (released, releaseContinuation) = AsyncStream<Void>.makeStream()
    }

    func arm() {
        armed.withLock { $0 = true }
    }

    func pass() async {
        let stop = armed.withLock { value -> Bool in
            defer { value = false }
            return value
        }
        guard stop else { return }
        reachedContinuation.yield()
        for await _ in released { break }
    }

    func waitUntilReached() async {
        for await _ in reached { break }
    }

    func release() {
        releaseContinuation.yield()
    }
}
