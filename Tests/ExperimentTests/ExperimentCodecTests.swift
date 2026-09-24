import Foundation
import FocusSession
import Testing
import VitalsCore
@testable import Experiment

@Suite("实验单元的编码约定（.sortedKeys + .secondsSince1970）")
struct ExperimentCodecTests {
    @Test("ExperimentUnit Codable 往返 ==")
    func unitRoundTrip() throws {
        // 计划刚写出的单元（结局全空）与写满结局的单元都往返相等。
        let plan = ExperimentPlanner.plan(sessionID: ExperimentFixture.sessionID, start: ExperimentFixture.start, context: ExperimentFixture.context())
        for unit in plan.units {
            #expect(try ExperimentCodec.decodeUnit(ExperimentCodec.encodeUnit(unit)) == unit)
        }

        var full = try #require(plan.units.dropFirst().first)
        full.effectiveMinutes = 23.5
        full.truncatedByTimeout = false
        full.rating = 4
        full.ratingAt = ExperimentFixture.at(57)
        full.ratingDelayMinutes = 2
        full.ratingSource = .sessionEnd
        full.hrElevationBPM = 6.333333333333333
        full.hrCoverage = 0.8
        full.hrBaselineBPM = 58.5
        full.hrFinalizedAt = ExperimentFixture.at(60 * 30)
        full.walkBeforeSteps = 612
        full.walkAdopted = true
        let data = try ExperimentCodec.encodeUnit(full)
        #expect(try ExperimentCodec.decodeUnit(data) == full)

        // 跳过的单元（skipReason、nil 的 p 与水平）也往返。
        let skipped = try #require(ExperimentPlanner.plan(
            sessionID: ExperimentFixture.sessionID, start: ExperimentFixture.start, context: ExperimentFixture.context(tier: nil, acute: true)
        ).units.last)
        #expect(try ExperimentCodec.decodeUnit(ExperimentCodec.encodeUnit(skipped)) == skipped)

        // 口径：同一值两次编码逐字节相同；日期是 1970 纪元秒；键排序。
        #expect(try ExperimentCodec.encodeUnit(full) == data)
        let text = try #require(String(data: data, encoding: .utf8))
        #expect(text.contains("\"ratingSource\":\"sessionEnd\""))
        let firstUnit = try #require(plan.units.first)
        let firstText = try #require(String(data: try ExperimentCodec.encodeUnit(firstUnit), encoding: .utf8))
        #expect(firstText.contains("\"plannedStart\":1772330400"))     // 1970 纪元秒，不是 Foundation 缺省的 2001 纪元
        let keys = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any]).keys.sorted()
        #expect(text.hasPrefix("{\"\(try #require(keys.first))\""))
    }

    @Test("以因子为键的字典编成按键排序的对象（跨进程逐字节稳定）")
    func factorKeyedDictionaries() throws {
        let modes: [ExperimentFactor: FactorMode] = [.walkLength: .fixedHigh, .readingInterval: .randomized]
        let data = try ExperimentCodec.encode(modes)
        #expect(String(data: data, encoding: .utf8) == "{\"readingInterval\":\"randomized\",\"walkLength\":\"fixedHigh\"}")
        #expect(try ExperimentCodec.decode([ExperimentFactor: FactorMode].self, from: data) == modes)
    }
}
