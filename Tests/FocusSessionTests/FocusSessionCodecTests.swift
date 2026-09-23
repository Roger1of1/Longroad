import Foundation
import Testing
import VitalsCore
@testable import FocusSession

/// `FocusSessionCodec` 的两列改为 `CanonicalJSON` 的薄包装后字节不变；事件 detail 的口径（Foundation 默认）不跟着改。
@Suite("会话编码：逐字节不变")
struct FocusSessionCodecTests {

    private static let segments = [
        Segment(kind: .reading, start: FocusFixture.start, end: FocusFixture.at(40.5)),
        Segment(kind: .walking, start: FocusFixture.at(40.5), end: FocusFixture.at(45.25)),
    ]
    private static let cost = FocusCost(elevationBPM: 7.1, slopePer10Min: -0.35, recoveryMinutes: 4, seatedMinutes: 85, hrCoverage: 0.75)

    @Test("段表与成本：与改前的编码器配置（.sortedKeys + .secondsSince1970）逐字节相同，改前的字节照样解得开")
    func columnsMatchLegacyEncoder() throws {
        // 改前 `FocusSessionCodec` 的配置，原样抄一份。
        let legacyEncoder = JSONEncoder()
        legacyEncoder.outputFormatting = [.sortedKeys]
        legacyEncoder.dateEncodingStrategy = .secondsSince1970

        let legacySegments = try legacyEncoder.encode(Self.segments)
        #expect(try FocusSessionCodec.encodeSegments(Self.segments) == legacySegments)
        #expect(try FocusSessionCodec.decodeSegments(legacySegments) == Self.segments)

        let legacyCost = try legacyEncoder.encode(Self.cost)
        #expect(try FocusSessionCodec.encodeCost(Self.cost) == legacyCost)
        #expect(try FocusSessionCodec.decodeCost(legacyCost) == Self.cost)
    }

    @Test("事件 detail 仍是 Foundation 默认口径：日期是 2001 纪元秒，默认解码器解得开")
    func logEntryKeepsFoundationDefault() throws {
        let entry = FocusLogEntry(sessionID: FocusFixture.id, at: FocusFixture.at(95), payload: .ended(.user))
        let data = try FocusSessionCodec.encodeLogEntry(entry)
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(object["at"] as? Double == entry.at.timeIntervalSinceReferenceDate)
        #expect(try JSONDecoder().decode(FocusLogEntry.self, from: data) == entry)
        #expect(try FocusSessionCodec.decodeLogEntry(try JSONEncoder().encode(entry)) == entry)
    }
}
