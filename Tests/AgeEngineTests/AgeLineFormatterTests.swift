import Foundation
import Testing
@testable import AgeEngine

/// 规格 6.4「比实际 −3 岁 (35–39)」与校准中；端点取整规则；状态项单侧。
@Suite("AgeLineFormatter")
struct AgeLineFormatterTests {

    private func estimate(delta: Double, displayed: Int?, lower: Double, upper: Double, calibrating: Bool = false) -> BaselineAgeEstimate {
        // 只有 lower / upper 参与文案：系统项取 [lower, upper]、其余分项 0。
        BaselineAgeEstimate(
            delta: delta,
            interval: AgeInterval(systematic: lower...upper, statisticalHalfWidth: 0, biasHalfWidth: 0, hypertensionUpperExtension: 0),
            displayedDelta: displayed,
            isCalibrating: calibrating,
            contributions: [],
            weekIndex: 1
        )
    }

    @Test("年龄行格式：负 → 「比实际 −3 岁 (35–39)」")
    func negativeDelta() {
        // 40 岁，区间 [−5.4, −1.4] → 34.6–38.6 → 35–39
        let line = AgeLineFormatter.line(actualAgeYears: 40, estimate: estimate(delta: -3.4, displayed: -3, lower: -5.4, upper: -1.4), statusAdjustment: 0)
        #expect(line == "比实际 −3 岁 (35–39)")
    }

    @Test("年龄行格式：正 → 「比实际 +2 岁 (40–45)」")
    func positiveDelta() {
        // 40 岁，区间 [0.4, 4.6] → 40.4–44.6 → 40–45
        let line = AgeLineFormatter.line(actualAgeYears: 40, estimate: estimate(delta: 2.3, displayed: 2, lower: 0.4, upper: 4.6), statusAdjustment: 0)
        #expect(line == "比实际 +2 岁 (40–45)")
    }

    @Test("年龄行格式：零 → 「比实际 ±0 岁 (38–42)」")
    func zeroDelta() {
        let line = AgeLineFormatter.line(actualAgeYears: 40, estimate: estimate(delta: 0.2, displayed: 0, lower: -2.2, upper: 1.8), statusAdjustment: 0)
        #expect(line == "比实际 ±0 岁 (38–42)")
    }

    @Test("校准中 → 「校准中」（不管区间）")
    func calibrating() {
        let line = AgeLineFormatter.line(actualAgeYears: 40, estimate: estimate(delta: -3.4, displayed: nil, lower: -5.4, upper: -1.4, calibrating: true), statusAdjustment: 0.3)
        #expect(line == "校准中")
        #expect(AgeLineFormatter.calibratingText == "校准中")
        // isCalibrating false 但 displayedDelta nil 也按校准中（不可能状态的兜底）
        let inconsistent = AgeLineFormatter.line(actualAgeYears: 40, estimate: estimate(delta: -3.4, displayed: nil, lower: -5.4, upper: -1.4), statusAdjustment: 0)
        #expect(inconsistent == "校准中")
    }

    @Test("端点取整：half away from zero（34.5 → 35、38.5 → 39）")
    func endpointRounding() {
        let line = AgeLineFormatter.line(actualAgeYears: 40, estimate: estimate(delta: -3.4, displayed: -3, lower: -5.5, upper: -1.5), statusAdjustment: 0)
        #expect(line == "比实际 −3 岁 (35–39)")
        let down = AgeLineFormatter.line(actualAgeYears: 40, estimate: estimate(delta: -3.4, displayed: -3, lower: -5.49, upper: -1.51), statusAdjustment: 0)
        #expect(down == "比实际 −3 岁 (35–38)")
    }

    @Test("状态项单侧：正加上界、负加下界，另一端不动")
    func statusAdjustmentIsOneSided() {
        let base = estimate(delta: -3.4, displayed: -3, lower: -5.4, upper: -1.4)   // 34.6–38.6
        #expect(AgeLineFormatter.line(actualAgeYears: 40, estimate: base, statusAdjustment: 0.375) == "比实际 −3 岁 (35–39)")   // 38.975 → 39
        #expect(AgeLineFormatter.line(actualAgeYears: 40, estimate: base, statusAdjustment: 1.0) == "比实际 −3 岁 (35–40)")     // 39.6 → 40
        #expect(AgeLineFormatter.line(actualAgeYears: 40, estimate: base, statusAdjustment: -0.375) == "比实际 −3 岁 (34–39)")  // 34.225 → 34
        #expect(AgeLineFormatter.line(actualAgeYears: 40, estimate: base, statusAdjustment: -1.0) == "比实际 −3 岁 (34–39)")    // 33.6 → 34
    }

    @Test("显示点总在括号区间内：滞后的整数被本周区间挤出时把该端拉到显示点")
    func displayedPointAlwaysInsideRange() {
        // 显示仍是 −3（滞后），本周区间已整体上移到 [−1.8, 0.4] → 38–40；显示点 37 → 拉成 37–40
        let line = AgeLineFormatter.line(actualAgeYears: 40, estimate: estimate(delta: -0.7, displayed: -3, lower: -1.8, upper: 0.4), statusAdjustment: 0)
        #expect(line == "比实际 −3 岁 (37–40)")
        let upperSide = AgeLineFormatter.line(actualAgeYears: 40, estimate: estimate(delta: -5.1, displayed: -3, lower: -6.4, upper: -3.6), statusAdjustment: 0)
        #expect(upperSide == "比实际 −3 岁 (34–37)")
    }

    @Test("符号文本：−3 / +3 / ±0")
    func signedDelta() {
        #expect(AgeLineFormatter.signedDelta(-3) == "−3")
        #expect(AgeLineFormatter.signedDelta(3) == "+3")
        #expect(AgeLineFormatter.signedDelta(0) == "±0")
        #expect(AgeLineFormatter.signedDelta(-10) == "−10")
    }
}
