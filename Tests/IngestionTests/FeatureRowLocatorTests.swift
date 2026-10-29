import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import Ingestion

/// 阶段 4 收口 R4-C-3：`FeatureRowLocator` 把时刻定位到引擎的行（真实周期或占位行），与 `FeatureRowBuilder.rows` 同一插占位规则。
/// 对拍的参照就是建出来的整张行表：行开始 ≤ 时刻的最后一行、下标 + 1 的下一行。
@Suite("行定位：时刻 → 引擎的行（R4-C-3）")
struct FeatureRowLocatorTests {

    private func cycle(_ id: String, start: Date, offset: TimeInterval = 0) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: start, end: nil, timezoneOffset: offset,
            strain: 10, scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    /// 整张行表的 (id, 开始, 时区, 是否占位)。
    private func slots(of cycles: [CycleRecord]) -> [FeatureRowSlot] {
        let real = Set(cycles.map(\.cycleID))
        return FeatureRowBuilder.rows(cycles: cycles, sleeps: [], recoveries: [:], appleDailies: [:], labels: [:]).map {
            FeatureRowSlot(
                cycleID: $0.cycleID, start: $0.cycleStart, timezoneOffset: $0.timezoneOffset, isPlaceholder: !real.contains($0.cycleID)
            )
        }
    }

    @Test("没戴 WHOOP 的夜：那一夜之后白天的时刻落在占位行（id、名义开始、时区与建行插的逐项相同），不落在拉长的前一周期")
    func dayAfterUnwornNightMapsToPlaceholder() throws {
        // 周期 1 第 0 天 23:00（+08:00）起；第 1 天夜里没戴，周期 2 第 2 天 23:00 才起（相距 48 h）。
        let first = cycle("1", start: EngineFixtures.date(day: 0, hour: 23), offset: 8 * 3_600)
        let second = cycle("2", start: EngineFixtures.date(day: 2, hour: 23), offset: 8 * 3_600)
        let locator = FeatureRowLocator(cycles: [second, first])
        let rows = slots(of: [first, second])
        #expect(rows.map(\.isPlaceholder) == [false, true, false])

        // 第 1 天下午：还在周期 1 的白天。
        #expect(locator.row(containing: EngineFixtures.date(day: 1, hour: 14)) == rows[0])
        // 第 2 天下午（没戴的那一夜之后）：占位行。
        let afterGap = try #require(locator.row(containing: EngineFixtures.date(day: 2, hour: 14)))
        #expect(afterGap == rows[1])
        #expect(afterGap.isPlaceholder && afterGap.start == EngineFixtures.date(day: 1, hour: 23))
        #expect(afterGap.cycleID == FeatureRowBuilder.missingCycleID(at: afterGap.start, timezoneOffset: 8 * 3_600))
        #expect(afterGap.timezoneOffset == 8 * 3_600)
        // 占位日之后的真实周期不受影响。
        #expect(locator.row(containing: EngineFixtures.date(day: 3, hour: 14)) == rows[2])
        #expect(locator.row(containing: EngineFixtures.date(day: 2, hour: 23)) == rows[2], "起点当刻属于新周期")

        // 下一行：周期 1 → 占位行；占位行 → 周期 2；周期 2 之后库里还没有 → nil。
        #expect(locator.row(after: rows[0]) == rows[1])
        #expect(locator.row(after: rows[1]) == rows[2])
        #expect(locator.row(after: rows[2]) == nil)
        // 早于第一个周期；锚定的真实周期太早（周期表缺了一大段）。
        #expect(locator.row(containing: EngineFixtures.date(day: 0, hour: 22)) == nil)
        #expect(locator.row(containing: EngineFixtures.date(day: 2, hour: 14), anchoredWithin: 24 * 3_600) == nil)
        #expect(locator.row(containing: EngineFixtures.date(day: 2, hour: 14), anchoredWithin: 40 * 3_600) == rows[1])
    }

    @Test("最后一个周期之后（今晚的周期还没来）：只先认以后一定会插的占位行——距前一行开始满 36 h 才算，不满的那一段按前一行")
    func openEndExtrapolatesOnlyCertainPlaceholders() {
        let first = cycle("1", start: EngineFixtures.date(day: 0, hour: 23))
        let locator = FeatureRowLocator(cycles: [first])
        let real = FeatureRowSlot(cycleID: CycleID("1"), start: first.start, timezoneOffset: 0, isPlaceholder: false)
        // 周期开始后 30 h（第 2 天 05:00）：今晚还没睡、也可能正要睡（下个周期 36 h 内开始就不插占位）→ 周期 1。
        #expect(locator.row(containing: EngineFixtures.date(day: 2, hour: 5)) == real)
        // 周期开始后 39 h（第 2 天 14:00）：下个周期再早也在 39 h 之后，建行一定插第 1 天 23:00 的占位行。
        let placeholder = FeatureRowSlot(
            cycleID: FeatureRowBuilder.missingCycleID(at: EngineFixtures.date(day: 1, hour: 23), timezoneOffset: 0),
            start: EngineFixtures.date(day: 1, hour: 23), timezoneOffset: 0, isPlaceholder: true
        )
        #expect(locator.row(containing: EngineFixtures.date(day: 2, hour: 14)) == placeholder)
        // 边界：恰满 36 h（第 2 天 11:00）已一定会插——下个周期开始晚于它，与周期 1 相距 > 36 h；差 1 秒拿不准。
        #expect(locator.row(containing: EngineFixtures.date(day: 2, hour: 11)) == placeholder)
        #expect(locator.row(containing: EngineFixtures.date(day: 2, hour: 11).addingTimeInterval(-1)) == real)
        // 占位行之后库里没有真实周期：还没有下一行。
        #expect(locator.row(after: placeholder) == nil)
        // 离开三天：第 4 天 14:00 在第 3 天 23:00 的占位行里。
        #expect(locator.row(containing: EngineFixtures.date(day: 4, hour: 14))?.start == EngineFixtures.date(day: 3, hour: 23))
    }

    @Test("随机周期表对拍整张行表：每个时刻所在的行 = 行开始 ≤ 它的最后一行，下一行 = 下标 + 1；最后一个周期之后先认的行，无论下个周期何时来都确实存在，真实所在的行不早于它")
    func matchesBuiltRowsOnRandomTables() {
        var generator = SeededGenerator(seed: 0x0C3_0005)
        for _ in 0..<200 {
            // 相邻周期间隔：多为 20–30 h，偶有 36 h 附近与 2–5 天的空洞；时区偶尔跳变；少量同刻开始。
            var cycles: [CycleRecord] = []
            var start = EngineFixtures.date(day: 0, hour: 23)
            var offset: TimeInterval = 0
            for index in 0..<Int.random(in: 2...12, using: &generator) {
                cycles.append(cycle("\(index)", start: start, offset: offset))
                let roll = Double.random(in: 0..<1, using: &generator)
                let gapHours: Double
                switch roll {
                case ..<0.05: gapHours = 0
                case ..<0.60: gapHours = Double.random(in: 20...30, using: &generator)
                case ..<0.75: gapHours = [35.5, 36, 36.5, 47.9, 48, 60].randomElement(using: &generator) ?? 36
                default: gapHours = Double.random(in: 37...130, using: &generator)
                }
                start = start.addingTimeInterval(gapHours * 3_600)
                if Double.random(in: 0..<1, using: &generator) < 0.1 { offset = [-5, 0, 8, 9].randomElement(using: &generator).map { $0 * 3_600 } ?? 0 }
            }
            let rows = slots(of: cycles)
            let locator = FeatureRowLocator(cycles: cycles.shuffled(using: &generator))
            let firstStart = rows[0].start
            guard let lastStart = rows.last?.start else { continue }
            // 表内：逐时刻对拍。
            var instant = firstStart
            while instant < lastStart {
                let expected = rows.last { $0.start <= instant }
                #expect(locator.row(containing: instant) == expected, "时刻 \(instant)")
                instant = instant.addingTimeInterval(Double.random(in: 600...14_400, using: &generator))
            }
            for index in rows.indices {
                #expect(locator.row(after: rows[index]) == (index + 1 < rows.count ? rows[index + 1] : nil))
            }
            // 表尾之后：先认的行是「一定会有」的——无论下个周期多晚开始（晚于该时刻），重建的行表里都有它（占位行逐项相同），
            // 而该时刻真正所在的行不早于它（拿不准的那一段按前一行，下个周期来得晚时才多出一行占位）。
            let probe = lastStart.addingTimeInterval(Double.random(in: 0...(150 * 3_600), using: &generator))
            guard let extrapolated = locator.row(containing: probe) else {
                Issue.record("表尾之后必有所在的行")
                continue
            }
            let delays: [TimeInterval] = [1, 3_600, 13 * 3_600, 5 * 86_400]
            for delay in delays {
                let extended = cycles + [cycle("next", start: probe.addingTimeInterval(delay), offset: offset)]
                let actual = FeatureRowLocator(cycles: extended).row(containing: probe)
                #expect(slots(of: extended).contains(extrapolated), "先认的行在下个周期落库后确实存在")
                #expect(actual.map { $0.start >= extrapolated.start } == true, "真实所在的行不早于先认的")
            }
            // 下个周期紧接着来（36 h 内）时，所在的行与先认的相同。
            let prompt = cycles + [cycle("next", start: probe.addingTimeInterval(1), offset: offset)]
            #expect(FeatureRowLocator(cycles: prompt).row(containing: probe) == extrapolated)
        }
    }

    @Test("rowCycleIDs(from:) on random tables: the IDs of every built row from the one containing the instant on, placeholders included (29 October 2026)")
    func rowCycleIDsMatchBuiltRows() {
        var generator = SeededGenerator(seed: 0x0C3_0006)
        for _ in 0..<200 {
            var cycles: [CycleRecord] = []
            var start = EngineFixtures.date(day: 0, hour: 23)
            for index in 0..<Int.random(in: 1...12, using: &generator) {
                cycles.append(cycle("\(index)", start: start, offset: 0))
                let gapHours = Double.random(in: 0..<1, using: &generator) < 0.7
                    ? Double.random(in: 20...30, using: &generator) : Double.random(in: 37...130, using: &generator)
                start = start.addingTimeInterval(gapHours * 3_600)
            }
            let rows = slots(of: cycles)
            let locator = FeatureRowLocator(cycles: cycles.shuffled(using: &generator))
            guard let lastStart = rows.last?.start else { continue }
            let span = lastStart.timeIntervalSince(rows[0].start) + 2 * 86_400
            let instant = rows[0].start.addingTimeInterval(Double.random(in: -2 * 86_400...0, using: &generator) + Double.random(in: 0..<1, using: &generator) * span)
            guard instant < lastStart else { continue }
            let firstRow = rows.lastIndex { $0.start <= instant } ?? 0
            #expect(locator.rowCycleIDs(from: instant) == Set(rows[firstRow...].map(\.cycleID.rawValue)), "instant \(instant)")
        }
        #expect(FeatureRowLocator(cycles: []).rowCycleIDs(from: EngineFixtures.date(day: 0, hour: 0)).isEmpty)
    }
}
