import Foundation
import FocusSession
import Testing
import VitalsCore
@testable import Experiment

@Suite("2 × 2 臂与实验常量（规格 9.2）")
struct ArmsAndConstantsTests {
    @Test("两因子都低 / 都高的节奏正是规格 10.5 表的 Go 50/5 与 Recover 25/10 两个锚点")
    func anchorRhythms() {
        // 高水平 = 「多动」：走动 10 分钟、读段 25 分钟。
        let low = Rhythm(
            readingMinutes: ExperimentFactor.readingInterval.minutes(high: false),
            walkingMinutes: ExperimentFactor.walkLength.minutes(high: false)
        )
        let high = Rhythm(
            readingMinutes: ExperimentFactor.readingInterval.minutes(high: true),
            walkingMinutes: ExperimentFactor.walkLength.minutes(high: true)
        )
        #expect(low == FocusConstants.Rhythms.go)
        #expect(high == FocusConstants.Rhythms.recover)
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
        #expect(Experiment.version == "1.3.0")
        #expect(ExperimentConstants.Equivalence.margin == 0.5)
        #expect(ExperimentConstants.Equivalence.forecastUnitRange == 60...2_000)
        #expect(ExperimentConstants.Equivalence.defaultResidualSD == 1.0 && ExperimentConstants.Equivalence.defaultPower == 0.8)
        #expect(Experiment.protocolTag == "rhythm-2x2-v2", "since 25 December 2026 a session's first stretch is not drawn")
        #expect(Experiment.analysisTag == "analysis-v2", "the analysis is the same: votes cast on it stand")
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
