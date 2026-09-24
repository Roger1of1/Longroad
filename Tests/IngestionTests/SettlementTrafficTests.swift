import Foundation
import Storage
import Testing
import VitalsCore
import WhoopClient
@testable import Ingestion

/// 阶段 5 C 线：429 / 503 序列经真实的 `WhoopAPI` + `WhoopAPIAdapter` + `SettlementCoordinator`（假 transport 只回状态码与头、
/// 空的周期页）。数的是 transport 真正收到的请求：闸内一个都不发、原地重试至多一次且不越过当日预算、`Retry-After` 被满足。
/// 串行：SwiftData 内存容器并发创建会段错误。
@Suite("WHOOP 限流与 5xx：结算编排器（假 transport）", .serialized)
struct SettlementTrafficTests {

    private let start = Date(timeIntervalSince1970: 1_790_000_000)

    private struct Rig {
        let coordinator: SettlementCoordinator
        let transport: WhoopTrafficFixtures.Transport
        let governor: WhoopTrafficGovernor
        let sleeper: WhoopTrafficFixtures.Sleeper
        let clock: WhoopTrafficFixtures.Clock
    }

    private func rig(
        _ script: [(Int, [String: String])], then fallback: (Int, [String: String]) = (200, [:]),
        budget: WhoopTrafficFixtures.BudgetStore = WhoopTrafficFixtures.BudgetStore(), governed: Bool = true
    ) throws -> Rig {
        let clock = WhoopTrafficFixtures.Clock(start)
        let sleeper = WhoopTrafficFixtures.Sleeper()
        let governor = WhoopTrafficFixtures.governor(clock: clock, sleeper: sleeper)
        let transport = WhoopTrafficFixtures.Transport(script, then: fallback)
        let api = WhoopAPI(tokenProvider: WhoopTrafficFixtures.Token(), transport: transport, observer: governed ? governor : nil)
        let coordinator = SettlementCoordinator(
            whoop: WhoopAPIAdapter(api: api), store: VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true)),
            health: FakeHealthSummary(), engine: FakeEngine(), age: nil, budgetStore: budget, backfill: nil,
            traffic: governed ? governor : nil, now: { clock.now }, calendar: WhoopTrafficFixtures.utc
        )
        return Rig(coordinator: coordinator, transport: transport, governor: governor, sleeper: sleeper, clock: clock)
    }

    private func requests(_ rig: Rig) async -> Int { await rig.transport.requests }

    private func budgetUsed(_ rig: Rig) async -> Int { await rig.coordinator.requestBudget(at: rig.clock.now).requests }

    @Test("503 → 原地重试一次（等 1–1.5 s，确定性抖动）→ 200：两个请求都计预算，连续失败清零、闸开着")
    func serverErrorThenSuccess() async throws {
        let rig = try rig([(503, [:])])
        #expect(await rig.coordinator.settle(trigger: .foreground) == .noData)
        #expect(await requests(rig) == 2)
        #expect(await budgetUsed(rig) == 2)
        #expect(rig.sleeper.recorded == [rig.governor.backoff.inlineDelay(retry: 1)])
        #expect(rig.sleeper.recorded.allSatisfy { $0 >= 1 && $0 < 1.5 })
        let state = rig.governor.snapshot()
        #expect(state.inlineRetries == 1 && state.consecutiveFailures == 0 && state.gateUntil == nil)
    }

    @Test("503、503：至多两个请求，按退避关闸；闸内再触发一个请求都不发（返回 .rateLimited 与剩余）；闸开后再失败，闸按指数翻倍")
    func serverErrorsCloseGateWithExponentialBackoff() async throws {
        let rig = try rig([(503, [:]), (503, [:]), (502, [:]), (504, [:])])
        #expect(await rig.coordinator.settle(trigger: .foreground) == .noData)
        #expect(await requests(rig) == 2)
        let first = try #require(rig.governor.gateRemaining())
        #expect(first >= 60 && first < 90)

        rig.clock.advance(30)
        let gated = await rig.coordinator.settle(trigger: .protectedDataAvailable)
        guard case .rateLimited(let remaining) = gated else {
            Issue.record("闸内应返回 .rateLimited，得到 \(gated)")
            return
        }
        #expect(abs(remaining - (first - 30)) < 1e-6)
        #expect(await requests(rig) == 2, "闸内零请求")

        rig.clock.advance(600)
        #expect(await rig.coordinator.settle(trigger: .foreground) == .noData)
        #expect(await requests(rig) == 4)
        let second = try #require(rig.governor.gateRemaining())
        #expect(second >= 120 && second < 180)
        #expect(rig.governor.snapshot().serverErrorResponses == 2)
        #expect(await budgetUsed(rig) == 4, "打到 WHOOP 的失败请求都计预算")
    }

    @Test("429 带 Retry-After 秒数：只发一个请求，闸关到 ≥ 120 s（确定性）；闸内零请求；闸开且过了轮询间隔后恢复")
    func retryAfterSecondsHonored() async throws {
        let rig = try rig([(429, ["Retry-After": "120", "X-RateLimit-Remaining": "0"])])
        let result = await rig.coordinator.settle(trigger: .foreground)
        let expected = rig.governor.backoff.gateDelay(consecutiveFailures: 1, serverWait: 120)
        guard case .rateLimited(let wait) = result else {
            Issue.record("应返回 .rateLimited，得到 \(result)")
            return
        }
        #expect(abs(wait - expected) < 1e-6 && wait >= 120)
        #expect(await requests(rig) == 1)

        rig.clock.advance(119)
        guard case .rateLimited = await rig.coordinator.settle(trigger: .healthKitSleepObserver) else {
            Issue.record("Retry-After 之内应仍被闸挡住")
            return
        }
        #expect(await requests(rig) == 1)

        rig.clock.advance(600)
        #expect(await rig.coordinator.settle(trigger: .foreground) == .noData)
        #expect(await requests(rig) == 2)
        let state = rig.governor.snapshot()
        #expect(state.rateLimitedResponses == 1 && state.consecutiveFailures == 0 && state.skippedWhileGated == 1)
    }

    @Test("429 带 Retry-After HTTP-date：按响应的 Date 头换算（10 分钟），闸至少关 600 s")
    func retryAfterHTTPDateHonored() async throws {
        let rig = try rig([(429, ["Retry-After": "Sun, 06 Nov 1994 08:59:37 GMT", "Date": "Sun, 06 Nov 1994 08:49:37 GMT"])])
        guard case .rateLimited(let wait) = await rig.coordinator.settle(trigger: .foreground) else {
            Issue.record("应返回 .rateLimited")
            return
        }
        #expect(wait >= 600 && wait < 900)
        rig.clock.advance(599)
        #expect(rig.governor.gateRemaining() != nil)
        #expect(await requests(rig) == 1)
    }

    @Test("原地重试不越过当日预算：已用 11 次时 503 不重试（第 12 次就是这一次），直接按退避关闸")
    func noRetryPastBudget() async throws {
        var used = WhoopRequestBudget(on: start, calendar: WhoopTrafficFixtures.utc)
        used.requests = 11
        let rig = try rig([(503, [:]), (200, [:])], budget: WhoopTrafficFixtures.BudgetStore(used))
        #expect(await rig.coordinator.settle(trigger: .foreground) == .noData)
        #expect(await requests(rig) == 1)
        #expect(rig.sleeper.recorded.isEmpty)
        #expect(await budgetUsed(rig) == 12)
        #expect(rig.governor.gateRemaining() != nil)
    }

    @Test("成功响应里 X-RateLimit-Remaining == 0：提前闭闸到 Reset 之后，下一个触发不发请求")
    func proactiveGateStopsNextRequest() async throws {
        let rig = try rig([(200, ["X-RateLimit-Remaining": "0", "X-RateLimit-Reset": "40"])])
        #expect(await rig.coordinator.settle(trigger: .foreground) == .noData)
        rig.clock.advance(20)
        guard case .rateLimited(let remaining) = await rig.coordinator.settle(trigger: .healthKitSleepObserver) else {
            Issue.record("提前闭闸后应返回 .rateLimited")
            return
        }
        #expect(remaining >= 20 && remaining < 40)
        #expect(await requests(rig) == 1)
    }

    @Test("没注入 governor（测试缺省、阶段 5 之前的组合）：不重试、不关闸，429 原样给服务端的等待；打到 WHOOP 的失败照样计预算")
    func ungovernedPathUnchanged() async throws {
        let rig = try rig([(503, [:]), (429, ["X-RateLimit-Reset": "42"])], governed: false)
        #expect(await rig.coordinator.settle(trigger: .foreground) == .noData)
        #expect(await requests(rig) == 1)
        #expect(await rig.coordinator.settle(trigger: .foreground) == .rateLimited(retryAfter: 42))
        #expect(await requests(rig) == 2)
        #expect(await budgetUsed(rig) == 2)
        #expect(rig.sleeper.recorded.isEmpty)
    }
}
