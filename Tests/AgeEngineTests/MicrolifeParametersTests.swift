import Foundation
import Testing
import VitalsCore
@testable import AgeEngine

/// 规格 13「版本化常量回归测试」：微生命常量表（规格 6.6、10.1、15）逐条钉死。
@Suite("AgeParameters.Microlife 常量回归")
struct MicrolifeParametersTests {

    private typealias P = AgeParameters.Microlife

    @Test("单位：30 分钟 / 17,532 微生命每年（= 365.25 × 48）/ 365.25 天；截断 ±5、粒度 0.5")
    func units() {
        #expect(P.minutesPerMicrolife == 30)
        #expect(P.microlivesPerYear == 17_532)
        #expect(P.microlivesPerYear == 365.25 * (24 * 60 / P.minutesPerMicrolife))
        #expect(P.daysPerYear == 365.25)
        #expect(P.dailyCap == 5)
        #expect(P.displayGranule == 0.5)
    }

    @Test("步数当量逐字对规格：≤4k +2.2；6k 0；8k −1.7；≥10k −2.8；w 0.5；r 0.3/0.5/0.6；≥60 岁 −2,000")
    func stepsRow() {
        let knots = P.Steps.knots
        #expect(knots.count == 4)
        #expect(knots[0].steps == 4_000 && knots[0].years == 2.2)
        #expect(knots[1].steps == 6_000 && knots[1].years == 0)
        #expect(knots[2].steps == 8_000 && knots[2].years == -1.7)
        #expect(knots[3].steps == 10_000 && knots[3].years == -2.8)
        #expect(P.Steps.weight == 0.5)
        #expect(P.Steps.retention == RetentionTriple(low: 0.3, mid: 0.5, high: 0.6))
        #expect(P.Steps.over60Shift == -2_000)
        #expect(P.Steps.over60Age == 60)
    }

    @Test("短睡当量逐字对规格：<6 h +1.3；长睡阈值 8.5 h 为 0；w 0.4；r 0.85 三端同值；久坐 w 0")
    func sleepAndSedentaryRows() {
        #expect(P.Sleep.shortThreshold == 6 * 3_600)
        #expect(P.Sleep.shortYears == 1.3)
        #expect(P.Sleep.longThreshold == 8.5 * 3_600)
        #expect(P.Sleep.longYears == 0)
        #expect(P.Sleep.weight == 0.4)
        #expect(P.Sleep.retention == RetentionTriple(low: 0.85, mid: 0.85, high: 0.85))
        #expect(P.Sedentary.weight == 0)
    }

    @Test("聚合：28 天窗、可评估 ≥14、TRAVEL 不可评估；画面 0 步 +3.0")
    func aggregationAndScene() {
        #expect(P.rollingWindowDays == 28)
        #expect(P.rollingMinimumEvaluable == 14)
        #expect(P.unevaluableLabels == [.travel])
        #expect(P.Scene.zeroStepYears == 3.0)
    }

    @Test("SRI：7 天窗、≥5 有效日、4 周平滑、截断 [60, 95]（与 HR 表 SRI 行同值）、1440 分钟/日")
    func sri() {
        #expect(P.SRI.windowDays == 7)
        #expect(P.SRI.minimumValidDays == 5)
        #expect(P.SRI.smoothingWeeks == 4)
        #expect(P.SRI.clamp == 60...95)
        #expect(P.SRI.clamp == AgeParameters.Metric.SleepRegularity.clampRange)
        #expect(P.SRI.minutesPerDay == 1_440)
    }

    @Test("寿命表：五个区域、回退 WORLD、资源名 LifeTables")
    func lifeTables() {
        #expect(P.LifeTables.regions == ["CN", "US", "JP", "GB", "WORLD"])
        #expect(P.LifeTables.fallbackRegion == "WORLD")
        #expect(LifeTable.fallbackRegion == "WORLD")
        #expect(P.LifeTables.resourceName == "LifeTables")
    }
}
