import Foundation
import Testing
@testable import ModelEngine

@Suite("冷启动门控与缺失重置")
struct ColdStartGateTests {

    // MARK: - 各层的启用边界（规格 7.5 / 第 14 节）

    @Test("SWC 带：打分夜 27 关、28 开（规格 5.5 前 28 天基线）", arguments: zip([27, 28], [false, true]))
    func swcBandBoundary(nights: Int, expected: Bool) {
        let layers = ColdStartGate.activeLayers(scoredNights: nights, daysSinceFirstScored: 400)
        #expect(layers.swcBand == expected)
    }

    @Test("急性规则 R1/R2：首个打分日起 27 天关、28 天开（第 5 周起）", arguments: zip([27, 28], [false, true]))
    func acuteRulesBoundary(days: Int, expected: Bool) {
        let layers = ColdStartGate.activeLayers(scoredNights: 400, daysSinceFirstScored: days)
        #expect(layers.acuteRules == expected)
    }

    @Test("急性确认层 CUSUM：打分夜 55 关、56 开（第 9 周起，≥56 夜）", arguments: zip([55, 56], [false, true]))
    func acuteCUSUMBoundary(nights: Int, expected: Bool) {
        let layers = ColdStartGate.activeLayers(scoredNights: nights, daysSinceFirstScored: 400)
        #expect(layers.acuteCUSUM == expected)
    }

    @Test("行为层：首个打分日起 55 天关、56 天开（第 9 周起）", arguments: zip([55, 56], [false, true]))
    func behaviorBoundary(days: Int, expected: Bool) {
        let layers = ColdStartGate.activeLayers(scoredNights: 400, daysSinceFirstScored: days)
        #expect(layers.behavior == expected)
    }

    @Test("长期层：首个打分日起 181 天关、182 天开（第 27 周起）", arguments: zip([181, 182], [false, true]))
    func longTermBoundary(days: Int, expected: Bool) {
        let layers = ColdStartGate.activeLayers(scoredNights: 400, daysSinceFirstScored: days)
        #expect(layers.longTerm == expected)
    }

    @Test("两个参数各管各的：夜数够天数不够时 SWC/CUSUM 开、规则/行为/长期关；天数够夜数不够时反过来；两者为 0 时全关")
    func parametersAreIndependent() {
        let manyNightsFewDays = ColdStartGate.activeLayers(scoredNights: 56, daysSinceFirstScored: 27)
        #expect(manyNightsFewDays == ActiveLayers(acuteRules: false, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: true))

        let fewNightsManyDays = ColdStartGate.activeLayers(scoredNights: 20, daysSinceFirstScored: 200)
        #expect(fewNightsManyDays == ActiveLayers(acuteRules: true, acuteCUSUM: false, longTerm: true, behavior: true, swcBand: false))

        let nothing = ColdStartGate.activeLayers(scoredNights: 0, daysSinceFirstScored: 0)
        #expect(nothing == ActiveLayers(acuteRules: false, acuteCUSUM: false, longTerm: false, behavior: false, swcBand: false))
    }

    @Test("门控阈值与 Task 1 的时间线常量一致：第 5/9/27 周的第一天分别是下标 28/56/182")
    func thresholdsMatchTimelineConstants() {
        typealias Timeline = EngineParameters.ColdStart
        #expect(Timeline.firstDayIndex(ofWeek: Timeline.acuteRulesStartWeek) == 28)
        #expect(Timeline.firstDayIndex(ofWeek: Timeline.behaviorStartWeek) == 56)
        #expect(Timeline.firstDayIndex(ofWeek: Timeline.longTermStartWeek) == 182)
        #expect(Timeline.acuteCUSUMMinimumScoredNights == 56)
        #expect(EngineParameters.SWC.establishmentWindowCycles == 28)
    }

    // MARK: - 连续缺失重置（规格 5.7）

    @Test(
        "连续缺失 0/14 天不重置，15/60 天重置检测器，61 天重新冷启动",
        arguments: zip([0, 14, 15, 60, 61], [ResetKind.none, .none, .detectors, .detectors, .coldStart])
    )
    func resetKindTable(missingDays: Int, expected: ResetKind) {
        #expect(ColdStartGate.resetKind(consecutiveMissingDays: missingDays) == expected)
    }

    @Test("ResetKind 的 rawValue 稳定（事件日志会存它）")
    func resetKindRawValues() {
        #expect(ResetKind.none.rawValue == "none")
        #expect(ResetKind.detectors.rawValue == "detectors")
        #expect(ResetKind.coldStart.rawValue == "coldStart")
    }

    @Test("ActiveLayers 的 Codable 往返相等（DailyEngineOutput 要求）")
    func activeLayersCodableRoundTrip() throws {
        let layers = ActiveLayers(acuteRules: true, acuteCUSUM: false, longTerm: true, behavior: false, swcBand: true)
        let data = try JSONEncoder().encode(layers)
        let decoded = try JSONDecoder().decode(ActiveLayers.self, from: data)
        #expect(decoded == layers)
    }
}
