import Foundation
import Testing
@testable import FocusSession

@Suite("成本句（规格 10.5，≤ 20 字）")
struct SentenceTests {
    func cost(seated: Int, elevation: Double?, slope: Double? = nil, recovery: Double?, coverage: Double = 1) -> FocusCost {
        FocusCost(elevationBPM: elevation, slopePer10Min: slope, recoveryMinutes: recovery, seatedMinutes: seated, hrCoverage: coverage)
    }

    @Test("句子示例「坐了 95 分钟，心率略高，起身后落得快」")
    func literalExample() {
        #expect(FocusCostCalculator.sentence(cost(seated: 95, elevation: 10, slope: 1, recovery: 3)) == "坐了 95 分钟，心率略高，起身后落得快")
    }

    @Test("句子 ≤ 20 字：最长组合仍三段齐全")
    func longestCombinationFits() {
        let longest = FocusCostCalculator.sentence(cost(seated: 180, elevation: 3, recovery: 12))
        #expect(longest == "坐了 180 分钟，心率跟平时一样，起身后落得慢")
        #expect(FocusCostCalculator.characterCount(longest) == 20)
        let rising = FocusCostCalculator.sentence(cost(seated: 180, elevation: 20, slope: 5, recovery: 12))
        #expect(rising == "坐了 180 分钟，心率一路往上，起身后落得慢")
        #expect(FocusCostCalculator.characterCount(rising) <= FocusConstants.Cost.maxSentenceLength)
        // 所有分档组合穷举都 ≤ 20。
        for seated in [1, 99, 180] {
            for elevation in [0.0, 10, 20] {
                for slope in [nil, 5.0] {
                    for recovery in [nil, 3.0, 8, 12] {
                        let sentence = FocusCostCalculator.sentence(cost(seated: seated, elevation: elevation, slope: slope, recovery: recovery))
                        #expect(FocusCostCalculator.characterCount(sentence) <= FocusConstants.Cost.maxSentenceLength)
                        #expect(sentence.hasPrefix("坐了 \(seated) 分钟"))
                        #expect(recovery == nil || sentence.contains("起身后"))
                    }
                }
            }
        }
    }

    @Test("超长按尾段丢弃")
    func overlongDropsTail() {
        let sentence = FocusCostCalculator.sentence(cost(seated: 10_000, elevation: 3, recovery: 12))
        #expect(sentence == "坐了 10000 分钟，心率跟平时一样")
        #expect(FocusCostCalculator.characterCount(sentence) <= 20)
    }

    @Test("斜率成立时「一路往上」替代高多少；恰好 2 不算")
    func risingReplacesElevation() {
        #expect(FocusCostCalculator.sentence(cost(seated: 60, elevation: 20, slope: 2.5, recovery: nil)) == "坐了 60 分钟，心率一路往上")
        #expect(FocusCostCalculator.sentence(cost(seated: 60, elevation: 20, slope: 2, recovery: nil)) == "坐了 60 分钟，心率高不少")
    }

    @Test("覆盖不足只说坐了多久；无坐无心率给空串")
    func coverageAndEmpty() {
        #expect(FocusCostCalculator.sentence(cost(seated: 95, elevation: 10, recovery: 3, coverage: 0.5)) == "坐了 95 分钟")
        #expect(FocusCostCalculator.sentence(cost(seated: 0, elevation: nil, recovery: nil, coverage: 0)) == "")
    }

    @Test("回落三档边界 5/10")
    func recoveryTiers() {
        #expect(FocusCostCalculator.recoveryWording(5) == "落得快")
        #expect(FocusCostCalculator.recoveryWording(5.5) == "一般")
        #expect(FocusCostCalculator.recoveryWording(10) == "一般")
        #expect(FocusCostCalculator.recoveryWording(10.5) == "落得慢")
    }

    @Test("字数只数字母与数字")
    func characterCountIgnoresPunctuation() {
        #expect(FocusCostCalculator.characterCount("坐了 95 分钟，心率略高，起身后落得快") == 16)
        #expect(FocusCostCalculator.characterCount("") == 0)
    }
}
