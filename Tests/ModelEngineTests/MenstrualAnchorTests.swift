import Foundation
import Testing
@testable import ModelEngine

@Suite("MenstrualAnchor：经期起点锚定的相位（阶段 3 Task 2）")
struct MenstrualAnchorTests {

    private static let day: TimeInterval = 86_400

    private func date(_ dayOffset: Double) -> Date {
        Date(timeIntervalSince1970: 1_800_000_000 + dayOffset * Self.day)
    }

    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    @Test("锚点相位在经期起点为 0、半周期为 π；跨两次经期取最近的一次；早于第一次起点为 nil")
    func phaseIsAnchoredToLatestPeriodStart() throws {
        // 两次经期：第 0 天与第 30 天（真实周期 30 天，档案中位周期 28 天）。乱序传入，init 排序。
        let anchor = MenstrualAnchor(periodStarts: [date(30), date(0)], cycleLengthDays: 28)
        #expect(anchor.periodStarts == [date(0), date(30)])

        #expect(try #require(anchor.phase(at: date(0))) == 0)
        // 容差 1e-12：2π·14/28 与 π 在浮点上可能差一个 ulp
        #expect(isApproximatelyEqual(try #require(anchor.phase(at: date(14))), .pi, tolerance: 1e-12))
        #expect(isApproximatelyEqual(try #require(anchor.phase(at: date(7))), .pi / 2, tolerance: 1e-12))
        // 第 29 天：仍以第 0 天为锚 → (29 mod 28) / 28 · 2π = 2π/28，不是 2π·29/28 也不是负数
        #expect(isApproximatelyEqual(try #require(anchor.phase(at: date(29))), 2 * .pi / 28, tolerance: 1e-12))
        // 第 30 天：新经期把相位归零；第 37 天 = π/2（若仍按第 0 天算会是 2π·9/28）
        #expect(try #require(anchor.phase(at: date(30))) == 0)
        #expect(isApproximatelyEqual(try #require(anchor.phase(at: date(37))), .pi / 2, tolerance: 1e-12))
        // 早于第一次起点：没有锚点
        #expect(anchor.phase(at: date(-1)) == nil)
        #expect(anchor.latestPeriodStart(onOrBefore: date(-1)) == nil)
        #expect(anchor.latestPeriodStart(onOrBefore: date(29.5)) == date(0))
        #expect(anchor.latestPeriodStart(onOrBefore: date(30)) == date(30))
    }

    @Test("isLuteal：相位 ∈ [π, 2π)——第 14…27 天为真，第 0…13 天与第 28 天（回到 0）为假；无锚点为假")
    func lutealIsSecondHalf() {
        let anchor = MenstrualAnchor(periodStarts: [date(0)], cycleLengthDays: 28)
        for day in 0..<14 {
            #expect(!anchor.isLuteal(at: date(Double(day))), "第 \(day) 天")
        }
        for day in 14..<28 {
            #expect(anchor.isLuteal(at: date(Double(day))), "第 \(day) 天")
        }
        #expect(!anchor.isLuteal(at: date(28)))
        #expect(!anchor.isLuteal(at: date(-3)))
        #expect(!MenstrualAnchor(periodStarts: [], cycleLengthDays: 28).isLuteal(at: date(20)))
    }

    @Test("周期长度非法（0、负数、非有限）时相位恒为 nil")
    func invalidCycleLengthGivesNoPhase() {
        for length in [0.0, -28.0, Double.infinity, Double.nan] {
            let anchor = MenstrualAnchor(periodStarts: [date(0)], cycleLengthDays: length)
            #expect(anchor.phase(at: date(5)) == nil, "周期 \(length)")
            #expect(!anchor.isLuteal(at: date(20)), "周期 \(length)")
        }
    }

    @Test("Codable 往返后 ==，起点顺序保持升序")
    func codableRoundTrip() throws {
        let anchor = MenstrualAnchor(periodStarts: [date(58), date(0), date(29)], cycleLengthDays: 29.5)
        let data = try JSONEncoder().encode(anchor)
        let decoded = try JSONDecoder().decode(MenstrualAnchor.self, from: data)
        #expect(decoded == anchor)
        #expect(decoded.periodStarts == [date(0), date(29), date(58)])
        #expect(decoded.cycleLengthDays == 29.5)
    }
}
