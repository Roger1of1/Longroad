import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

@Suite("WHOOP 每日请求预算")
struct WhoopRequestBudgetTests {

    private let calendar = Calendar.deterministic(offset: 0)
    private let morning = Date(timeIntervalSince1970: 1_800_000_000)   // 2027-01-15T08:00:00Z

    @Test("日上限 12、补拉份额 6；补拉同时计入总数")
    func limitsAndCounting() {
        var budget = WhoopRequestBudget(on: morning, calendar: calendar)
        #expect(WhoopRequestBudget.dailyLimit == 12)
        #expect(budget.remainingRequests == 12)
        #expect(budget.remainingRecoveryRefetches == 6)
        for _ in 0..<3 { budget.recordRequest() }
        budget.recordRecoveryRefetch()
        #expect(budget.requests == 4)
        #expect(budget.recoveryRefetches == 1)
        #expect(budget.remainingRequests == 8)
        #expect(budget.remainingRecoveryRefetches == 5)
    }

    @Test("补拉份额受总数约束：总数只剩 2 时补拉也只剩 2")
    func refetchesBoundedByTotal() {
        var budget = WhoopRequestBudget(on: morning, calendar: calendar)
        for _ in 0..<10 { budget.recordRequest() }
        #expect(budget.remainingRecoveryRefetches == 2)
        for _ in 0..<2 { budget.recordRequest() }
        #expect(budget.remainingRequests == 0)
        #expect(budget.remainingRecoveryRefetches == 0)
    }

    @Test("按当地日重置：同一日不动，跨日清零；日键按传入日历的时区")
    func rollsOverByLocalDay() {
        var budget = WhoopRequestBudget(on: morning, calendar: calendar)
        budget.recordRequest()
        budget.rollOver(to: morning.addingTimeInterval(6 * 3600), calendar: calendar)
        #expect(budget.requests == 1)
        budget.rollOver(to: morning.addingTimeInterval(24 * 3600), calendar: calendar)
        #expect(budget.requests == 0)
        #expect(budget.dayKey == "2027-01-16")
        // UTC 23:30 在 UTC+8 已是次日。
        let lateUTC = Date(timeIntervalSince1970: 1_800_000_000 + 15.5 * 3600)
        #expect(WhoopRequestBudget.dayKey(for: lateUTC, calendar: calendar) == "2027-01-15")
        #expect(WhoopRequestBudget.dayKey(for: lateUTC, calendar: Calendar.deterministic(offset: 8 * 3600)) == "2027-01-16")
    }

    @Test("UserDefaults 存取往返；没存过为 nil；坏数据为 nil")
    func userDefaultsStore() throws {
        let suiteName = "WhoopRequestBudgetTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = UserDefaultsRequestBudgetStore(defaults: defaults)
        #expect(store.load() == nil)
        let budget = WhoopRequestBudget(dayKey: "2027-01-15", requests: 5, recoveryRefetches: 2)
        store.save(budget)
        #expect(store.load() == budget)
        defaults.set(Data("garbage".utf8), forKey: UserDefaultsRequestBudgetStore.defaultsKey)
        #expect(store.load() == nil)
    }
}
