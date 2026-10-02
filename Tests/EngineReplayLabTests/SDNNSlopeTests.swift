import Foundation
import ModelEngine
import Testing
import TestSupport
import VitalsCore
@testable import EngineReplayLab

/// 阶段 7 车道 I T38：只有 SDNN 的表的坡度变体（预注册见车道 I 计划 T38 节）。离线重算与引擎逐日一致、网格与选格规则、成对回放的计数。
@Suite("只有 SDNN 的表的坡度变体（车道 I T38）")
struct SDNNSlopeTests {

    private static let seed: UInt64 = 20_260_923

    @Test("网格：预注册的 f ∈ {0.10, 0.15, 0.20} × g ∈ {1, 3}，按 (f, g) 升序，名字互不相同")
    func gridMatchesPreregistration() {
        let grid = SDNNSlopeVariant.grid
        #expect(grid.map(\.floor) == [0.10, 0.10, 0.15, 0.15, 0.20, 0.20])
        #expect(grid.map(\.minimumSamples) == [1, 3, 1, 3, 1, 3])
        #expect(grid == grid.sorted())
        #expect(Set(grid.map(\.label)).count == grid.count)
    }

    /// 一组计数：WHOOP 有档 1000 夜、SWC 激活 365 天。
    private func counts(matched: Int, opposite: Int = 0, flips: Int = 10, care: Int = 50) -> SDNNSlopeCounts {
        var counts = SDNNSlopeCounts()
        counts.whoopTierNights = 1_000
        counts.matchedNights = matched
        counts.bothTierNights = 100
        counts.oppositeNights = opposite
        counts.swcDays = 365
        counts.tierDays = 300
        counts.careDays = care
        counts.flips = flips
        return counts
    }

    @Test("判定与选格：三条约束各挡一格；可行格里覆盖差 < 1 个百分点算平局，取 f 大的、再取 g 大的")
    func verdictsAndChoice() {
        var tally = SDNNSlopeTally()
        tally.whoop = counts(matched: 1_000, flips: 10, care: 50)
        let grid = SDNNSlopeVariant.grid
        tally.variants = [
            grid[0]: counts(matched: 600, flips: 16),        // (ii) 16 > 1.5 × 10
            grid[1]: counts(matched: 550),
            grid[2]: counts(matched: 545),                   // 与 0.55 差 0.5 点：并列，f 更大
            grid[3]: counts(matched: 500),
            grid[4]: counts(matched: 700, opposite: 6),      // (i) 6% > 5%
            grid[5]: counts(matched: 800, care: 200),        // (iii) 54.8% > 13.7% + 5 点
        ]
        let verdicts = ReplayReport.sdnnSlopeVerdicts(tally)
        let feasible = verdicts.map(\.feasible)
        #expect(feasible == [false, true, true, true, false, false])
        #expect(!verdicts[0].flipsHeld && !verdicts[4].oppositeHeld && !verdicts[5].careHeld)
        #expect(ReplayReport.sdnnSlopeChoice(verdicts) == grid[2])
        #expect(ReplayReport.sdnnSlopeChoice(Array(verdicts.prefix(1))) == nil, "没有可行格")
    }

    @Test("计数：同档覆盖按生活计划夜配对，反向只数 Go 对 Care，翻档跳过缺档日")
    func countsFromDays() {
        let days = (0..<5).map { TraceFixtures.day($0, night: $0 + 10, residual: nil, threshold: 1) }
        let tiers: [StatusTier?] = [.go, nil, .care, .care, .steady]
        let whoop: [Int: StatusTier] = [10: .go, 11: .steady, 12: .go, 13: .care]
        let counts = SDNNSlopeCounts(days: days, tiers: tiers, whoopTiers: whoop)
        #expect(counts.bothTierNights == 3 && counts.matchedNights == 2 && counts.oppositeNights == 1)
        #expect(counts.tierDays == 4 && counts.careDays == 2)
        #expect(counts.flips == 2, "go → care → care → steady")
    }

    @Test("缩小版成对回放：离线重算（ln rMSSD、生产下限）与引擎的生产档位逐日相同；只有 SDNN 的用户六格都有数，生产（2.16.0）与 f 0.20 · g 1 逐位相同；AN / AN2 表都出")
    func smallPairedRun() throws {
        let configuration = ReplayConfiguration(
            populationSeeds: [Self.seed], usersPerSeed: SlowTests.scale(quick: 3, full: 8), dayRange: 380...390,
            calibrationSimulations: 100,
            scenarios: [.null, .hrvDecline, .appleNull, ReplayScenario(effects: .hrvDecline, data: .appleWatch)]
        )
        let results = ReplayLab.runSequentially(configuration)
        let tally = results.sdnnSlope
        #expect(tally.reproductionDays > 0)
        #expect(tally.reproducedDays == tally.reproductionDays, "离线重算与引擎逐日相同")
        #expect(tally.sdnnUsers + tally.series12Users == results.outcomes.count)
        for outcome in results.outcomes where outcome.appleDevice.map({ !$0.hasRMSSD }) == true {
            let slope = outcome.sdnnSlope
            #expect(slope.sdnnUsers == 1 && slope.variants.count == SDNNSlopeVariant.grid.count)
            // T38 第二部分（ModelEngine 2.16.0）：引擎的 SWC 带对只有 SDNN 的表读 ln SDNN、下限 0.20、样本数门 1——与预注册选中的格逐位相同。
            let adopted = SDNNSlopeVariant(floor: EngineParameters.SWC.sdnnMinimumHalfWidth, minimumSamples: EngineParameters.SWC.sdnnMinimumSamples)
            #expect(slope.current == slope.variants[adopted], "生产与 f 0.20 · g 1 逐位相同")
            #expect(slope.current.tierDays > 0, "只有 SDNN 的表有坡度档了")
            #expect(slope.whoop.matchedNights == slope.whoop.whoopTierNights, "WHOOP 对自己全同")
            for counts in slope.variants.values {
                #expect(counts.whoopTierNights == slope.whoop.whoopTierNights)
                #expect(counts.ramps.count == slope.current.ramps.count, "同一个 Apple 注入跑（−0.12 × 8 周）")
            }
        }
        let report = ReplayReport.appleSlopeMarkdown(results, command: "test", section: .p7AppleSlope)
        #expect(report.contains("### 29.AN. ") && report.contains("### 29.AN2. "))
        #expect(!report.contains("### AN."), "小标题都带节前缀")
    }
}
