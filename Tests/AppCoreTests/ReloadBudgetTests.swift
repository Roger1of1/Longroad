import Foundation
import Testing
@testable import AppCore

@Suite("reload 预算（规格 10.6 / 15）")
struct ReloadBudgetTests {
    private func makeBudget(clock: TestClock, defaults: SharedDefaults = makeDefaults()) -> ReloadBudget {
        ReloadBudget(defaults: defaults, now: clock.closure, calendar: Fixture.calendar)
    }

    @Test("预算：姿态刷新 9 分钟内第二次拒绝、10 分钟放行、第 25 次拒绝")
    func postureIntervalAndCap() async {
        let clock = TestClock(Fixture.at(day: 0, hour: 8))
        let budget = makeBudget(clock: clock)

        #expect(await budget.permit(.postureOrPosition) != nil)
        clock.advance(by: 9 * 60)
        #expect(await budget.permit(.postureOrPosition) == nil)
        clock.advance(by: 60)   // 恰 10 分钟
        #expect(await budget.permit(.postureOrPosition) != nil)

        // 已放行 2 次；再放 22 次到 24，第 25 次拒绝（每次拨 10 分钟）。
        for _ in 0..<22 {
            clock.advance(by: 600)
            #expect(await budget.permit(.postureOrPosition) != nil)
        }
        clock.advance(by: 600)
        #expect(await budget.permit(.postureOrPosition) == nil)
        #expect(await budget.countsToday()[.postureOrPosition] == 24)
    }

    @Test("预算：结算与会话原因不受 10 分钟约束但计数；结算超过 3 次跳过")
    func settlementAndSessionReasons() async {
        let clock = TestClock(Fixture.at(day: 0, hour: 8))
        let budget = makeBudget(clock: clock)

        #expect(await budget.permit(.sessionStart) != nil)
        #expect(await budget.permit(.sessionStart) != nil)
        #expect(await budget.permit(.sessionEnd) != nil)
        #expect(await budget.permit(.exerciseEnd) != nil)
        #expect(await budget.permit(.ageLine) != nil)
        #expect(await budget.permit(.settlement) != nil)
        #expect(await budget.permit(.settlement) != nil)
        #expect(await budget.permit(.settlement) != nil)
        #expect(await budget.permit(.settlement) == nil, "第 4 次结算 reload 超预算")

        let counts = await budget.countsToday()
        #expect(counts[.sessionStart] == 2)
        #expect(counts[.sessionEnd] == 1)
        #expect(counts[.exerciseEnd] == 1)
        #expect(counts[.ageLine] == 1)
        #expect(counts[.settlement] == 3)
        #expect(await budget.totalToday() == 8)
    }

    @Test("LP4-D16: check-in reloads are capped at 3 a local day, without the 10-minute spacing; the next day resets them")
    func checkInCap() async {
        let clock = TestClock(Fixture.at(day: 0, hour: 9))
        let budget = makeBudget(clock: clock)
        #expect(AppCoreConstants.Reload.dailyCheckInCap == 3)
        for _ in 0..<3 {
            #expect(await budget.permit(.checkIn) != nil)
            clock.advance(by: 60)
        }
        #expect(await budget.permit(.checkIn) == nil, "the 4th check-in reload of the day is refused")
        #expect(await budget.permit(.postureOrPosition) != nil, "other reasons are not affected")
        #expect(await budget.countsToday()[.checkIn] == 3)
        clock.advance(by: 24 * 3_600)
        #expect(await budget.permit(.checkIn) != nil)
        #expect(SceneService.budgetReason(for: .checkIn, appInForeground: true) == .checkIn)
        #expect(SceneService.budgetReason(for: .checkIn, appInForeground: false) == .checkIn)
    }

    @Test("预算：跨当地日计数重置，且 10 分钟锚点一起清零")
    func resetsAcrossLocalDay() async {
        let clock = TestClock(Fixture.at(day: 0, hour: 23.9))
        let budget = makeBudget(clock: clock)
        for _ in 0..<3 { #expect(await budget.permit(.settlement) != nil) }
        #expect(await budget.permit(.postureOrPosition) != nil)
        #expect(await budget.permit(.settlement) == nil)

        clock.advance(by: 12 * 60)   // 跨过当地 00:00（+8 h 日历）
        #expect(await budget.countsToday().isEmpty)
        #expect(await budget.permit(.settlement) != nil)
        #expect(await budget.permit(.postureOrPosition) != nil, "新的一天，上一日的 10 分钟锚点不再约束")
    }

    @Test("预算：计数持久化到 UserDefaults，新实例接着数")
    func persistsAcrossInstances() async {
        let clock = TestClock(Fixture.at(day: 0, hour: 8))
        let defaults = makeDefaults()
        let first = makeBudget(clock: clock, defaults: defaults)
        #expect(await first.permit(.postureOrPosition) != nil)

        let second = makeBudget(clock: clock, defaults: defaults)
        clock.advance(by: 5 * 60)
        #expect(await second.permit(.postureOrPosition) == nil, "新实例读到上次放行时刻")
        #expect(await second.countsToday()[.postureOrPosition] == 1)
    }
}
