import Foundation
import Testing
@testable import FocusSession

@Suite("自评（规格 10.5）")
struct SelfRatingTests {
    @Test("自评只接受 1…5")
    func acceptsOnlyOneToFive() {
        #expect(SelfRating(rawValue: 0) == nil)
        #expect(SelfRating(rawValue: 6) == nil)
        #expect(SelfRating(rawValue: -3) == nil)
        for value in 1...5 {
            #expect(SelfRating(rawValue: value)?.rawValue == value)
        }
        #expect(FocusConstants.ratingRange == 1...5)
    }

    @Test("解码范围外抛错、编码为裸整数")
    func codable() throws {
        let encoded = try JSONEncoder().encode(SelfRating(rawValue: 4))
        #expect(String(decoding: encoded, as: UTF8.self) == "4")
        let bad = try #require("6".data(using: .utf8))
        #expect(throws: DecodingError.self) {
            _ = try JSONDecoder().decode(SelfRating.self, from: bad)
        }
        let good = try #require("2".data(using: .utf8))
        #expect(try JSONDecoder().decode(SelfRating.self, from: good) == SelfRating(rawValue: 2))
    }
}
