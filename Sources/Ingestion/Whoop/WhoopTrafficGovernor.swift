import Foundation
import os
import Synchronization
import WhoopClient

/// WHOOP 请求的交通管制（阶段 5 C 线）：退避闸、轮询记号与诊断计数，日常结算、追赶、锻炼与首次回填共用一份（限额是整个 app 共用的，
/// 一处被限流，别处也不该接着打）。
///
/// - **闸**：429 → 关到 `WhoopBackoff.gateDelay(n, 服务端等待)` 之后；日常主路径的 5xx 原地重试仍失败 → 同样关（服务端等待 nil）；
///   成功响应里 `X-RateLimit-Remaining == 0` → 提前关到 `X-RateLimit-Reset` 之后（加抖动，`observe`）。闸内调用方一个请求都不发
///  （`gateRemaining()`）。任何一次成功清零连续失败次数；闸不因成功提前打开（成功只可能发生在闸开之后）。
/// - **轮询记号**：日常结算真的去拉 WHOOP 时记一次（`notePoll`），`WhoopPollPolicy` 的间隔从它算。
/// - **计数**：429、5xx、原地重试、提前闭闸、闸内跳过、节制跳过、收到过 429 的日子——诊断包读 `snapshot()`。
///
/// 每次变动都写回 `store`（App Group UserDefaults：BG 唤醒是新进程）。同步接口、`Mutex` 保护：`WhoopAPI` 在自己的并发上下文里同步
/// 调 `observe`，编排器与回填（两个 actor）同步调其余方法。`sleeper` 只给原地重试的等待用，测试注入不真睡的实现。
public final class WhoopTrafficGovernor: WhoopResponseObserving, Sendable {
    /// 抖动与退避（确定性，按安装）。
    public let backoff: WhoopBackoff
    private let store: any WhoopTrafficStoring
    private let now: @Sendable () -> Date
    /// The local day of a 429 (`rateLimitedDays`); swapped when the device's time zone changes (`adopt(calendar:)`).
    private let calendar: Mutex<Calendar>
    private let sleeper: @Sendable (TimeInterval) async throws -> Void
    private let state: Mutex<WhoopTrafficState>
    private let logger = Logger(subsystem: "com.longroad.app", category: "whoop-traffic")

    /// - `installSeed`：本装机的引擎种子（`EngineSeed`），派生抖动的安装盐（裁定 R-P5-C5）。
    /// - `sleeper`：原地重试前的等待；默认 `Task.sleep`（可被取消：BG 超时取消结算时一并停下）。
    public init(
        store: any WhoopTrafficStoring, installSeed: UInt64, now: @escaping @Sendable () -> Date, calendar: Calendar,
        sleeper: @escaping @Sendable (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }
    ) {
        self.store = store
        backoff = WhoopBackoff(installSeed: installSeed)
        self.now = now
        self.calendar = Mutex(calendar)
        self.sleeper = sleeper
        state = Mutex(store.load() ?? WhoopTrafficState())
    }

    /// The device's time zone changed (30 October 2026, composition root `adoptCalendar`): a 429 from now on counts on the local day
    /// of `calendar`. Days already recorded keep their keys.
    public func adopt(calendar: Calendar) {
        self.calendar.withLock { $0 = calendar }
    }

    /// 当前状态（诊断包、测试）。
    public func snapshot() -> WhoopTrafficState {
        state.withLock { $0 }
    }

    /// 闸还要关多久（秒，> 0）；开着为 nil。截止离此刻超过闸可能关的最长时长（设备时钟拨回过）时先重锚并写回（见 `reanchor`）。
    public func gateRemaining() -> TimeInterval? {
        let at = now()
        return state.withLock { current in
            if Self.reanchor(&current, at: at) { store.save(current) }
            guard let until = current.gateUntil else { return nil }
            let remaining = until.timeIntervalSince(at)
            return remaining > 0 ? remaining : nil
        }
    }

    /// 上一次日常结算真的去拉 WHOOP 的时刻。
    public var lastPollAt: Date? {
        state.withLock { $0.lastPollAt }
    }

    /// 上一次拉 WHOOP 锻炼的时刻（`WhoopPollPolicy.workoutsSpacing`）。
    public var lastWorkoutsAt: Date? {
        state.withLock { $0.lastWorkoutsAt }
    }

    /// 日常结算这一次要拉 WHOOP 锻炼了。
    public func noteWorkoutsFetched() {
        let at = now()
        mutate { $0.lastWorkoutsAt = at }
    }

    /// 日常结算这一次要去拉 WHOOP 了。
    public func notePoll() {
        let at = now()
        mutate { $0.lastPollAt = at }
    }

    /// 闸内跳过了一批请求（一次结算或一次回填）。
    public func noteSkippedWhileGated() {
        mutate { $0.skippedWhileGated += 1 }
    }

    /// 轮询节制跳过了一次结算触发。
    public func noteSkippedByPolicy() {
        mutate { $0.skippedByPollPolicy += 1 }
    }

    /// 一个请求成功：连续失败清零（本来就是 0 时不写）。
    public func noteSuccess() {
        state.withLock { current in
            guard current.consecutiveFailures != 0 else { return }
            current.consecutiveFailures = 0
            store.save(current)
        }
    }

    /// 一次 429：关闸，返回闸关多久（≥ 服务端要求的等待）。
    @discardableResult
    public func noteRateLimited(serverWait: TimeInterval) -> TimeInterval {
        let at = now()
        let day = WhoopRequestBudget.dayKey(for: at, calendar: calendar.withLock { $0 })
        let delay = mutate { current -> TimeInterval in
            current.rateLimitedResponses += 1
            if current.rateLimitedDays.last != day {
                current.rateLimitedDays = Array((current.rateLimitedDays + [day]).suffix(WhoopTrafficState.rateLimitedDayLimit))
            }
            return Self.closeGate(&current, reason: .rateLimited, serverWait: serverWait, at: at, backoff: backoff)
        }
        logger.notice("WHOOP 429：闸关 \(Int(delay.rounded()), privacy: .public) 秒（服务端要求 \(Int(serverWait.rounded()), privacy: .public) 秒）")
        return delay
    }

    /// 一次 5xx（原地重试之后仍失败）：关闸，返回闸关多久。
    @discardableResult
    public func noteServerError() -> TimeInterval {
        let at = now()
        let delay = mutate { current -> TimeInterval in
            current.serverErrorResponses += 1
            return Self.closeGate(&current, reason: .serverError, serverWait: nil, at: at, backoff: backoff)
        }
        logger.notice("WHOOP 5xx：闸关 \(Int(delay.rounded()), privacy: .public) 秒")
        return delay
    }

    /// 日常主路径的一次原地重试（计数）。
    public func noteInlineRetry() {
        mutate { $0.inlineRetries += 1 }
    }

    /// 原地重试前等 `seconds` 秒。
    public func pause(for seconds: TimeInterval) async throws {
        try await sleeper(seconds)
    }

    /// 删除全部数据之后（阶段 5 收口闸，R-P5-B11）：内存里的状态回到初值——否则下一次变动把删除之前的轮询时刻、锻炼时刻、429 的日子
    /// 与计数整份写回已清空的 App Group，删除之前的轮询记号还让重连后的第一次结算按「刚拉过」跳过。唯一留下的是**此刻还关着的闸**
    ///（截止、原因、连续失败次数）：它是 WHOOP 对整个 app 的要求（限额全 app 共用），不是本人的数据，删除不让它作废。只改内存、不写
    /// `store`（调用方正要清掉整个域；下一次真的变动时连同闸一起写回）。
    public func forgetAfterErasure() {
        let at = now()
        state.withLock { current in
            var fresh = WhoopTrafficState()
            if let until = current.gateUntil, until > at {
                fresh.gateUntil = until
                fresh.gateReason = current.gateReason
                fresh.consecutiveFailures = current.consecutiveFailures
            }
            current = fresh
        }
    }

    // MARK: - WhoopResponseObserving

    /// 记下限流头；成功的响应里 `Remaining == 0` 时提前关闸到 `Reset` 之后（加抖动；Reset 缺失按分钟窗口 60 s）。
    public func observe(status: Int, rateLimit: RateLimitHeaders) {
        let at = now()
        mutate { current in
            if let remaining = rateLimit.remaining { current.lastRemaining = remaining }
            if let limit = rateLimit.limit { current.limitPolicy = limit }
            Self.reanchor(&current, at: at)
            guard (200..<300).contains(status), rateLimit.remaining == 0 else { return }
            let reset = min(RateLimitHeaders.maximumWait, max(RateLimitHeaders.minimumWait, rateLimit.reset ?? RateLimitHeaders.fallbackWait))
            let until = at.addingTimeInterval(reset + backoff.proactiveJitter(reset: reset))
            current.gateUntil = max(current.gateUntil ?? until, until)
            current.gateReason = .quotaExhausted
            current.proactiveGates += 1
        }
    }

    // MARK: - 私有

    /// 连续失败加一、按退避关闸（闸已关得更久就留着更久的），返回从 `at` 起算闸还关多久。
    private static func closeGate(
        _ current: inout WhoopTrafficState, reason: WhoopTrafficState.GateReason, serverWait: TimeInterval?, at: Date,
        backoff: WhoopBackoff
    ) -> TimeInterval {
        reanchor(&current, at: at)
        current.consecutiveFailures += 1
        let until = at.addingTimeInterval(backoff.gateDelay(consecutiveFailures: current.consecutiveFailures, serverWait: serverWait))
        if let existing = current.gateUntil, existing > until {
            return existing.timeIntervalSince(at)
        }
        current.gateUntil = until
        current.gateReason = reason
        return until.timeIntervalSince(at)
    }

    /// 设备时钟拨回过的底线（阶段 5 收口闸）：闸的截止是持久化的绝对时刻，而任何一次关闸都不超过 `WhoopBackoff.maximumGateClosure`
    ///（服务端等待上限 + 抖动上限）。截止离 `at` 比这还远，只能是关闸时的时钟比现在快——那时要求的等待按「此刻起再等满上限」算，
    /// 而不是等到拨回的那么多天之后（轮询记号的「时钟倒退当作隔了很久」同一个思路；闸宁可多等，不提前开）。返回是否改了。
    @discardableResult
    private static func reanchor(_ current: inout WhoopTrafficState, at: Date) -> Bool {
        let ceiling = at.addingTimeInterval(WhoopBackoff.maximumGateClosure)
        guard let until = current.gateUntil, until > ceiling else { return false }
        current.gateUntil = ceiling
        return true
    }

    /// 改状态并写回。
    @discardableResult
    private func mutate<Result>(_ body: (inout WhoopTrafficState) -> Result) -> Result {
        state.withLock { current in
            let result = body(&current)
            store.save(current)
            return result
        }
    }
}
