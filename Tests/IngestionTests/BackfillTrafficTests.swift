import Foundation
import Storage
import Testing
import VitalsCore
@testable import Ingestion

/// 阶段 5 C 线：首次回填与日常结算共用一个退避闸（WHOOP 限额是整个 app 共用的）。回填不原地重试：暂停之后的下一个触发就是重试，
/// 停在页边界上、游标不丢；429 与 5xx 都计入 `requestsUsed`，20 页上限只数成功的页。串行：SwiftData 内存容器并发创建会段错误。
@Suite("首次回填：退避闸（阶段 5 C 线）", .serialized)
struct BackfillTrafficTests {

    private let now = BackfillServiceTests.now

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    @Test("闸关着（日常结算刚被限流）：回填一页都不拉，暂停到闸开；闸开后从头接着拉完")
    func gateClosedPausesBackfill() async throws {
        let clock = WhoopTrafficFixtures.Clock(now)
        let governor = WhoopTrafficFixtures.governor(clock: clock)
        let wait = governor.noteRateLimited(serverWait: 120)
        let whoop = FakeBackfillWhoop(.days(0..<100))
        let service = BackfillService(
            whoop: whoop, store: try makeStore(), health: FakeBackfillHealth(), now: { clock.now }, traffic: governor
        )
        guard case .inProgress(let paused) = await service.run(engine: FakeEngine()) else {
            Issue.record("闸关着应停在进行中")
            return
        }
        #expect(await whoop.calls(for: .sleeps).isEmpty)
        #expect(paused.issue == .whoopRateLimited)
        #expect(abs((paused.pausedUntil?.timeIntervalSince(now) ?? 0) - wait) < 1e-6)
        #expect(paused.requestsUsed == 0)

        clock.advance(wait + 1)
        guard case .completed(let event) = await service.run(engine: FakeEngine()) else {
            Issue.record("闸开后应一次拉完")
            return
        }
        #expect(event.requestsUsed == 14)
        #expect(governor.snapshot().skippedWhileGated == 1)
    }

    /// 阶段 5 收口闸：回填进度行里的 `pausedUntil` 与闸的截止一样是持久化的绝对时刻。时钟拨快时被限流、之后拨回，暂停不能跟着拨回的
    /// 天数一起拉长（解锁补齐 R-P5-B7 与首次回填都挂在这里，未完成时还挡着日常追赶）。
    @Test("时钟拨回：回填的暂停至多再等闸可能关的最长时长，之后接着拉")
    func pauseSurvivesClockRollback() async throws {
        let clock = WhoopTrafficFixtures.Clock(now.addingTimeInterval(30 * 86_400))
        let governor = WhoopTrafficFixtures.governor(clock: clock)
        let whoop = FakeBackfillWhoop(.days(0..<100))
        await whoop.fail(.sleeps, onCall: 1, with: .rateLimited(resetAfter: 300))
        let service = BackfillService(
            whoop: whoop, store: try makeStore(), health: FakeBackfillHealth(), now: { clock.now }, traffic: governor
        )
        guard case .inProgress = await service.run(engine: FakeEngine()) else {
            Issue.record("429 后应停在进行中")
            return
        }
        // 拨回之后的第一次触发：仍暂停（闸宁可多等），但截止重锚到此刻起的上限之内。
        clock.set(now)
        guard case .inProgress(let paused) = await service.run(engine: FakeEngine()) else {
            Issue.record("拨回之后的第一次触发仍在暂停")
            return
        }
        let pause = try #require(paused.pausedUntil).timeIntervalSince(now)
        #expect(pause <= WhoopBackoff.maximumGateClosure + 1e-6, "暂停 \(pause) 秒，不该跟着拨回的 30 天")
        #expect(await whoop.calls(for: .sleeps).count == 1)
        clock.advance(WhoopBackoff.maximumGateClosure + 1)
        guard case .completed = await service.run(engine: FakeEngine()) else {
            Issue.record("拨回之后等满上限就该接着拉完，而不是再停 30 天")
            return
        }
    }

    @Test("5xx：计入 requestsUsed、按退避暂停（不计入连续被拒、不原地重试）；闸开后同一游标接着拉；429 的暂停 ≥ 服务端要求的等待")
    func serverErrorAndRateLimitBackOff() async throws {
        let clock = WhoopTrafficFixtures.Clock(now)
        let governor = WhoopTrafficFixtures.governor(clock: clock)
        let whoop = FakeBackfillWhoop(.days(0..<100))
        await whoop.fail(.sleeps, onCall: 2, with: .serverError(status: 503))
        await whoop.fail(.sleeps, onCall: 4, with: .rateLimited(resetAfter: 300))
        let service = BackfillService(
            whoop: whoop, store: try makeStore(), health: FakeBackfillHealth(), now: { clock.now }, traffic: governor
        )

        guard case .inProgress(let afterServerError) = await service.run(engine: FakeEngine()) else {
            Issue.record("5xx 后应停在进行中")
            return
        }
        #expect(await whoop.calls(for: .sleeps).count == 2, "不原地重试")
        #expect(afterServerError.requestsUsed == 2, "一页成功 + 一次 5xx")
        #expect(afterServerError.failureStreak == 0, "5xx 不是被拒")
        #expect(afterServerError.issue == .whoopTransient)
        let firstPause = try #require(afterServerError.pausedUntil).timeIntervalSince(now)
        #expect(firstPause >= 60 && firstPause < 90)

        clock.advance(firstPause + 1)
        guard case .inProgress(let afterRateLimit) = await service.run(engine: FakeEngine()) else {
            Issue.record("429 后应停在进行中")
            return
        }
        let sleepCalls = await whoop.calls(for: .sleeps)
        #expect(sleepCalls.count == 4)
        #expect(sleepCalls[2].nextToken == sleepCalls[1].nextToken, "同一游标重试失败的那一页")
        #expect(afterRateLimit.requestsUsed == 4)
        let secondPause = try #require(afterRateLimit.pausedUntil).timeIntervalSince(clock.now)
        #expect(secondPause >= 300, "≥ 服务端要求的 300 s")
        #expect(abs(secondPause - governor.backoff.gateDelay(consecutiveFailures: 1, serverWait: 300)) < 1e-6)
    }
}
