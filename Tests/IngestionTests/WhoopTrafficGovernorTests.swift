import Foundation
import Testing
import WhoopClient
@testable import Ingestion

/// 阶段 5 C 线：WHOOP 的退避闸（429 / 5xx / 提前闭闸）、持久化与诊断计数。
@Suite("WHOOP 退避闸")
struct WhoopTrafficGovernorTests {

    private let start = Date(timeIntervalSince1970: 1_790_000_000)

    /// 闸的时刻存成 `Date`，加减之后与直接算的秒数差在浮点舍入以内。
    private func close(_ lhs: TimeInterval?, _ rhs: TimeInterval) -> Bool {
        lhs.map { abs($0 - rhs) < 1e-6 } ?? false
    }

    @Test("429：闸关到 ≥ 服务端要求的等待（含退避与抖动），闸内 gateRemaining 递减，到点打开；连续失败累加、成功清零")
    func rateLimitGate() {
        let clock = WhoopTrafficFixtures.Clock(start)
        let governor = WhoopTrafficFixtures.governor(clock: clock)
        #expect(governor.gateRemaining() == nil)

        let first = governor.noteRateLimited(serverWait: 120)
        #expect(close(first, governor.backoff.gateDelay(consecutiveFailures: 1, serverWait: 120)))
        #expect(first >= 120 && first < 180)
        #expect(close(governor.gateRemaining(), first))
        clock.advance(100)
        #expect(close(governor.gateRemaining(), first - 100))
        clock.advance(first)
        #expect(governor.gateRemaining() == nil)

        // 第二次连续失败（5xx）：指数退避翻倍；成功一次清零。
        let second = governor.noteServerError()
        #expect(second >= 120 && second < 180)
        #expect(governor.snapshot().consecutiveFailures == 2)
        governor.noteSuccess()
        #expect(governor.snapshot().consecutiveFailures == 0)
        let state = governor.snapshot()
        #expect(state.rateLimitedResponses == 1 && state.serverErrorResponses == 1)
        #expect(state.gateReason == .serverError)
        #expect(state.rateLimitedDays == ["2026-09-21"])
    }

    @Test("闸已经关得更久时不缩短（日窗口的 429 之后又来一次分钟级的 5xx）")
    func gateNeverShrinks() {
        let clock = WhoopTrafficFixtures.Clock(start)
        let governor = WhoopTrafficFixtures.governor(clock: clock)
        let long = governor.noteRateLimited(serverWait: 7_200)
        clock.advance(60)
        let later = governor.noteServerError()
        #expect(close(later, long - 60))
        #expect(governor.snapshot().gateReason == .rateLimited)
    }

    @Test("成功响应里 X-RateLimit-Remaining == 0：提前闭闸到 Reset 之后（加抖动），不算失败；Remaining > 0 只记下；非 2xx 不提前闭闸")
    func proactiveGate() {
        let clock = WhoopTrafficFixtures.Clock(start)
        let governor = WhoopTrafficFixtures.governor(clock: clock)
        governor.observe(status: 200, rateLimit: RateLimitHeaders(headers: ["X-RateLimit-Remaining": "3", "X-RateLimit-Limit": "100;window=60"]))
        #expect(governor.gateRemaining() == nil)
        #expect(governor.snapshot().lastRemaining == 3 && governor.snapshot().limitPolicy == "100;window=60")
        governor.observe(status: 429, rateLimit: RateLimitHeaders(headers: ["X-RateLimit-Remaining": "0", "X-RateLimit-Reset": "30"]))
        #expect(governor.gateRemaining() == nil, "429 走错误路径（noteRateLimited），观察不重复关闸")

        governor.observe(status: 200, rateLimit: RateLimitHeaders(headers: ["X-RateLimit-Remaining": "0", "X-RateLimit-Reset": "30"]))
        let remaining = governor.gateRemaining() ?? 0
        #expect(remaining >= 30 && remaining < 45)
        let state = governor.snapshot()
        #expect(state.gateReason == .quotaExhausted && state.proactiveGates == 1 && state.consecutiveFailures == 0)
    }

    @Test("持久化：新进程（新实例、同一份存储）看得到闸与计数；BG 唤醒不会把刚被限流的闸忘掉")
    func persistsAcrossInstances() {
        let clock = WhoopTrafficFixtures.Clock(start)
        let store = WhoopTrafficFixtures.MemoryStore()
        let first = WhoopTrafficFixtures.governor(clock: clock, store: store)
        let delay = first.noteRateLimited(serverWait: 60)
        first.noteInlineRetry()
        first.notePoll()
        clock.advance(10)
        let second = WhoopTrafficFixtures.governor(clock: clock, store: store)
        #expect(close(second.gateRemaining(), delay - 10))
        #expect(second.snapshot().inlineRetries == 1)
        #expect(second.lastPollAt == start)
    }

    @Test("状态 JSON 缺键按初值（以后加字段旧 JSON 照样解得开）；UserDefaults 存取往返")
    func stateCodable() throws {
        let decoded = try JSONDecoder().decode(WhoopTrafficState.self, from: Data(#"{"consecutiveFailures":3}"#.utf8))
        #expect(decoded.consecutiveFailures == 3 && decoded.rateLimitedResponses == 0 && decoded.gateUntil == nil)
        let suite = "WhoopTrafficGovernorTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UserDefaultsWhoopTrafficStore(defaults: defaults)
        #expect(store.load() == nil)
        var state = WhoopTrafficState()
        state.gateUntil = start
        state.rateLimitedDays = ["2026-09-21"]
        store.save(state)
        #expect(store.load() == state)
        #expect(UserDefaultsWhoopTrafficStore.defaultsKey == "whoop.traffic")
    }
}
