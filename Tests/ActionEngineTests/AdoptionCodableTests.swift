import Foundation
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures
private typealias S = SelectionFixtures

@Suite("采纳与校准的编码（事件 detail 与 App Group 状态，CanonicalJSON）")
struct AdoptionCodableTests {

    @Test("ActionAdoption / TriggerCalibrationState / TriggerCalibrationRun Codable 往返；State 缺键解出 initial")
    func roundTrip() throws {
        let daily = ActionAdoption(
            cycleID: "cycle-100", weekIndex: nil, action: .walk, outcome: .adopted,
            evidence: ["walkMinutes": 25, "adoptedWalkMinutes": 30, "stepsWindowToday": .nan], evaluatedAt: S.at(S.t, 22)
        )
        let weekly = ActionAdoption(
            cycleID: nil, weekIndex: 30, action: .weeklyAerobic, outcome: .unassessable, evidence: [:],
            evaluatedAt: S.at(S.t + 7, 20)
        )
        // 非有限的量不入判据（JSON 编不了，也不是可复盘的量）。
        #expect(daily.evidence == ["walkMinutes": 25, "adoptedWalkMinutes": 30])
        for adoption in [daily, weekly] {
            let data = try S.canonicalJSON(adoption)
            let decoded = try S.decoder.decode(ActionAdoption.self, from: data)
            #expect(decoded == adoption)
            #expect(try S.canonicalJSON(decoded) == data)
        }
        // 判据量按键排序编码：逐字节可复现。
        let dailyJSON = String(decoding: try S.canonicalJSON(daily), as: UTF8.self)
        #expect(dailyJSON.contains(#""evidence":{"adoptedWalkMinutes":30,"walkMinutes":25}"#))

        let days = F.series(0...90) { index, draft in
            draft.steps = [20, 21].contains(index) ? 3_000 : 9_000
        }
        let (state, run) = TriggerCalibrator.calibrate(days: days, firstScoredDayIndex: 10, ageYears: 40, revised: [])
        let stateData = try S.canonicalJSON(state)
        let runData = try S.canonicalJSON(run)
        #expect(try S.decoder.decode(TriggerCalibrationState.self, from: stateData) == state)
        #expect(try S.decoder.decode(TriggerCalibrationRun.self, from: runData) == run)
        #expect(try S.canonicalJSON(S.decoder.decode(TriggerCalibrationRun.self, from: runData)) == runData)
        #expect(run.state == state, "落下的事件即状态的来源：被杀在「落事件」与「存状态」之间，照事件恢复")
        // R-A25 的口径标记：nil 不编码（旧事件与旧状态逐位不变），标上后往返相等、状态跟着带上。
        #expect(!String(decoding: runData, as: UTF8.self).contains("countsUnsettledRows"))
        let marked = run.countingUnsettledRows()
        #expect(try S.decoder.decode(TriggerCalibrationRun.self, from: S.canonicalJSON(marked)) == marked)
        #expect(marked.state.countsUnsettledRows == true && marked.state.thresholds == state.thresholds)
        #expect(try S.decoder.decode(TriggerCalibrationState.self, from: S.canonicalJSON(marked.state)) == marked.state)
        // `[TriggerSource: …]` 编成以 rawValue 为键的对象（不是随哈希种子变序的 [键, 值, …] 数组）；窗编成 [首, 末]。
        let stateJSON = String(decoding: stateData, as: UTF8.self)
        #expect(stateJSON.contains(#""outcomes":{"behaviorAge":"calibrated","microlifeDip":"calibrated"}"#))
        #expect(String(decoding: runData, as: UTF8.self).contains(#""window":[10,69]"#))

        // 缺键解出 initial：整个 `{}`；只有首个打分日时其余取初值。
        #expect(TriggerCalibrationState.initial == TriggerCalibrationState(firstScoredDayIndex: nil, thresholds: .spec, outcomes: [:]))
        #expect(try S.decoder.decode(TriggerCalibrationState.self, from: Data("{}".utf8)) == .initial)
        let partial = try S.decoder.decode(TriggerCalibrationState.self, from: Data(#"{"firstScoredDayIndex":12}"#.utf8))
        #expect(partial == TriggerCalibrationState(firstScoredDayIndex: 12, thresholds: .spec, outcomes: [:]))
        // 未知的结果码解码失败（事件里的稳定键）。
        #expect(throws: DecodingError.self) {
            try S.decoder.decode(CalibrationOutcome.self, from: Data(#""tooFew""#.utf8))
        }
        #expect(throws: DecodingError.self) {
            try S.decoder.decode(TriggerCalibrationState.self, from: Data(#"{"outcomes":{"behaviorAge":"tooFew"}}"#.utf8))
        }
    }
}
