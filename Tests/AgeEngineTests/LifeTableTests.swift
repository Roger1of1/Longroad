import Foundation
import Testing
import ModelEngine
@testable import AgeEngine

/// 寿命表（规格 6.6「RLE 取用户所在地寿命表」）：内置资源、插值、越界、抛错、Codable。
@Suite("LifeTable")
struct LifeTableTests {

    @Test("内置五个区域都能加载，年龄网格 0, 5, …, 85，两性别等长")
    func bundledRegionsLoad() throws {
        #expect(LifeTable.bundledRegions == ["CN", "GB", "JP", "US", "WORLD"])
        for region in AgeParameters.Microlife.LifeTables.regions {
            let table = try LifeTable.bundled(region: region)
            #expect(table.region == region)
            #expect(table.ages == Array(stride(from: 0, through: 85, by: 5)))
            #expect(table.maleRemaining.count == table.ages.count)
            #expect(table.femaleRemaining.count == table.ages.count)
        }
    }

    @Test("找不到区域抛错")
    func unknownRegionThrows() {
        #expect(throws: LifeTableError.regionNotFound("XX")) { try LifeTable.bundled(region: "XX") }
        #expect(throws: LifeTableError.regionNotFound("")) { try LifeTable.bundled(region: "") }
        // 回退区域一定存在
        #expect(throws: Never.self) { try LifeTable.bundled(region: LifeTable.fallbackRegion) }
    }

    @Test("寿命表插值单调且女性不低于男性——每 5 岁点检查，五个区域")
    func monotoneAndFemaleAtLeastMale() throws {
        for region in AgeParameters.Microlife.LifeTables.regions {
            let table = try LifeTable.bundled(region: region)
            var previousMale = Double.infinity
            var previousFemale = Double.infinity
            for age in stride(from: 5, through: 85, by: 5) {
                let male = table.remainingLifeExpectancy(sex: .male, ageYears: Double(age))
                let female = table.remainingLifeExpectancy(sex: .female, ageYears: Double(age))
                #expect(male < previousMale, "\(region) 男 \(age) 岁不单调")
                #expect(female < previousFemale, "\(region) 女 \(age) 岁不单调")
                #expect(female >= male, "\(region) \(age) 岁女性低于男性")
                previousMale = male
                previousFemale = female
            }
        }
    }

    @Test("线性插值：GB 男 37.5 岁 = (e35 + e40)/2；节点取节点值；越界取端值")
    func interpolationAndClamping() throws {
        let gb = try LifeTable.bundled(region: "GB")
        #expect(gb.remainingLifeExpectancy(sex: .male, ageYears: 35) == 44.34)
        #expect(gb.remainingLifeExpectancy(sex: .male, ageYears: 40) == 39.62)
        #expect(isApproximatelyEqual(gb.remainingLifeExpectancy(sex: .male, ageYears: 37.5), 41.98, tolerance: 1e-9))
        #expect(isApproximatelyEqual(gb.remainingLifeExpectancy(sex: .female, ageYears: 36), 47.62 + (42.79 - 47.62) * 0.2, tolerance: 1e-9))
        // 越界取端值：0 岁以下不存在（precondition），85+ 取 85 的值
        #expect(gb.remainingLifeExpectancy(sex: .male, ageYears: 85) == 5.35)
        #expect(gb.remainingLifeExpectancy(sex: .male, ageYears: 97) == 5.35)
        #expect(gb.remainingLifeExpectancy(sex: .female, ageYears: 0) == 81.93)
    }

    @Test("WHO GHE 2021 取数校验：GB 男 35 岁 e35 ≈ 45（Spiegelhalter 的英国口径）；WORLD 与 CN 男 35 岁分别约 38.5 / 41.4")
    func whoSpotChecks() throws {
        #expect(isApproximatelyEqual(try LifeTable.bundled(region: "GB").remainingLifeExpectancy(sex: .male, ageYears: 35), 45, tolerance: 1.5))
        #expect(isApproximatelyEqual(try LifeTable.bundled(region: "WORLD").remainingLifeExpectancy(sex: .male, ageYears: 35), 38.54, tolerance: 1e-9))
        #expect(isApproximatelyEqual(try LifeTable.bundled(region: "CN").remainingLifeExpectancy(sex: .male, ageYears: 35), 41.43, tolerance: 1e-9))
        #expect(isApproximatelyEqual(try LifeTable.bundled(region: "JP").remainingLifeExpectancy(sex: .female, ageYears: 0), 87.16, tolerance: 1e-9))
    }

    @Test("Codable 往返后相等；坏 payload（不等长 / 年龄非升序 / 非正值）解码抛错")
    func codable() throws {
        let table = LifeTable(region: "T", ages: [0, 35, 85], maleRemaining: [80, 45, 5], femaleRemaining: [84, 48, 6])
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(table)
        #expect(try JSONDecoder().decode(LifeTable.self, from: data) == table)

        let mismatched = Data(#"{"ages":[0,35],"femaleRemaining":[84,48,6],"maleRemaining":[80,45],"region":"T"}"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(LifeTable.self, from: mismatched) }
        let unsorted = Data(#"{"ages":[0,85,35],"femaleRemaining":[84,48,6],"maleRemaining":[80,45,5],"region":"T"}"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(LifeTable.self, from: unsorted) }
        let nonPositive = Data(#"{"ages":[0,35,85],"femaleRemaining":[84,48,6],"maleRemaining":[80,45,0],"region":"T"}"#.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(LifeTable.self, from: nonPositive) }
    }
}
