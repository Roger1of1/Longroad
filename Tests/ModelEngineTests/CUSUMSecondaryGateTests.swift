import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 确认层次要通道门（ModelEngine 2.2.0；控制者 2026-09-24 按 `docs/replay-results.md` 第 5 节第 1 条裁定）：
/// 连续两夜越阈（确认成立）时，还要当夜或前 2 夜里呼吸率或皮温的基线 z ≥ 2 才报红；门不开就不报、不清零，统计量照常累积，
/// 输出 `cusumGateWithheld` 记下这一夜；两个通道在这 3 夜里都没有 z 时另记一条 `cusum.secondaryGateUnassessable` 降级。
///
/// 夹具：`makeSyntheticRows(days: 120, seed: 13)` 第 100 夜只抬 RHR 到 70 bpm（z ≈ 20；与 `phiEstimateUsesClippedResidualsButCUSUMDoesNot`
/// 同一夹具：睡眠结构不变 → 不进 R1、无标签、无改标）。S₁₀₀ ≈ 19.5 当夜首次越阈，此后残差 |z| ≈ 1 以内，S 每夜至多降 ≈ 1.5，
/// 到第 110 夜仍远在 h（≈ 2）之上——每一夜都是「确认成立」，报不报红只看门。
@Suite("确认层次要通道门（ModelEngine 2.2.0）")
struct CUSUMSecondaryGateTests {

    private let profile = UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    private let seed: UInt64 = 20_260_918
    private let simulations = 500

    private func replay(_ rows: [FeatureRow]) -> (snapshot: EngineSnapshot, outputs: [DailyEngineOutput]) {
        EngineRunner.replay(rows: rows, profile: profile, seed: seed, calibrationSimulations: simulations)
    }

    /// 第 100 夜 RHR 70 bpm，其余平静。
    private func spikedRows() -> [FeatureRow] {
        makeSyntheticRows(days: 120, seed: 13).editing(100) { $0.sleepRHR = 70 }
    }

    /// 第 `day` 夜呼吸率 +2.0 rpm（z ≈ 7.5 ≥ 2），其余通道不动：单夜不构成 R2（RHR 未升高）也不是热夜（皮温未升高）。
    private func elevatingRespiratoryRate(_ rows: [FeatureRow], at day: Int) -> [FeatureRow] {
        rows.editing(day) { $0.respiratoryRate = $0.respiratoryRate.map { $0 + 2.0 } }
    }

    @Test("RHR 单通道升高、呼吸率与皮温平静：确认成立但门关——不报红、不写 lastRedDay、统计量不清零、逐夜记 cusumGateWithheld")
    func singleChannelRiseIsWithheld() throws {
        let result = replay(spikedRows())
        let outputs = result.outputs
        let threshold = try #require(result.snapshot.calibration).threshold

        #expect(outputs[100].acute == .none)
        #expect(outputs[100].labels.isEmpty)
        #expect(outputs[100].cusumStatistic > threshold)
        #expect(outputs[100].cusumGateWithheld == false)          // 首次越阈，确认还没成立
        for day in 101...110 {
            #expect(outputs[day].cusumStatistic > threshold, "第 \(day) 夜")
            #expect(outputs[day].cusumIsRed == false, "第 \(day) 夜")
            #expect(outputs[day].cusumGateWithheld == true, "第 \(day) 夜")
            // 呼吸率与皮温都有 z（只是 < 2）：门是「证据不足」，不是「无从判定」，不记降级。
            #expect(!outputs[day].degradations.map(\.key).contains("cusum.secondaryGateUnassessable"), "第 \(day) 夜")
        }
        // 不清零：若按红色清零，第 102 夜的统计量只剩 z − 0.5 < 2。
        #expect(outputs[102].cusumStatistic > outputs[101].cusumStatistic - 2)
        #expect(result.snapshot.acute.lastRedDay == nil)
        #expect(outputs.allSatisfy { !$0.cusumIsRed })
    }

    @Test("门一开就报：第 105 夜呼吸率 z ≥ 2 → 当夜红、写 lastRedDay、清零；此前 101…104 被门挡下")
    func gateOpensOnSecondaryEvidence() throws {
        let rows = elevatingRespiratoryRate(spikedRows(), at: 105)
        let result = replay(rows)
        let outputs = result.outputs

        #expect(outputs[105].baselineZ[.respiratoryRate].map { $0 >= 2 } == true)
        #expect(outputs[105].acute == .none)                       // 单夜呼吸率：不是 R2，也不是热夜
        for day in 101...104 {
            #expect(outputs[day].cusumIsRed == false, "第 \(day) 夜")
            #expect(outputs[day].cusumGateWithheld == true, "第 \(day) 夜")
        }
        #expect(outputs[105].cusumIsRed == true)
        #expect(outputs[105].cusumGateWithheld == false)
        #expect(result.snapshot.acute.lastRedDay == 105)
        // 红色后清零（一次事件报一次）：第 106 夜从 0 起步，不越阈、也就谈不上门。
        #expect(outputs[106].cusumIsRed == false)
        #expect(outputs[106].cusumGateWithheld == false)
    }

    @Test("门回看当夜与前 2 夜：第 99 夜的呼吸率证据在第 101 夜仍有效（报红）；第 98 夜的已过期（挡下）")
    func gateLooksBackTwoNights() throws {
        let fresh = replay(elevatingRespiratoryRate(spikedRows(), at: 99)).outputs
        #expect(fresh[99].baselineZ[.respiratoryRate].map { $0 >= 2 } == true)
        #expect(fresh[100].cusumIsRed == false)                    // 首次越阈
        #expect(fresh[101].cusumIsRed == true)                     // 窗 99…101 含第 99 夜

        let stale = replay(elevatingRespiratoryRate(spikedRows(), at: 98)).outputs
        #expect(stale[98].baselineZ[.respiratoryRate].map { $0 >= 2 } == true)
        #expect(stale[101].cusumIsRed == false)                    // 窗 99…101 不含第 98 夜
        #expect(stale[101].cusumGateWithheld == true)
    }

    @Test("两个次要通道在 3 夜里都没有 z（缺观测）：门关，记 cusum.secondaryGateUnassessable；有一夜有 z 就不记")
    func unassessableGateIsRecorded() throws {
        var rows = spikedRows()
        for day in 99...101 {
            rows = rows.editing(day) { row in
                row.respiratoryRate = nil
                row.skinTemp = nil
            }
        }
        let outputs = replay(rows).outputs
        #expect(outputs[101].baselineZ[.respiratoryRate] == nil)
        #expect(outputs[101].baselineZ[.skinTemp] == nil)
        #expect(outputs[101].cusumIsRed == false)
        #expect(outputs[101].cusumGateWithheld == true)
        #expect(outputs[101].degradations.map(\.key).contains("cusum.secondaryGateUnassessable"))
        // 第 102 夜的窗 100…102 里第 102 夜有 z（< 2）：挡下但不是「无从判定」。
        #expect(outputs[102].cusumGateWithheld == true)
        #expect(!outputs[102].degradations.map(\.key).contains("cusum.secondaryGateUnassessable"))
    }

    @Test("门的记忆在快照里：重放到第 110 天 == 重放到第 101 天再 advance（跨过门关与门开）")
    func gateMemoryIsIncremental() {
        let rows = elevatingRespiratoryRate(spikedRows(), at: 103)
        let full = replay(rows)
        var partial = replay(Array(rows[0...101])).snapshot
        var tail: [DailyEngineOutput] = []
        for t in 102...110 {
            tail.append(EngineRunner.advance(&partial, rows: rows, at: t))
        }
        #expect(tail == Array(full.outputs[102...110]))
        #expect(full.outputs[103].cusumIsRed == true)
        var truncated = replay(Array(rows[0...110])).snapshot
        #expect(truncated == partial)
        // 第 103 夜的证据写进快照，重置检测器不丢（门看的是日历上的 3 夜，不是检测器的连续段）。
        truncated.resetDetectors()
        #expect(truncated.lastSecondaryElevatedDay == 103)
    }

    /// 核验补充：生产的增量路径每次运行把快照编码落库、下次解码续跑（`EngineService`）。门的记忆两个字段走合成的 Codable，
    /// 这里逐日「编码 → 解码 → advance」，必须与一次全量逐位相同。两个夹具：
    /// - 第 103 夜呼吸率升高：跨过门关（101、102 挡下）、门开（103 红、清零）与之后的平静夜；
    /// - 第 99 夜呼吸率升高：第 101 夜的红**只**靠两次往返之前记下的证据（记忆丢了就是挡下）。
    @Test("门的记忆经 JSON 往返逐日续跑（跨门关、门开、清零、跨夜的证据）== 全量 replay：输出与终态快照逐位相同")
    func gateMemorySurvivesJSONRoundTripEachDay() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        for evidenceDay in [103, 99] {
            let rows = elevatingRespiratoryRate(spikedRows(), at: evidenceDay)
            let full = replay(rows)
            var snapshot = replay(Array(rows[0...97])).snapshot
            var tail: [DailyEngineOutput] = []
            for t in 98..<rows.count {
                snapshot = try decoder.decode(EngineSnapshot.self, from: encoder.encode(snapshot))
                let output = EngineRunner.advance(&snapshot, rows: rows, at: t)
                tail.append(try decoder.decode(DailyEngineOutput.self, from: encoder.encode(output)))
            }
            #expect(tail == Array(full.outputs[98...]), "证据在第 \(evidenceDay) 夜")
            #expect(snapshot == full.snapshot, "证据在第 \(evidenceDay) 夜")
            #expect(full.snapshot.lastSecondaryElevatedDay == evidenceDay)
        }
        // 夹具确实跨过了这几种夜。
        let late = replay(elevatingRespiratoryRate(spikedRows(), at: 103)).outputs
        #expect(late[101].cusumGateWithheld && late[102].cusumGateWithheld && late[103].cusumIsRed)
        let early = replay(elevatingRespiratoryRate(spikedRows(), at: 99)).outputs
        #expect(early[101].cusumIsRed && early[101].baselineZ[.respiratoryRate].map { $0 < 2 } == true)
    }

    @Test("2.1.0 的快照与输出 JSON（没有门的键）照样解得开：记忆为 nil、cusumGateWithheld 为 false")
    func legacyJSONDecodes() throws {
        let result = replay(Array(spikedRows()[0..<60]))
        let encoder = JSONEncoder()
        var snapshotJSON = try #require(
            JSONSerialization.jsonObject(with: encoder.encode(result.snapshot)) as? [String: Any]
        )
        snapshotJSON.removeValue(forKey: "lastSecondaryElevatedDay")
        snapshotJSON.removeValue(forKey: "lastSecondaryAssessedDay")
        let snapshot = try JSONDecoder().decode(
            EngineSnapshot.self, from: JSONSerialization.data(withJSONObject: snapshotJSON)
        )
        #expect(snapshot.lastSecondaryElevatedDay == nil)
        #expect(snapshot.lastSecondaryAssessedDay == nil)

        var outputJSON = try #require(
            JSONSerialization.jsonObject(with: encoder.encode(result.outputs[59])) as? [String: Any]
        )
        outputJSON.removeValue(forKey: "cusumGateWithheld")
        let output = try JSONDecoder().decode(
            DailyEngineOutput.self, from: JSONSerialization.data(withJSONObject: outputJSON)
        )
        #expect(output.cusumGateWithheld == false)
    }
}
