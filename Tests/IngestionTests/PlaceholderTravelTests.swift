import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 占位行的旅行判定（裁定 R4-C-4）：(a) 与引擎标签序列器同一个倒计时，(b) 空洞两端的时区偏移变化足以触发 TRAVEL。
/// 对拍的参照（(b) 不成立的空洞）：把空洞里每一天补成一个真实周期（时区沿用空洞之前的周期，不引入新的旅行），标签序列器给它打的
/// TRAVEL 就是这一行的倒计时判定——占位行与补上的真实周期在倒计时里是同一步（`TravelCountdown` 注释）。
@Suite("占位行的旅行判定（R4-C-4）")
struct PlaceholderTravelTests {

    /// 第 0…count−1 天、去掉 `missing` 的周期；第 `arrival` 天起时区偏移为 `change`（之前 0）。夹具周期都在 UTC 23:00 开始。
    private func cycles(
        _ count: Int, missing: Set<Int>, arrival: Int = 5, change: TimeInterval, offsetOf: ((Int) -> TimeInterval)? = nil
    ) -> [CycleRecord] {
        (0..<count).filter { !missing.contains($0) }.map { day in
            EngineFixtures.cycle(day: day, offset: offsetOf?(day) ?? (day >= arrival ? change : 0))
        }
    }

    /// 行表里的占位行（按行序），与 `FeatureRowLocator` 给出的同一身份。
    private func placeholderSlots(_ cycles: [CycleRecord]) -> [FeatureRowSlot] {
        FeatureRowBuilder.rows(cycles: cycles, sleeps: [], recoveries: [:], appleDailies: [:], labels: [:])
            .filter { $0.cycleID.rawValue.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix) }
            .map { FeatureRowSlot(cycleID: $0.cycleID, start: $0.cycleStart, timezoneOffset: $0.timezoneOffset, isPlaceholder: true) }
    }

    /// 标签序列器在 `cycles` 上给每个真实周期打的 TRAVEL。
    private func sequencerTravel(_ cycles: [CycleRecord]) -> [CycleID: Bool] {
        let rows = FeatureRowBuilder.rows(cycles: cycles, sleeps: [], recoveries: [:], appleDailies: [:], labels: [:])
        return ContextLabelSequencer.labels(cycles: cycles, sleeps: [], recoveries: [:], rows: rows)
            .mapValues { $0.contains(.travel) }
    }

    @Test("(a) 东移 3 小时第 5 天到达（第 5–7 行 TRAVEL），第 6 天没戴：占位行在倒计时里；倒计时走完之后没戴的第 11 天不在")
    func countdownCoversPlaceholder() throws {
        let cycles = cycles(14, missing: [6, 11], change: 3 * 3_600)
        let travel = PlaceholderTravel(cycles: cycles)
        let slots = placeholderSlots(cycles)
        try #require(slots.count == 2)
        #expect(slots[0].start == EngineFixtures.date(day: 6, hour: 23))
        #expect(travel.isTravelling(slots[0]))
        #expect(!travel.isTravelling(slots[1]))
        // 与引擎同口径：第 7 天（占位之后的真实周期）仍在倒计时里，第 8 天不在（占位同样消耗一天）。
        let labels = sequencerTravel(cycles)
        #expect(labels[CycleID("8")] == true && labels[CycleID("9")] == false)
        // 真实周期交给引擎的输出：这里一律 false。
        let real = try #require(FeatureRowLocator(cycles: cycles).row(containing: EngineFixtures.date(day: 7, hour: 23.5)))
        #expect(!real.isPlaceholder && !travel.isTravelling(real))
    }

    @Test("(b) 旅行发生在没戴的几天里：空洞两端时区偏移差 ≥ 2 小时，空洞里每个占位行都按 TRAVEL；1 小时（夏令时）不算；下一个真实周期还没落库时只看倒计时")
    func offsetChangeAcrossGap() throws {
        // 第 4–6 天没戴，第 7 天起 −6 小时（西向 6 个时区）。
        let west = cycles(12, missing: [4, 5, 6], arrival: 7, change: -6 * 3_600)
        let westSlots = placeholderSlots(west)
        try #require(!westSlots.isEmpty)
        let westTravel = PlaceholderTravel(cycles: west)
        #expect(westSlots.allSatisfy { westTravel.isTravelling($0) })

        // 同样的空洞、只差 1 小时：不是旅行。
        let summerTime = cycles(12, missing: [4, 5, 6], arrival: 7, change: 3_600)
        let summerTravel = PlaceholderTravel(cycles: summerTime)
        #expect(!placeholderSlots(summerTime).contains { summerTravel.isTravelling($0) })

        // 下一个真实周期还没落库（今晚的周期没来）：第 4 天起的占位行只能按倒计时判——这里没有倒计时，按不在旅行。
        let pending = Array(west.prefix { $0.start < EngineFixtures.date(day: 4, hour: 0) })
        let trailing = try #require(FeatureRowLocator(cycles: pending).row(containing: EngineFixtures.date(day: 5, hour: 12)))
        #expect(trailing.isPlaceholder)
        #expect(!PlaceholderTravel(cycles: pending).isTravelling(trailing))
    }

    @Test("库里最后一个周期之后一定会插的占位行：接着同一个倒计时数（东移 9 小时封顶 7 天）")
    func trailingPlaceholdersContinueCountdown() throws {
        // 第 5 天到达（+9 h → 封顶 7 天），第 6 天之后没有周期：到达行起 7 行 TRAVEL = 第 5、6 天两个真实周期 + 其后 5 个占位行
        //（第 7…11 天 23:00 起）；第 6 个占位行（第 12 天 23:00 起）不在。第 D 天 12:00 落在第 D − 1 天 23:00 起的占位行上。
        let cycles = cycles(7, missing: [], change: 9 * 3_600)
        let locator = FeatureRowLocator(cycles: cycles)
        let travel = PlaceholderTravel(cycles: cycles)
        let first = try #require(locator.row(containing: EngineFixtures.date(day: 8, hour: 12)))
        let fifth = try #require(locator.row(containing: EngineFixtures.date(day: 12, hour: 12)))
        let sixth = try #require(locator.row(containing: EngineFixtures.date(day: 13, hour: 12)))
        #expect([first, fifth, sixth].allSatisfy { $0.isPlaceholder })
        #expect(first.start == EngineFixtures.date(day: 7, hour: 23) && sixth.start == EngineFixtures.date(day: 12, hour: 23))
        #expect(travel.isTravelling(first))
        #expect(travel.isTravelling(fifth))
        #expect(!travel.isTravelling(sixth))
    }

    @Test("对拍标签序列器：各种到达时差 × 各种空洞，(b) 不成立的占位行与「把空洞补成同时区的真实周期」时序列器的 TRAVEL 逐行相同；(b) 成立的全部在旅行里")
    func matchesSequencerOnFilledGaps() throws {
        let changes: [TimeInterval] = [2, 3, 5, 9, 1, -1, -3, -6, -14].map { $0 * 3_600 }
        let gaps: [Set<Int>] = [[3], [4], [5], [6], [7], [6, 7], [8, 9, 10], [6, 8], [11, 12], [4, 5], [12, 13, 14]]
        var checked = 0
        var travelling = 0
        for change in changes {
            for missing in gaps {
                let sparse = cycles(20, missing: missing, change: change)
                let travel = PlaceholderTravel(cycles: sparse)
                let slots = placeholderSlots(sparse)
                #expect(slots.count == missing.count)
                // 补上空洞：补的那天沿用空洞之前最后一个真实周期的时区。
                let filled = cycles(20, missing: [], change: change) { day in
                    let before = (0...day).last { !missing.contains($0) } ?? 0
                    return before >= 5 ? change : 0
                }
                let reference = sequencerTravel(filled)
                for (slot, day) in zip(slots, missing.sorted()) {
                    let anchor = (0..<day).last { !missing.contains($0) } ?? 0
                    let next = (day..<20).first { !missing.contains($0) } ?? 19
                    let gapChange = (next >= 5 ? change : 0) - (anchor >= 5 ? change : 0)
                    let judged = travel.isTravelling(slot)
                    if ContextLabeler.travelDurationDays(offsetChangeSeconds: gapChange) > 0 {
                        #expect(judged, "时差 \(change / 3_600) h、空洞 \(missing.sorted())、第 \(day) 天：(b)")
                    } else {
                        #expect(judged == reference[CycleID("\(day + 1)")], "时差 \(change / 3_600) h、空洞 \(missing.sorted())、第 \(day) 天")
                    }
                    checked += 1
                    travelling += judged ? 1 : 0
                }
            }
        }
        #expect(checked > 150)
        #expect(travelling > 20 && travelling < checked, "两种结论都覆盖到")
    }
}
