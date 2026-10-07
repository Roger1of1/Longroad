import Foundation

/// 可拨的假时钟（阶段 6 Task 9 的场景屏模型测试）：模型注入的 `now` 读它；两种等待——`advancingSleep` 立即返回并把时钟拨过去
///（虚拟时间：等完就到点），`parkedSleep` 在测试结束前不醒（看「按时钟到点即不算」的判定，不让清理任务抢先）。
/// 锁保护：`now` 与等待是 `@Sendable` 闭包，可能不在主线程上读。
final class FakeClock: @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date

    init(_ start: Date) {
        current = start
    }

    var now: Date {
        lock.lock()
        defer { lock.unlock() }
        return current
    }

    func advance(by seconds: TimeInterval) {
        lock.lock()
        current = current.addingTimeInterval(seconds)
        lock.unlock()
    }

    /// 注入模型的 `now`。
    var nowFunction: @Sendable () -> Date {
        { [self] in now }
    }

    /// 虚拟时间的等待：立即返回，时钟拨过等待的长度。
    var advancingSleep: @Sendable (TimeInterval) async -> Void {
        { [self] seconds in advance(by: seconds) }
    }

    /// 测试结束前不醒的等待。
    static let parkedSleep: @Sendable (TimeInterval) async -> Void = { _ in
        try? await Task.sleep(for: .seconds(86_400))
    }
}
