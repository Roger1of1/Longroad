import Foundation
import Testing
@testable import Insights

/// haze 与规格 10.6 线稿态表的映射（计划 Task 3「haze 映射」；与 `SceneComposer` 的对拍在 `AppCoreTests`）。
@Suite("HazeResolver：10.6 每一行、最重者优先、原因全列")
struct HazeMappingTests {

    /// 规格 10.6 线稿态表的每一种情况：改一两个事实位 → 期望的 haze。
    static let rows: [(name: String, facts: HazeFacts, expected: Haze)] = {
        let c = HazeFacts.complete
        func facts(
            provisional: Bool = c.isProvisional, scored: Bool = c.isScored, sleep: Bool = c.hasSleepRecord, travel: Bool = c.isTravel,
            band: Bool = c.bandEstablished, week: Bool = c.weekWindowEvaluable, watch: Bool = c.watchWornYesterday,
            apple: Bool = c.appleDataAvailable, calibrating: Bool = c.isAgeCalibrating, stale: Bool = c.isStale
        ) -> HazeFacts {
            HazeFacts(
                isProvisional: provisional, isScored: scored, hasSleepRecord: sleep, isTravel: travel, bandEstablished: band,
                weekWindowEvaluable: week, watchWornYesterday: watch, appleDataAvailable: apple, isAgeCalibrating: calibrating, isStale: stale
            )
        }
        return [
            ("PENDING / 临时结算", facts(provisional: true, scored: false), .full([.awaitingScore])),
            ("UNSCORABLE", facts(scored: false), .full([.unscorable])),
            ("TRAVEL", facts(travel: true), .full([.travelNotAssessed])),
            ("状态档缺失：7 日窗太薄", facts(week: false), .full([.weekWindowThin])),
            ("状态档缺失：带未建立", facts(band: false, week: false), .full([.bandNotEstablished])),
            ("睡眠记录缺失", facts(sleep: false), .full([.noSleepRecord])),
            ("昨日手表佩戴不足", facts(watch: false), .partial([.watchWearLow])),
            ("HealthKit 读不到", facts(watch: false, apple: false), .partial([.appleDataUnavailable])),
            ("基准年龄校准中", facts(calibrating: true), .partial([.bodyAgeCalibrating])),
            ("快照过期", facts(stale: true), .full([.stale])),
        ]
    }()

    @Test("haze：规格 10.6 每一行情况各一条（参数化）", arguments: HazeMappingTests.rows.indices)
    func eachRowOfTheSketchTable(index: Int) {
        let row = Self.rows[index]
        #expect(HazeResolver.haze(from: row.facts) == row.expected, "\(row.name)")
        #expect(row.expected.reasons.allSatisfy { $0.isFull == row.expected.isFull }, "\(row.name)")
    }

    @Test("haze：一切正常 → clear；多个原因并存时取最重（full 压过 partial）且原因全列、按 allCases 顺序")
    func worstWinsAndAllReasonsListed() {
        #expect(HazeResolver.haze(from: .complete) == .clear)
        let mixed = HazeFacts(
            isProvisional: false, isScored: true, hasSleepRecord: false, isTravel: false, bandEstablished: true,
            weekWindowEvaluable: true, watchWornYesterday: false, appleDataAvailable: true, isAgeCalibrating: true, isStale: false
        )
        #expect(HazeResolver.haze(from: mixed) == .full([.noSleepRecord, .watchWearLow, .bodyAgeCalibrating]))
        let partials = HazeFacts(
            isProvisional: false, isScored: true, hasSleepRecord: true, isTravel: false, bandEstablished: true,
            weekWindowEvaluable: true, watchWornYesterday: false, appleDataAvailable: true, isAgeCalibrating: true, isStale: false
        )
        #expect(HazeResolver.haze(from: partials) == .partial([.watchWearLow, .bodyAgeCalibrating]))
        let everything = HazeFacts(
            isProvisional: true, isScored: false, hasSleepRecord: false, isTravel: true, bandEstablished: false,
            weekWindowEvaluable: false, watchWornYesterday: false, appleDataAvailable: false, isAgeCalibrating: true, isStale: true
        )
        #expect(HazeResolver.haze(from: everything) == .full([
            .awaitingScore, .noSleepRecord, .travelNotAssessed, .bandNotEstablished, .appleDataUnavailable, .bodyAgeCalibrating, .stale,
        ]))
        // full / partial 的分组与计划 Task 3 的映射表一致。
        #expect(HazeReason.allCases.filter(\.isFull) == [
            .awaitingScore, .unscorable, .noSleepRecord, .travelNotAssessed, .weekWindowThin, .bandNotEstablished, .stale,
        ])
    }
}
