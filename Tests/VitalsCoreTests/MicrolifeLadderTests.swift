import Foundation
import Testing
@testable import VitalsCore

/// 阶段 3 Task 5 的 VitalsCore 文件：位置阶梯只做分段线性插值，不知道年龄性别（数值由 AgeEngine 算好）。
@Suite("MicrolifeLadder")
struct MicrolifeLadderTests {

    /// 35 岁男 k = 48/45 示例：knots = −k × 0.25 × [3.0, 2.2, 0, −1.7, −2.8]。
    private let ladder = MicrolifeLadder(
        sleepMicrolives: 0,
        sleepMinimum: -0.4714666666666667,
        stepKnots: [0, 4_000, 6_000, 8_000, 10_000],
        microliveKnots: [-0.8, -0.5866666666666667, 0, 0.4533333333333333, 0.7466666666666666]
    )

    @Test("分段线性：节点取节点值、节点间线性、两端封顶、非有限按 0 步")
    func piecewiseLinear() {
        #expect(ladder.stepMicrolives(atSteps: 0) == -0.8)
        #expect(ladder.stepMicrolives(atSteps: 4_000) == -0.5866666666666667)
        #expect(ladder.stepMicrolives(atSteps: 6_000) == 0)
        #expect(ladder.stepMicrolives(atSteps: 10_000) == 0.7466666666666666)
        // 2,000 步在 0–4,000 段中点
        #expect(abs(ladder.stepMicrolives(atSteps: 2_000) - (-0.8 - 0.5866666666666667) / 2) <= 1e-12)
        // 7,000 步在 6,000–8,000 段中点
        #expect(abs(ladder.stepMicrolives(atSteps: 7_000) - 0.4533333333333333 / 2) <= 1e-12)
        // 两端封顶
        #expect(ladder.stepMicrolives(atSteps: -500) == -0.8)
        #expect(ladder.stepMicrolives(atSteps: 25_000) == 0.7466666666666666)
        #expect(ladder.stepMicrolives(atSteps: .nan) == -0.8)
        #expect(ladder.stepMicrolives(atSteps: .infinity) == -0.8)
    }

    @Test("minimum = 短睡 + 首点；maximum = 末点（睡够 0）；stepCap = 末点步数")
    func derivedBounds() {
        #expect(abs(ladder.minimum - (-0.4714666666666667 - 0.8)) <= 1e-12)
        #expect(ladder.maximum == 0.7466666666666666)
        #expect(ladder.stepCap == 10_000)
        // 单调：步数越多微生命越高
        let samples = stride(from: 0.0, through: 10_000, by: 250).map(ladder.stepMicrolives(atSteps:))
        for index in 1..<samples.count {
            #expect(samples[index] >= samples[index - 1])
        }
    }

    @Test("Codable 往返后相等；坏 payload（节点不等长 / 非升序）解码抛错而不是崩溃")
    func codable() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(ladder)
        #expect(try JSONDecoder().decode(MicrolifeLadder.self, from: data) == ladder)

        let mismatched = Data("""
        {"microliveKnots":[0,1],"sleepMicrolives":0,"sleepMinimum":-0.4,"stepKnots":[0,4000,6000]}
        """.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(MicrolifeLadder.self, from: mismatched) }

        let unsorted = Data("""
        {"microliveKnots":[0,1,2],"sleepMicrolives":0,"sleepMinimum":-0.4,"stepKnots":[0,6000,4000]}
        """.utf8)
        #expect(throws: DecodingError.self) { try JSONDecoder().decode(MicrolifeLadder.self, from: unsorted) }
    }
}
