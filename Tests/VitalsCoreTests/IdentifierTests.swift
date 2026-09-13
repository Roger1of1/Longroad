import Foundation
import Testing
@testable import VitalsCore

@Suite("标识符与打分状态")
struct IdentifierTests {

    @Test("CycleID 按 rawValue 相等")
    func cycleIDEquality() {
        #expect(CycleID("abc") == CycleID("abc"))
        #expect(CycleID("abc") != CycleID("abd"))
    }

    @Test("标识符是透明的 JSON 字符串，不是嵌套对象")
    func identifierEncodesAsBareString() throws {
        let data = try JSONEncoder().encode(CycleID("93845"))
        #expect(String(decoding: data, as: UTF8.self) == "\"93845\"")

        let decoded = try JSONDecoder().decode(SleepID.self, from: Data(#""s-1""#.utf8))
        #expect(decoded.rawValue == "s-1")
    }

    @Test("ScoreState 用 WHOOP 的大写字面量")
    func scoreStateRawValues() {
        #expect(ScoreState.scored.rawValue == "SCORED")
        #expect(ScoreState.pendingScore.rawValue == "PENDING_SCORE")
        #expect(ScoreState.unscorable.rawValue == "UNSCORABLE")
        #expect(ScoreState(rawValue: "SCORED") == .scored)
    }

    @Test("只有 SCORED 才算有分数")
    func isScored() {
        #expect(ScoreState.scored.hasScore)
        #expect(!ScoreState.pendingScore.hasScore)
        #expect(!ScoreState.unscorable.hasScore)
    }
}
