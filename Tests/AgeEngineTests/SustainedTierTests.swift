import Foundation
import ModelEngine
import Testing
import VitalsCore
@testable import AgeEngine

/// 阶段 7 Task 16（AgeEngine 3.6.0，裁定 R-P7-26、R-P7-H3、R-P7-H6）：档位读引擎的持续带；旧输出退回逐日带；急性不经滞回；
/// 翻档与段长的计数口径（Z 表与 lr-inspect 共用）。
@Suite("持续档（AgeEngine 3.6.0）与档位稳定性计数")
struct SustainedTierTests {

    private let rho = AgeParameters.Status.defaultIntraCorrelation
    private static let positions: [BandPosition] = [.below, .within, .above, .unavailable]

    @Test("档位读 sustainedBand：逐日在带下、持续带仍在带内 → Steady；rawTier 仍按逐日带给 Care；evaluate 与 tier(output:) 一致")
    func tierReadsSustainedBand() {
        let output = makeOutput(band: .below, sustainedBand: .within)
        #expect(StatusItem.tier(output: output, isScored: true) == .steady)
        #expect(StatusItem.rawTier(output: output, isScored: true) == .care)
        #expect(StatusItem.evaluate(output: output, row: makeRow(), intraCorrelation: rho).tier == .steady)
        let unavailable = makeOutput(band: .unavailable, sustainedBand: .unavailable)
        #expect(StatusItem.tier(output: unavailable, isScored: true) == nil)
    }

    @Test("sustainedBand 为 nil（ModelEngine 2.13.0 之前的输出、替身）→ 退回逐日带，与 3.5.0 相同", arguments: positions)
    func nilFallsBackToBand(_ band: BandPosition) {
        let output = makeOutput(band: band, sustainedBand: nil)
        #expect(StatusItem.tier(output: output, isScored: true) == StatusItem.rawTier(output: output, isScored: true))
        #expect(StatusItem.tier(output: output, isScored: true) == StatusItem.tier(
            band: band, acuteIsYellow: false, cusumIsRed: false, labels: [], isScored: true
        ))
    }

    @Test("急性黄 / 确认红 → Recover 立即，不经滞回（持续带在带上也一样）；黄一结束当天就回到持续档")
    func acuteBypassesHysteresis() {
        let yellow = makeOutput(band: .above, sustainedBand: .above, acuteIsYellow: true)
        let red = makeOutput(band: .within, sustainedBand: .above, cusumIsRed: true)
        #expect(StatusItem.tier(output: yellow, isScored: true) == .recover)
        #expect(StatusItem.tier(output: red, isScored: true) == .recover)
        let after = makeOutput(band: .above, sustainedBand: .above)
        #expect(StatusItem.tier(output: after, isScored: true) == .go)
    }

    @Test("3.6.0 在持续带 = 逐日带（(m, n) = (0, 1) 的输出）上与 3.5.0 逐位相同：四档全表 × 急性 × 标签 × 打分，年数也不变")
    func matchesThreePointFiveWhenBandsAgree() {
        let labelSets: [Set<ContextLabel>] = [[], [.travel], [.exogenous, .training]]
        for band in Self.positions {
            for (yellow, red) in [(false, false), (true, false), (false, true)] {
                for labels in labelSets {
                    for scored in [true, false] {
                        let output = makeOutput(
                            hrvDeviation: 0.12, labels: labels, band: band, sustainedBand: band, acuteIsYellow: yellow, cusumIsRed: red
                        )
                        let row = makeRow(isScored: scored, labels: labels)
                        // 3.5.0 的 evaluate：同一年数、四档按逐日带取。
                        let legacyTier = StatusItem.tier(
                            band: band, acuteIsYellow: yellow, cusumIsRed: red, labels: labels, isScored: scored
                        )
                        let adjustment = StatusItem.evaluate(output: output, row: row, intraCorrelation: rho)
                        if scored, labels.isDisjoint(with: AgeParameters.Status.unavailableLabels) {
                            #expect(adjustment == StatusAdjustment(
                                years: StatusItem.adjustmentYears(output: output, row: row, intraCorrelation: rho), tier: legacyTier
                            ))
                        } else {
                            #expect(adjustment == .unavailable)
                        }
                    }
                }
            }
        }
    }

    @Test("Z 表的计数口径（手算序列）：翻档跳过缺档日、与上一个有档日比；段长只数有档日；看到的 Care→Go 隔着缺档日也算，相邻口径不算")
    func stabilityCounting() {
        let tiers: [StatusTier?] = [
            .steady, .steady, nil, .steady,   // 缺档日不打断：Steady 段 3 天
            .care, .care, nil, nil, .go,       // Care 段 2 天；隔着缺档日 Care → Go（看到的算、相邻不算）
            .recover, .go,                     // 急性进出各算一次翻档
            .care, .go,                        // 相邻 Care → Go
            nil,
        ]
        let stability = StatusTierStability(tiers: tiers)
        #expect(stability.tieredDays == 10)
        #expect(stability.flips == 6)   // S→C、C→G、G→R、R→G、G→C、C→G
        #expect(stability.segments.map(\.tier) == [.steady, .care, .go, .recover, .go, .care, .go])
        #expect(stability.segmentLengths() == [3, 2, 1, 1, 1, 1, 1])
        #expect(stability.segmentLengths(of: .care) == [2, 1])
        #expect(stability.careToGo == 2)
        #expect(stability.careToGoAdjacent == 1)
        #expect(StatusTierStability(tiers: []).flips == 0 && StatusTierStability(tiers: [nil, nil]).segments.isEmpty)
    }
}
