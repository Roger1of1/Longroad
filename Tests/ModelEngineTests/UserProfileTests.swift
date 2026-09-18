import Foundation
import Testing
@testable import ModelEngine

@Suite("用户画像")
struct UserProfileTests {

    @Test("UserProfile Codable 往返后相等，含 nil 与非 nil 周期长度")
    func codableRoundTrip() throws {
        let withCycle = UserProfile(
            sex: .female, ageYears: 42.5, isRegularlyTrained: true, menstrualCycleLengthDays: 29
        )
        let withoutCycle = UserProfile(
            sex: .male, ageYears: 58, isRegularlyTrained: false, menstrualCycleLengthDays: nil
        )
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        let decodedWithCycle = try decoder.decode(UserProfile.self, from: try encoder.encode(withCycle))
        let decodedWithoutCycle = try decoder.decode(UserProfile.self, from: try encoder.encode(withoutCycle))
        #expect(decodedWithCycle == withCycle)
        #expect(decodedWithCycle.menstrualCycleLengthDays == 29)
        #expect(decodedWithoutCycle == withoutCycle)
        #expect(decodedWithoutCycle.menstrualCycleLengthDays == nil)
    }

    @Test("Sex 原始值为 female / male，CaseIterable 顺序固定，未知字符串解析为 nil")
    func sexRawValues() {
        #expect(Sex.female.rawValue == "female")
        #expect(Sex.male.rawValue == "male")
        #expect(Sex.allCases == [.female, .male])
        #expect(Sex(rawValue: "other") == nil)
    }
}
