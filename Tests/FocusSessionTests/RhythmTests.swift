import Foundation
import Testing
import VitalsCore
@testable import FocusSession

@Suite("节奏表（规格 10.5）")
struct RhythmTests {
    @Test("节奏表四档", arguments: [
        (StatusTier.go, 50, 5),
        (StatusTier.steady, 40, 5),
        (StatusTier.care, 30, 10),
        (StatusTier.recover, 25, 10),
    ])
    func standardRhythmByTier(tier: StatusTier, reading: Int, walking: Int) {
        let rhythm = Rhythm.standard(for: tier)
        #expect(rhythm.readingMinutes == reading)
        #expect(rhythm.walkingMinutes == walking)
    }

    @Test("状态档缺失取 Steady")
    func nilTierIsSteady() {
        #expect(Rhythm.standard(for: nil) == FocusConstants.Rhythms.steady)
        #expect(Rhythm.standard(for: nil) == Rhythm(readingMinutes: 40, walkingMinutes: 5))
    }

    @Test("锚点：Go 50/5 与 Recover 25/10 互不相同、Recover 读段更短走动更长")
    func anchorsAreOrdered() {
        let flat = Rhythm.standard(for: .go)
        let steep = Rhythm.standard(for: .recover)
        #expect(flat.readingMinutes > steep.readingMinutes)
        #expect(flat.walkingMinutes < steep.walkingMinutes)
    }

    @Test("自定义节奏原样保留（设置页 / 阶段 4 注入）")
    func customRhythm() {
        let rhythm = Rhythm(readingMinutes: 25, walkingMinutes: 5)
        #expect(rhythm.readingDuration == 25 * 60)
        #expect(rhythm.walkingDuration == 5 * 60)
    }

    @Test("A session's pairs: the first stretch as long as the button said, every other stretch and every walk the rhythm's own")
    func pairsOpenWithWhatTheButtonSaid() {
        let steep = FocusConstants.Rhythms.recover
        #expect(steep.pairs(3, firstReadingMinutes: 40) == [Rhythm(readingMinutes: 40, walkingMinutes: 10), steep, steep])
        #expect(steep.pairs(3, firstReadingMinutes: nil) == [steep, steep, steep], "no button named one")
        #expect(steep.pairs(1, firstReadingMinutes: 40) == [Rhythm(readingMinutes: 40, walkingMinutes: 10)])
    }

    @Test("解码到 0 分钟抛错而不是崩溃")
    func decodingRejectsZero() throws {
        let data = try #require("{\"readingMinutes\":0,\"walkingMinutes\":5}".data(using: .utf8))
        #expect(throws: DecodingError.self) {
            _ = try JSONDecoder().decode(Rhythm.self, from: data)
        }
    }
}
