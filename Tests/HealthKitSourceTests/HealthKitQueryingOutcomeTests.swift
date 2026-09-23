#if canImport(HealthKit)
import Foundation
import HealthKit
import Testing
@testable import HealthKitSource

/// `HealthKitQuerying` 查询回调的错误分流（第二波 D 组）。
///
/// 真实查询要 `HKHealthStore`，单测够不到；回调里「有错误时怎么办、没错误时读什么」抽成了纯函数，在这里钉住。
/// HealthKit 对无样本区间到底回不回调 `errorNoData`，只有真机能答（`docs/field-validation.md` 第 11 项）。
@Suite("HealthKit 查询回调：errorNoData 归「没有样本」")
struct HealthKitQueryingOutcomeTests {

    private let noData = HKError(.errorNoData)
    private let denied = HKError(.errorAuthorizationDenied)
    private let vo2Unit = HKUnit.literUnit(with: .milli)
        .unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute()))

    @Test("窗口总和：errorNoData 归 nil，不抛——站立零样本的白天不能让整条 AppleDailyRecord 失败")
    func sumTreatsNoDataAsMissing() throws {
        #expect(try HealthKitQuerying.sumOutcome(nil, error: noData, unit: .minute()).get() == nil)
        // 没有错误、也没有统计对象：同样是没有样本。
        #expect(try HealthKitQuerying.sumOutcome(nil, error: nil, unit: .minute()).get() == nil)
    }

    @Test("当日最新样本：errorNoData 归 nil，不抛——当天没有 VO2 max 估计不能让整条 AppleDailyRecord 失败")
    func latestSampleTreatsNoDataAsMissing() throws {
        #expect(try HealthKitQuerying.latestSampleOutcome(nil, error: noData, unit: vo2Unit).get() == nil)
        #expect(try HealthKitQuerying.latestSampleOutcome([], error: nil, unit: vo2Unit).get() == nil)
    }

    @Test("当日最新样本：没有错误时取第一条（查询已按 startDate 降序）的值，按给定单位换算")
    func latestSampleReadsFirstSample() throws {
        let start = Date(timeIntervalSince1970: 1_757_000_000)
        let newest = HKQuantitySample(
            type: HKQuantityType(.vo2Max), quantity: HKQuantity(unit: vo2Unit, doubleValue: 41.5),
            start: start, end: start
        )
        let older = HKQuantitySample(
            type: HKQuantityType(.vo2Max), quantity: HKQuantity(unit: vo2Unit, doubleValue: 39),
            start: start.addingTimeInterval(-3600), end: start.addingTimeInterval(-3600)
        )
        #expect(try HealthKitQuerying.latestSampleOutcome([newest, older], error: nil, unit: vo2Unit).get() == 41.5)
    }

    @Test("其它错误（未授权等）照抛，不吞成 nil——「读不到」要让编排器落 degraded 事件")
    func otherErrorsStillThrow() {
        #expect(throws: denied) { try HealthKitQuerying.sumOutcome(nil, error: denied, unit: .count()).get() }
        #expect(throws: denied) { try HealthKitQuerying.latestSampleOutcome(nil, error: denied, unit: vo2Unit).get() }
        let offline = URLError(.notConnectedToInternet)
        #expect(throws: offline) { try HealthKitQuerying.outcome(error: offline, empty: 0) { 1 }.get() }
    }

    @Test("锁屏（errorDatabaseInaccessible）归一成 HealthSourceError.protectedDataUnavailable：三个分流都是，其它错误原样")
    func lockedDatabaseIsNormalized() {
        let locked = HKError(.errorDatabaseInaccessible)
        #expect(throws: HealthSourceError.protectedDataUnavailable) {
            try HealthKitQuerying.outcome(error: locked, empty: [Date: Double]()) { [:] }.get()
        }
        #expect(throws: HealthSourceError.protectedDataUnavailable) {
            try HealthKitQuerying.sumOutcome(nil, error: locked, unit: .count()).get()
        }
        #expect(throws: HealthSourceError.protectedDataUnavailable) {
            try HealthKitQuerying.latestSampleOutcome(nil, error: locked, unit: vo2Unit).get()
        }
        // 锻炼与来源查询不走 outcome，直接经 normalized 抛出。
        #expect(HealthKitQuerying.normalized(locked) as? HealthSourceError == .protectedDataUnavailable)
        #expect(HealthKitQuerying.normalized(denied) as? HKError == denied)
        #expect(HealthKitQuerying.normalized(noData) as? HKError == noData)
    }

    @Test("通用分流：errorNoData 给 empty 且不读结果；没有错误时才读结果")
    func genericOutcome() throws {
        var reads = 0
        let empty = try HealthKitQuerying.outcome(error: noData, empty: [Date: Double]()) {
            reads += 1
            return [Date(timeIntervalSince1970: 0): 1]
        }.get()
        #expect(empty.isEmpty)
        #expect(reads == 0)

        let value = try HealthKitQuerying.outcome(error: nil, empty: -1) {
            reads += 1
            return 7
        }.get()
        #expect(value == 7)
        #expect(reads == 1)
    }
}
#endif
