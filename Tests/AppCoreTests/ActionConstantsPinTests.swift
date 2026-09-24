import ActionEngine
import AgeEngine
import Foundation
import Ingestion
import SceneEngine
import Testing
@testable import AppCore
#if canImport(HealthKit)
import HealthKit
@testable import HealthKitSource
#endif

/// `ActionEngine` 看不见 SceneEngine / Ingestion / AppCore / HealthKitSource，与它们同义的常量在这里钉住相等（阶段 4b 计划
/// Global Constraints「常量集中」：引用不到的在 `AppCoreTests` 里写一条相等测试）。
@Suite("动作引擎常量与别处同义常量相等（阶段 4b Task 16）")
struct ActionConstantsPinTests {

    @Test("常量相等：ActionConstants 的 20:00 / 28 天 / P90 分位与 SceneConstants、AppCoreConstants、ContextLabelSequencer 一致")
    func constantsMatchTheirTwins() {
        // 20:00：字幕早窗的末端、B / C 晚窗的起点 = 组件的 20:00 晚间条目（规格 8.3、10.6）。
        #expect(ActionConstants.Subtitle.eveningHour == SceneConstants.Scene.eveningEntryHour)
        // 28 天：W 的长期层来源回看 = 周报候选超过 4 周作废。
        #expect(ActionConstants.Weekly.aerobicDeclineLookbackDays == AppCoreConstants.Weekly.candidateMaxAgeDays)
        // P90：连续高强度（R-A6）与 TRAINING 标签同一阈值、同一窗、同一最少样本数。
        #expect(ActionConstants.Triggers.strainPercentile == ContextLabelSequencer.strainPercentile)
        #expect(ActionConstants.Triggers.strainPercentileWindowDays == ContextLabelSequencer.strainPercentileWindowCycles)
        #expect(ActionConstants.Triggers.strainPercentileMinimumCount == ContextLabelSequencer.strainPercentileMinimumCount)
        // VO2 max：「超 4 周无合格样本」与年龄引擎同一个 28 天；周候选读样本的回看与年龄引擎的 60 日窗同一个。
        #expect(ActionConstants.Triggers.vo2StaleAfterDays == AgeParameters.Metric.VO2Max.staleAfterDays)
        #expect(AppCoreConstants.Action.vo2LookbackDays == AgeInputsBuilder.vo2MaxWindowDays)
        // 读库窗盖住决定要读的 [t − 60, t − 1]。
        #expect(AppCoreConstants.Action.historyLookbackDays > ActionConstants.decisionLookbackDays)
        // W 的「本周」即周报的周：采纳窗口 7 天 = 周报间隔。
        #expect(ActionConstants.Adoption.weeklyWindowDays == 7)
    }

    #if canImport(HealthKit)
    @Test("W 的户外有氧种类与 HealthKit 锻炼名同名：walking / running / hiking（HKWorkoutActivityType.name）")
    func weeklySportsMatchHealthKitNames() {
        let names: Set<String> = [HKWorkoutActivityType.walking.name, HKWorkoutActivityType.running.name, HKWorkoutActivityType.hiking.name]
        #expect(ActionConstants.Adoption.weeklySports == names)
        // 其余种类（骑行、力量、球类）不在里面：W 只认 Apple Watch 会估 VO2 max 的户外走 / 跑 / 徒步。
        #expect(!ActionConstants.Adoption.weeklySports.contains(HKWorkoutActivityType.cycling.name))
        #expect(!ActionConstants.Adoption.weeklySports.contains(HKWorkoutActivityType.traditionalStrengthTraining.name))
    }
    #endif
}
