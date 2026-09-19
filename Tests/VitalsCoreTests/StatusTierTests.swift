import Foundation
import Testing
@testable import VitalsCore

/// 阶段 3 Task 5 的 VitalsCore 文件（先于 Task 4 落）：四档编码与 Codable 往返。
@Suite("StatusTier")
struct StatusTierTests {

    @Test("四档 rawValue 0–3，顺序固定，Codable 以整数编码")
    func rawValuesAndCodable() throws {
        #expect(StatusTier.allCases.map(\.rawValue) == [0, 1, 2, 3])
        #expect(StatusTier.allCases == [.recover, .care, .steady, .go])
        let data = try JSONEncoder().encode(StatusTier.allCases)
        #expect(String(data: data, encoding: .utf8) == "[0,1,2,3]")
        #expect(try JSONDecoder().decode([StatusTier].self, from: data) == StatusTier.allCases)
        #expect(StatusTier.recover.rawValue < StatusTier.go.rawValue)
    }
}
