import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import ActionEngine

private typealias F = ActionDayFixtures
private typealias S = SelectionFixtures

@Suite("决定的编码（事件 detail，CanonicalJSON）")
struct ActionDecisionCodableTests {

    @Test("DailyActionDecision / WeeklyActionDecision Codable 往返 ==；未知动作码解码失败")
    func roundTrip() throws {
        // 覆盖：B（早晚两窗、被挡的候选）、E 巩固句、E 空行（急性）、A 无时窗、带安全降级标记与设备不一致的一条。
        let bedtime = S.decide(S.with([.lateOnset, .sleepDebt]), deviceInconsistent: true)
        let history = S.with([.sleepDebt], through: S.t - 1)
        let yesterday = S.decide(history)
        let consolidation = S.decide(
            history + S.quiet(from: S.t, through: S.t), issued: [yesterday].compactMap(\.issued), yesterday: yesterday, adoption: .adopted
        )
        let acute = S.decide(S.with([.acute, .stepsDrift]))
        let late = S.decide(S.with([.stepsDrift]), decidedAt: S.at(S.t, 13))
        let superseding = DailyActionDecision(
            cycleID: bedtime.cycleID, dayIndex: bedtime.dayIndex, decidedAt: S.at(S.t, 9), action: .hold, chosenSource: nil,
            parameters: .none, variant: 0, consolidatedAfter: nil, legacyText: nil, morning: nil, evening: nil,
            evaluation: bedtime.evaluation, blocked: bedtime.blocked, deviceInconsistent: false,
            engineVersion: ActionEngine.version, libraryTag: ActionEngine.libraryTag, supersedesDecidedAt: bedtime.decidedAt,
            maskedBySystemState: true
        )
        #expect(bedtime.morning != nil && bedtime.evening != nil && !bedtime.blocked.isEmpty)
        #expect(consolidation.consolidatedAfter == .extraSleep && acute.text(.zhHans) == nil && !late.isIssued)

        for decision in [bedtime, consolidation, acute, late, superseding] {
            let data = try S.canonicalJSON(decision)
            let decoded = try S.decoder.decode(DailyActionDecision.self, from: data)
            #expect(decoded == decision)
            #expect(decoded.isIssued == decision.isIssued && decoded.issued == decision.issued)
            // 编码逐位稳定（再编一次同一串）。
            #expect(try S.canonicalJSON(decoded) == data)
        }
        // 裁定 R-A26：「上不了屏」只在为真时编码；选择器给的（nil）不写这个键，旧事件（没有这个键）解出 nil。
        #expect(superseding.isMasked && !bedtime.isMasked)
        #expect(!String(decoding: try S.canonicalJSON(bedtime), as: UTF8.self).contains("maskedBySystemState"))
        #expect(String(decoding: try S.canonicalJSON(superseding), as: UTF8.self).contains(#""maskedBySystemState":true"#))
        for record in [bedtime.issued, consolidation.issued].compactMap({ $0 }) {
            #expect(try S.decoder.decode(IssuedAction.self, from: S.canonicalJSON(record)) == record)
        }

        let weekly = WeeklyActionSelector.decide(
            WeeklyActionInputs(
                weekIndex: 30, deliverAt: S.at(S.t, 20), daysSinceFirstScored: 200, longTermActive: true,
                aerobicDeclines: [.vo2Max, .walkingSpeed], lastQualifiedVO2At: nil, acuteActive: false
            ),
            issued: [IssuedWeeklyAction(weekIndex: 29, variant: 0)]
        )
        let blockedWeekly = WeeklyActionSelector.decide(
            WeeklyActionInputs(
                weekIndex: 30, deliverAt: S.at(S.t, 20), daysSinceFirstScored: 200, longTermActive: true,
                aerobicDeclines: [.vo2Max], lastQualifiedVO2At: nil, acuteActive: true
            ),
            issued: []
        )
        #expect(weekly.action == .weeklyAerobic && weekly.variant == 1 && blockedWeekly.action == nil)
        for decision in [weekly, blockedWeekly] {
            #expect(try S.decoder.decode(WeeklyActionDecision.self, from: S.canonicalJSON(decision)) == decision)
        }
        let sent = IssuedWeeklyAction(weekIndex: 29, variant: 1)
        #expect(try S.decoder.decode(IssuedWeeklyAction.self, from: S.canonicalJSON(sent)) == sent)

        // 未知动作码解码失败：事件里的稳定键不容许悄悄变成别的动作。
        #expect(throws: DecodingError.self) {
            try S.decoder.decode(DailyActionDecision.self, from: Self.replacingAction(in: S.canonicalJSON(bedtime), with: "Z"))
        }
        #expect(throws: DecodingError.self) {
            try S.decoder.decode(WeeklyActionDecision.self, from: Self.replacingAction(in: S.canonicalJSON(weekly), with: "X"))
        }
        #expect(throws: DecodingError.self) {
            try S.decoder.decode(BlockReason.self, from: Data(#""tooSoon""#.utf8))
        }
        // 对照：换成已知的码能解（说明失败确实来自未知码）。
        let known = try S.decoder.decode(DailyActionDecision.self, from: Self.replacingAction(in: S.canonicalJSON(bedtime), with: "C"))
        #expect(known.action == .extraSleep)
    }

    /// 把顶层 `action` 字段换成 `code`。
    static func replacingAction(in data: Data, with code: String) throws -> Data {
        var object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        object["action"] = code
        return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
    }
}
