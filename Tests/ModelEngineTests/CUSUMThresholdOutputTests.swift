import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 4 Task 12：`DailyEngineOutput.cusumThreshold` 是只读的新出口——当夜确认层生效的阈值 h × R0 倍数，
/// 推送层据此按 PPV 收紧级比较（`AcutePushPolicy`）。不改任何数值、不升版本（`EngineVersionFingerprintTests` 的指纹不含它）。
@Suite("确认层当夜生效阈值的输出（阶段 4 Task 12）")
struct CUSUMThresholdOutputTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    private let simulations = 500

    private func replay(_ rows: [FeatureRow]) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
    }

    @Test("未激活确认层的夜为 nil；激活后 = 当夜所用 h × R0 倍数（WEEKEND 夜 ×1.5、无标签夜 ×1）")
    func thresholdIsEffectiveNightlyThreshold() throws {
        var rows = makeSyntheticRows(days: 80, seed: 47)
        for day in 70...72 {
            rows = SyntheticRows.injectingIllnessNight(rows, at: day)
        }
        rows = rows.editing(70) { $0.labels = [.weekend] }
        let outputs = replay(rows).outputs

        #expect(outputs.filter { !$0.activeLayers.acuteCUSUM }.allSatisfy { $0.cusumThreshold == nil })
        #expect(outputs.contains { !$0.activeLayers.acuteCUSUM }, "夹具要覆盖冷启动期")
        #expect(outputs.filter(\.activeLayers.acuteCUSUM).allSatisfy { $0.cusumThreshold != nil })

        // 第 70 夜所用的 h = 处理完第 69 行之后快照里的阈值（校准在当天第 10 步，晚于确认层）。
        let before70 = replay(Array(rows[0...69])).snapshot.cusum.threshold
        let before71 = replay(Array(rows[0...70])).snapshot.cusum.threshold
        #expect(outputs[70].cusumThreshold == before70 * EngineParameters.AcuteRules.contextThresholdMultiplier)
        #expect(outputs[71].cusumThreshold == before71)
        #expect(outputs[71].cusumIsRed)
        #expect(try #require(outputs[71].cusumThreshold) < outputs[71].cusumStatistic, "红色夜统计量越过当夜阈值")
    }

    @Test("旧 JSON 没有 cusumThreshold 键解出 nil；新 JSON 往返 ==；nil 时不写键")
    func decodesLegacyJSONWithoutThreshold() throws {
        let rows = makeSyntheticRows(days: 70, seed: 7)
        let outputs = replay(rows).outputs
        let active = try #require(outputs.last)
        #expect(active.cusumThreshold != nil)

        let data = try JSONEncoder().encode(active)
        #expect(try JSONDecoder().decode(DailyEngineOutput.self, from: data) == active)
        var json = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["cusumThreshold"] != nil)
        json.removeValue(forKey: "cusumThreshold")
        let legacy = try JSONDecoder().decode(DailyEngineOutput.self, from: JSONSerialization.data(withJSONObject: json))
        #expect(legacy.cusumThreshold == nil)
        #expect(legacy.cusumStatistic == active.cusumStatistic)

        let inactive = try #require(outputs.first)
        let inactiveJSON = try #require(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(inactive)) as? [String: Any]
        )
        #expect(inactiveJSON["cusumThreshold"] == nil)
    }
}
