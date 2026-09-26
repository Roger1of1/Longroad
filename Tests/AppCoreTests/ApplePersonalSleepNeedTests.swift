import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import AppCore

/// 阶段 7 车道 I T35：只戴 Apple Watch 的夜没有 WHOOP 的 `sleepNeeded`，C（睡眠债）的需求用个人近 28 夜 TST 中位。
@Suite("Apple 夜的个人睡眠需求（车道 I T35）")
struct ApplePersonalSleepNeedTests {

    private static func row(_ index: Int, hours: Double?) -> FeatureRow {
        let start = Date(timeIntervalSince1970: Double(index) * 86_400)
        return FeatureRow(
            cycleID: CycleID("aw-\(index)"), cycleStart: start, timezoneOffset: 0, labels: [],
            lnRMSSD: nil, sleepRHR: nil, spo2: nil, skinTemp: nil, isCalibrating: false, isScored: true,
            totalSleepTime: hours.map { $0 * 3_600 }, remTime: nil, slowWaveTime: nil, respiratoryRate: nil,
            sleepOnset: hours == nil ? nil : start, sleepEnd: nil, strain: nil, steps: nil, walkingSpeed: nil, vo2Max: nil,
            standHours: nil
        )
    }

    @Test("近 28 夜（不含当夜）的 TST 中位；有 TST 的夜 < 14 为 nil；更早的夜与当夜不进窗；没戴的夜（TST 缺）不算")
    func medianOfRecentNights() {
        // 前 10 夜 5 h（窗外），接着 28 夜 7 h 与 8 h 交替，当夜 3 h。
        var rows = (0..<10).map { Self.row($0, hours: 5) }
        rows += (10..<38).map { Self.row($0, hours: $0.isMultiple(of: 2) ? 7 : 8) }
        rows.append(Self.row(38, hours: 3))
        #expect(ActionInputsBuilder.personalSleepNeed(rows: rows, at: 38) == 7.5 * 3_600)

        // 只有 13 夜有 TST（其余没戴）→ 不给。
        let sparse = (0..<28).map { Self.row($0, hours: $0 < 13 ? 7 : nil) } + [Self.row(28, hours: 6)]
        #expect(ActionInputsBuilder.personalSleepNeed(rows: sparse, at: 28) == nil)
        // 第 14 夜有了 → 给。
        let enough = (0..<28).map { Self.row($0, hours: $0 < 14 ? 7 : nil) } + [Self.row(28, hours: 6)]
        #expect(ActionInputsBuilder.personalSleepNeed(rows: enough, at: 28) == 7 * 3_600)
        // 开头（没有历史）→ nil。
        #expect(ActionInputsBuilder.personalSleepNeed(rows: rows, at: 0) == nil)
    }
}
