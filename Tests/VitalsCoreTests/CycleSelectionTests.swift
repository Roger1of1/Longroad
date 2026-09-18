import Foundation
import Testing
@testable import VitalsCore

/// 规格 4.3 / 阶段 2 计划 R-1-1：清晨要结算的是 `start` 最大的那个周期，
/// 也就是 WHOOP 当前**进行中**的周期 —— 不看开闭。
@Suite("周期挑选")
struct CycleSelectionTests {

    private func cycle(_ id: String, startHour: Double, endHour: Double?) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id),
            start: Date(timeIntervalSince1970: startHour * 3600),
            end: endHour.map { Date(timeIntervalSince1970: $0 * 3600) },
            timezoneOffset: 0, strain: endHour == nil ? nil : 10,
            scoreState: endHour == nil ? .pendingScore : .scored,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    @Test("进行中周期比刚闭合的周期新，升序降序都选进行中的那条", arguments: [true, false])
    func latestPicksOpenCycleRegardlessOfOrder(openFirst: Bool) {
        // 昨夜 23:00 入睡开启周期 O（进行中）；前夜 23:00 到昨夜 23:00 是刚闭合的 P。
        let open = cycle("O", startHour: 47, endHour: nil)
        let closed = cycle("P", startHour: 23, endHour: 47)
        let cycles = openFirst ? [open, closed] : [closed, open]
        #expect(CycleSelection.latest(in: cycles)?.cycleID == CycleID("O"))
    }

    @Test("全部已闭合时也取 start 最大的那条")
    func latestPicksLatestStartWhenAllClosed() {
        let older = cycle("A", startHour: 23, endHour: 47)
        let newer = cycle("B", startHour: 47, endHour: 71)
        #expect(CycleSelection.latest(in: [older, newer])?.cycleID == CycleID("B"))
        #expect(CycleSelection.latest(in: [newer, older])?.cycleID == CycleID("B"))
    }

    @Test("空数组返回 nil")
    func latestOfEmptyIsNil() {
        #expect(CycleSelection.latest(in: []) == nil)
    }
}
