import Foundation
import FocusSession
import Testing
import VitalsCore
@testable import Experiment

@Suite("2 × 2 臂与实验常量（规格 9.2）")
struct ArmsAndConstantsTests {
    @Test("RhythmArm 四臂的节奏")
    func fourArms() {
        // 高水平 = 「多动」：走动 10 分钟、读段 25 分钟。
        #expect(RhythmArm(longWalk: false, shortInterval: false).rhythm == Rhythm(readingMinutes: 50, walkingMinutes: 5))
        #expect(RhythmArm(longWalk: true, shortInterval: false).rhythm == Rhythm(readingMinutes: 50, walkingMinutes: 10))
        #expect(RhythmArm(longWalk: false, shortInterval: true).rhythm == Rhythm(readingMinutes: 25, walkingMinutes: 5))
        #expect(RhythmArm(longWalk: true, shortInterval: true).rhythm == Rhythm(readingMinutes: 25, walkingMinutes: 10))
        // 两个锚点正是规格 10.5 表的平地与陡坡；四臂两两不同。
        #expect(RhythmArm(longWalk: false, shortInterval: false).rhythm == FocusConstants.Rhythms.go)
        #expect(RhythmArm(longWalk: true, shortInterval: true).rhythm == FocusConstants.Rhythms.recover)
        #expect(Set(RhythmArm.allArms.map(\.rhythm)).count == 4)
        #expect(Set(RhythmArm.allArms).count == 4)
    }

    @Test("因子水平的分钟数与 p 的记法")
    func factorLevelsAndProbabilities() {
        #expect(ExperimentFactor.walkLength.minutes(high: true) == 10)
        #expect(ExperimentFactor.walkLength.minutes(high: false) == 5)
        #expect(ExperimentFactor.readingInterval.minutes(high: true) == 25)
        #expect(ExperimentFactor.readingInterval.minutes(high: false) == 50)
        #expect(FactorMode.randomized.probability == 0.5)
        #expect(FactorMode.fixedHigh.probability == 1)
        #expect(FactorMode.fixedLow.probability == 0)
        #expect(FactorMode.tableDefault.probability == nil)
    }

    @Test("版本、协议标签与常量按计划")
    func versionAndConstants() {
        #expect(Experiment.version == "1.2.0")
        #expect(ExperimentConstants.Equivalence.margin == 0.5)
        #expect(ExperimentConstants.Equivalence.forecastUnitRange == 60...2_000)
        #expect(ExperimentConstants.Equivalence.defaultResidualSD == 1.0 && ExperimentConstants.Equivalence.defaultPower == 0.8)
        #expect(Experiment.protocolTag == "rhythm-2x2-v1", "随机化协议不变（阶段 7 计划第 2 节）")
        #expect(Experiment.analysisTag == "analysis-v2")
        #expect(ExperimentConstants.Prompt.probability == 1.0)
        #expect(ExperimentConstants.Prompt.responseWindow == 30 * 60)
        #expect(ExperimentConstants.Prompt.attritionTolerance == 0.10)
        #expect(ExperimentConstants.Prompt.maximumPromptedWalks == FocusConstants.notificationCap)
        #expect(ExperimentConstants.probability == 0.5)
        #expect(ExperimentConstants.minimumEligibleReadingMinutes == 10)
        #expect(ExperimentConstants.excludedLabels == [.exogenous, .travel, .transientImmune])
        #expect(ExperimentConstants.minimumHRCoverage == 0.60)
        #expect(ExperimentConstants.walkAdoptionStepsPerMinute == 80)
        // 每场预抽的对数 = ⌈3 h / 最短一对 (25 + 5) min⌉：够铺满兜底，且少一对就不够。
        let shortestPair = TimeInterval(ExperimentConstants.readingMinutes.high + ExperimentConstants.walkMinutes.low) * 60
        #expect(TimeInterval(ExperimentConstants.pairsPerSession) * shortestPair >= FocusConstants.readingTimeout)
        #expect(TimeInterval(ExperimentConstants.pairsPerSession - 1) * shortestPair < FocusConstants.readingTimeout)
    }
}
