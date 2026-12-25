import Foundation
import Testing
import ModelEngine
@testable import AgeEngine

/// HUNT 常模（Loe 2013 表 2，2026-09-19 对照原文 PDF 核对）。The fitness reference until AgeEngine 3.7.1; since 3.8.0 it is kept for the
/// comparison arithmetic only (`BaselineAgeCalculator.Legacy`), with the same pins. The reference in force is in `FriendNormsTests`.
@Suite("HUNT 常模")
struct HuntNormsTests {

    @Test("表值逐格钉死（Loe 2013 表 2 VO2max mL/kg/min 均值，锚点为十年段中点）")
    func tableValues() {
        let rows = AgeParameters.Norms.Legacy.hunt
        #expect(rows.count == 6)
        #expect(rows.map(\.anchorAge) == [25, 35, 45, 55, 65, 75])
        #expect(rows.map(\.male) == [54.4, 49.1, 47.2, 42.6, 39.2, 35.3])
        #expect(rows.map(\.female) == [43.0, 40.0, 38.4, 34.4, 31.1, 28.3])
    }

    @Test("男高于女：每个锚点与 20…90 逐岁")
    func maleAboveFemale() {
        for row in AgeParameters.Norms.Legacy.hunt {
            #expect(row.male > row.female, "锚点 \(row.anchorAge)")
        }
        for age in stride(from: 20.0, through: 90.0, by: 1.0) {
            #expect(AgeParameters.Norms.Legacy.vo2Max(sex: .male, ageYears: age) > AgeParameters.Norms.Legacy.vo2Max(sex: .female, ageYears: age), "\(age)")
        }
    }

    @Test("随年龄单调下降：25–75 严格递减，全域非增")
    func monotoneDecline() {
        for sex in Sex.allCases {
            var previous = AgeParameters.Norms.Legacy.vo2Max(sex: sex, ageYears: 25)
            for age in stride(from: 26.0, through: 75.0, by: 1.0) {
                let current = AgeParameters.Norms.Legacy.vo2Max(sex: sex, ageYears: age)
                #expect(current < previous, "\(sex) \(age)")
                previous = current
            }
            var last = AgeParameters.Norms.Legacy.vo2Max(sex: sex, ageYears: 0)
            for age in stride(from: 1.0, through: 100.0, by: 1.0) {
                let current = AgeParameters.Norms.Legacy.vo2Max(sex: sex, ageYears: age)
                #expect(current <= last, "\(sex) \(age)")
                last = current
            }
        }
    }

    @Test("锚点处取表值，段内线性插值：40 岁男 48.15、30 岁男 51.75、40 岁女 39.2、52 岁女 35.6")
    func interpolation() {
        #expect(AgeParameters.Norms.Legacy.vo2Max(sex: .male, ageYears: 35) == 49.1)
        #expect(AgeParameters.Norms.Legacy.vo2Max(sex: .female, ageYears: 65) == 31.1)
        // (49.1 + 47.2) / 2
        #expect(isApproximatelyEqual(AgeParameters.Norms.Legacy.vo2Max(sex: .male, ageYears: 40), 48.15, tolerance: 1e-12))
        // (54.4 + 49.1) / 2
        #expect(isApproximatelyEqual(AgeParameters.Norms.Legacy.vo2Max(sex: .male, ageYears: 30), 51.75, tolerance: 1e-12))
        // (40.0 + 38.4) / 2
        #expect(isApproximatelyEqual(AgeParameters.Norms.Legacy.vo2Max(sex: .female, ageYears: 40), 39.2, tolerance: 1e-12))
        // 38.4 + 0.7 × (34.4 − 38.4)
        #expect(isApproximatelyEqual(AgeParameters.Norms.Legacy.vo2Max(sex: .female, ageYears: 52), 35.6, tolerance: 1e-12))
    }

    @Test("每个锚点（含内部锚点）两性别都逐位取表值，不经 y0 + (y1 − y0) × 1 的舍入")
    func everyAnchorReturnsTableValueExactly() {
        for row in AgeParameters.Norms.Legacy.hunt {
            #expect(AgeParameters.Norms.Legacy.vo2Max(sex: .male, ageYears: row.anchorAge) == row.male, "\(row.anchorAge)")
            #expect(AgeParameters.Norms.Legacy.vo2Max(sex: .female, ageYears: row.anchorAge) == row.female, "\(row.anchorAge)")
        }
    }

    @Test("锚点之外不外推：<25 取 20s 值，>75 取 70+ 值")
    func clampedBeyondAnchors() {
        #expect(AgeParameters.Norms.Legacy.hunt.first?.anchorAge == 25 && AgeParameters.Norms.Legacy.hunt.last?.anchorAge == 75)
        #expect(AgeParameters.Norms.Legacy.vo2Max(sex: .male, ageYears: 18) == 54.4)
        #expect(AgeParameters.Norms.Legacy.vo2Max(sex: .female, ageYears: 0) == 43.0)
        #expect(AgeParameters.Norms.Legacy.vo2Max(sex: .male, ageYears: 90) == 35.3)
        #expect(AgeParameters.Norms.Legacy.vo2Max(sex: .female, ageYears: 76) == 28.3)
    }
}
