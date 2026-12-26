import Foundation
import Testing
import VitalsCore
@testable import FocusSession

/// Until 25 December 2026 several of these also read the sentence made of the measures ("心率略高，起身后落得快"). The sentence says only how long the
/// session was now (`SentenceTests`), so they check the measures themselves; the end sheet's words for them are in `SessionEndFactsTests`.
@Suite("专注成本四量（规格 10.5）")
struct CostTests {
    let base = 60.0

    /// Go 会话在 `endMinutes` 由用户结束。
    func session(endedAt endMinutes: Double) -> FocusSessionState {
        var state = FocusFixture.reading(tier: .go)
        FocusSessionMachine.end(&state, at: FocusFixture.at(endMinutes), reason: .user)
        return state
    }

    @Test("成本：高多少 = 会话内心率桶均值 − HR_base", arguments: [(65.0, 5.0), (66.0, 6.0), (75.0, 15.0), (76.0, 16.0)])
    func elevation(hr: Double, elevation: Double) throws {
        let state = session(endedAt: 95)
        let cost = FocusCostCalculator.cost(session: state, buckets: FocusFixture.constantBuckets(count: 19, hr: hr), baseline: base, until: FocusFixture.at(95))
        let value = try #require(cost.elevationBPM)
        #expect(isApproximatelyEqual(value, elevation, tolerance: 1e-9))
        #expect(cost.seatedMinutes == 90)
        #expect(cost.hrCoverage == 1)
        // 常量心率：斜率 0。
        let slope = try #require(cost.slopePer10Min)
        #expect(isApproximatelyEqual(slope, 0, tolerance: 1e-9))
    }

    @Test("成本：斜率是心率对时间的最小二乘，bpm / 10 min——合成上升 3、上升 1.5、下降 3")
    func slopeOfRisingAndFallingHeartRate() throws {
        // 40 分钟无走动段，8 桶每桶 +1.5 bpm = 3 bpm / 10 min。
        let state = session(endedAt: 40)
        let rising = FocusFixture.buckets(count: 8) { 60 + 1.5 * Double($0) }
        let cost = FocusCostCalculator.cost(session: state, buckets: rising, baseline: base, until: FocusFixture.at(40))
        let slope = try #require(cost.slopePer10Min)
        #expect(isApproximatelyEqual(slope, 3, tolerance: 1e-9))
        #expect(cost.seatedMinutes == 40)
        // 1.5 bpm / 10 min；均值 60 + 0.75 × 3.5 = 62.625。
        let gentle = FocusFixture.buckets(count: 8) { 60 + 0.75 * Double($0) }
        let gentleCost = FocusCostCalculator.cost(session: state, buckets: gentle, baseline: base, until: FocusFixture.at(40))
        let gentleSlope = try #require(gentleCost.slopePer10Min)
        #expect(isApproximatelyEqual(gentleSlope, 1.5, tolerance: 1e-9))
        #expect(gentleCost.elevationBPM == 2.625)
        // 一路往下（−3）。
        let falling = FocusFixture.buckets(count: 8) { 80 - 1.5 * Double($0) }
        let fallingCost = FocusCostCalculator.cost(session: state, buckets: falling, baseline: base, until: FocusFixture.at(40))
        let fallingSlope = try #require(fallingCost.slopePer10Min)
        #expect(isApproximatelyEqual(fallingSlope, -3, tolerance: 1e-9))
    }

    @Test("成本：斜率至少 3 桶才算（两点不是趋势）")
    func slopeNeedsThreeBuckets() {
        let state = session(endedAt: 10)
        let two = FocusFixture.buckets(count: 2) { 60 + 10 * Double($0) }
        let cost = FocusCostCalculator.cost(session: state, buckets: two, baseline: base, until: FocusFixture.at(10))
        #expect(cost.slopePer10Min == nil)
        #expect(cost.elevationBPM == 5)
    }

    @Test("成本：回落分钟数取首次 ≤ base+5、多段平均")
    func recoveryFirstBucketWithinTargetAveraged() throws {
        // 单走动段（50–55）：55 min 桶 72、60 min 68、65 min 64 → 首次 ≤ 65 在 +10 min。
        let single = session(endedAt: 95)
        let singleBuckets = FocusFixture.buckets(count: 19) { index in
            switch index {
            case 11: 72
            case 12: 68
            case 13: 64
            default: 62
            }
        }
        let singleCost = FocusCostCalculator.cost(session: single, buckets: singleBuckets, baseline: base, until: FocusFixture.at(95))
        let singleRecovery = try #require(singleCost.recoveryMinutes)
        #expect(singleRecovery == 10)
        // 均值 (16 × 62 + 72 + 68 + 64) / 19 = 62.95。
        let singleElevation = try #require(singleCost.elevationBPM)
        #expect(isApproximatelyEqual(singleElevation, 1_196.0 / 19.0 - 60.0, tolerance: 1e-9))
        #expect(singleCost.seatedMinutes == 90)

        // 两个走动段（50–55、105–110）：第一段 +10 min，第二段 110 桶 70、115 桶 63 → +5 min；均值 7.5。
        let double = session(endedAt: 120)
        let doubleBuckets = FocusFixture.buckets(count: 24) { index in
            switch index {
            case 11: 72
            case 12: 68
            case 13: 64
            case 22: 70
            case 23: 63
            default: 62
            }
        }
        let doubleCost = FocusCostCalculator.cost(session: double, buckets: doubleBuckets, baseline: base, until: FocusFixture.at(120))
        let doubleRecovery = try #require(doubleCost.recoveryMinutes)
        #expect(doubleRecovery == 7.5)
    }

    @Test("成本：走动后始终不回落——观察超过 10 分钟取下界，不足则不计")
    func recoveryCensored() {
        // 55 → 95 全部 80 bpm：下界 = 最后桶终点 95 − 55 = 40 min。
        let long = session(endedAt: 95)
        let hot = FocusFixture.buckets(count: 19) { $0 >= 11 ? 80 : 62 }
        let longCost = FocusCostCalculator.cost(session: long, buckets: hot, baseline: base, until: FocusFixture.at(95))
        #expect(longCost.recoveryMinutes == 40)
        // 62 min 结束：只观察到 55、60 两桶（下界 10 min）→ 不计 → nil。
        let short = session(endedAt: 62)
        let shortCost = FocusCostCalculator.cost(session: short, buckets: hot, baseline: base, until: FocusFixture.at(62))
        #expect(shortCost.recoveryMinutes == nil)
    }

    @Test("成本：无走动段则回落为 nil，另外三量照算")
    func noWalkNoRecovery() {
        let state = session(endedAt: 30)
        let cost = FocusCostCalculator.cost(session: state, buckets: FocusFixture.constantBuckets(count: 6, hr: 70), baseline: base, until: FocusFixture.at(30))
        #expect(cost.recoveryMinutes == nil)
        #expect(cost.elevationBPM == 10)
        #expect(cost.seatedMinutes == 30)
    }

    @Test("成本：走动段被截断（会话在走动中结束）不算回落")
    func walkTruncatedNotCounted() {
        let state = session(endedAt: 53)
        let cost = FocusCostCalculator.cost(session: state, buckets: FocusFixture.constantBuckets(count: 11, hr: 62), baseline: base, until: FocusFixture.at(53))
        #expect(cost.recoveryMinutes == nil)
        #expect(cost.seatedMinutes == 50)
    }

    @Test("成本：覆盖 <60% 不够说心率，但四量仍照算")
    func lowCoverageStillComputes() throws {
        let state = session(endedAt: 95)
        // 19 桶只有 10 桶有心率：52.6%。
        let sparse = FocusFixture.buckets(count: 19) { $0 < 10 ? 75 : nil }
        let cost = FocusCostCalculator.cost(session: state, buckets: sparse, baseline: base, until: FocusFixture.at(95))
        #expect(isApproximatelyEqual(cost.hrCoverage, 10.0 / 19.0, tolerance: 1e-12))
        #expect(!cost.hasSufficientHRCoverage)
        let elevation = try #require(cost.elevationBPM)
        #expect(elevation == 15)
        #expect(cost.seatedMinutes == 90)
        // 恰好 60%：够。
        let enough = FocusFixture.buckets(count: 20) { $0 < 12 ? 75 : nil }
        var twenty = FocusFixture.reading(tier: .go)
        FocusSessionMachine.end(&twenty, at: FocusFixture.at(100), reason: .user)
        let enoughCost = FocusCostCalculator.cost(session: twenty, buckets: enough, baseline: base, until: FocusFixture.at(100))
        #expect(enoughCost.hrCoverage == 0.6)
        #expect(enoughCost.hasSufficientHRCoverage)
    }

    @Test("成本：没有任何桶——三个心率量是 nil 而不是 0，覆盖 0")
    func noBucketsIsExplicitlyMissing() {
        let state = session(endedAt: 95)
        let cost = FocusCostCalculator.cost(session: state, buckets: [], baseline: base, until: FocusFixture.at(95))
        #expect(cost.elevationBPM == nil)
        #expect(cost.slopePer10Min == nil)
        #expect(cost.recoveryMinutes == nil)
        #expect(cost.hrCoverage == 0)
        #expect(cost.seatedMinutes == 90)
        // 桶全 nil 同样。
        let blank = FocusCostCalculator.cost(session: state, buckets: FocusFixture.buckets(count: 19) { _ in nil }, baseline: base, until: FocusFixture.at(95))
        #expect(blank.elevationBPM == nil)
        #expect(blank.hrCoverage == 0)
    }

    @Test("成本：坐了多久截断到 until；会话窗外的桶不计")
    func seatedTruncatedAndWindowed() {
        let state = FocusFixture.reading(tier: .go)   // 未结束
        // until = 70：读 50 + 走 5 + 读 15 → 坐 65。
        let buckets = [HeartRateBucket(start: FocusFixture.at(-5), meanHR: 100)]   // 会话前一桶，不计
            + FocusFixture.constantBuckets(count: 14, hr: 62)                        // 0 … 65
            + [HeartRateBucket(start: FocusFixture.at(70), meanHR: nil), HeartRateBucket(start: FocusFixture.at(75), meanHR: nil)]   // cutoff 起，不计
        let cost = FocusCostCalculator.cost(session: state, buckets: buckets, baseline: base, until: FocusFixture.at(70))
        #expect(cost.seatedMinutes == 65)
        #expect(cost.hrCoverage == 1)
        #expect(cost.elevationBPM == 2)
        // until 超过兜底也只到兜底：坐 = 50 × 3 + 15 = 165。
        let full = FocusCostCalculator.cost(session: state, buckets: [], baseline: base, until: FocusFixture.at(999))
        #expect(full.seatedMinutes == 165)
    }

    @Test("成本：运动会话坐了 0 分钟")
    func exerciseSeatedZero() {
        var state = FocusFixture.exercise()
        FocusSessionMachine.end(&state, at: FocusFixture.at(45), reason: .auto)
        let cost = FocusCostCalculator.cost(session: state, buckets: FocusFixture.constantBuckets(count: 9, hr: 130), baseline: base, until: FocusFixture.at(45))
        #expect(cost.seatedMinutes == 0)
        #expect(cost.elevationBPM == 70)
    }
}
