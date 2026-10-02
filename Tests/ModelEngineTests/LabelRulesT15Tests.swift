import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

/// 阶段 7 Task 15（裁定 R-P7-24、R-P7-25）：三个新标签在引擎里的规则——R0 倍数取当夜最大、剔除集、更新掩码与观测缺失。
/// 没有新标签的行走的路径与 2.15.0 相同（倍数表里旧的五个标签都是 1.5）。
@Suite("引擎：高原、时钟拨动、身体不适的规则（阶段 7 Task 15）")
struct LabelRulesT15Tests {

    private func row(labels: Set<ContextLabel>) -> FeatureRow {
        FeatureRow(
            cycleID: CycleID("c1"), cycleStart: Date(timeIntervalSince1970: 86_400 + 15 * 3_600), timezoneOffset: 8 * 3_600,
            labels: labels, lnRMSSD: 4.2, sleepRHR: 52, spo2: 96.5, skinTemp: 33.4, isCalibrating: false, isScored: true,
            totalSleepTime: 27_000, remTime: 5_400, slowWaveTime: 4_800, respiratoryRate: 14.2, sleepOnset: nil, sleepEnd: nil,
            strain: 10.5, steps: 8_200, walkingSpeed: 1.3, vo2Max: nil, standHours: 11
        )
    }

    @Test("R0 倍数：旧标签 1.5、ALTITUDE 1.5、CLOCK_SHIFT 1.25；同夜 LATE 与 CLOCK_SHIFT 取 1.5；没有 R0 标签为 nil；FEELING_UNWELL 不在 R0")
    func thresholdMultipliers() {
        let r0 = EngineParameters.AcuteRules.contextLabels
        let multiplier = { (labels: Set<ContextLabel>) in EngineParameters.Labels.thresholdMultiplier(labels: labels, r0Labels: r0) }
        for label in [ContextLabel.travel, .training, .late, .weekend, .luteal, .altitude] {
            #expect(multiplier([label]) == 1.5, "\(label)")
        }
        #expect(multiplier([.clockShift]) == 1.25)
        #expect(multiplier([.late, .clockShift]) == 1.5)
        #expect(multiplier([]) == nil)
        #expect(multiplier([.feelingUnwell]) == nil)
        #expect(multiplier([.exogenous]) == nil)
        #expect(!r0.contains(.feelingUnwell))
    }

    @Test("急性层：只带 CLOCK_SHIFT 的夜阈值 ×1.25、不许单独触发；只带 LATE 的夜照旧 ×1.5")
    func acuteStepMultiplier() {
        var state = AcuteRuleState()
        let clock = AcuteRuleEngine.step(&state, dayIndex: 30, baseline: nil, row: row(labels: [.clockShift]), previousRow: nil)
        #expect(clock.thresholdMultiplier == 1.25 && !clock.allowsStandaloneTrigger)
        var other = AcuteRuleState()
        let late = AcuteRuleEngine.step(&other, dayIndex: 30, baseline: nil, row: row(labels: [.late]), previousRow: nil)
        #expect(late.thresholdMultiplier == 1.5 && !late.allowsStandaloneTrigger)
        var plain = AcuteRuleState()
        let none = AcuteRuleEngine.step(&plain, dayIndex: 30, baseline: nil, row: row(labels: []), previousRow: nil)
        #expect(none.thresholdMultiplier == 1.0 && none.allowsStandaloneTrigger)
    }

    @Test("剔除集：基线与 SWC 带剔除 ALTITUDE、FEELING_UNWELL，不剔除 CLOCK_SHIFT；校准剔除三者（前两者随 R0、后者单列）；CUSUM 运行时不剔除")
    func exclusionSets() {
        #expect(EngineParameters.Baseline.excludedLabels.isSuperset(of: [.altitude, .feelingUnwell]))
        #expect(!EngineParameters.Baseline.excludedLabels.contains(.clockShift))
        #expect(EngineParameters.SWC.excludedLabels.isSuperset(of: [.altitude, .feelingUnwell]))
        #expect(!EngineParameters.SWC.excludedLabels.contains(.clockShift))
        #expect(EngineParameters.Runner.calibrationExcludedLabels.isSuperset(of: [.altitude, .clockShift, .feelingUnwell]))
        for handling in MenstrualHandling.allCases {
            #expect(handling.calibrationExcludedLabels.contains(.feelingUnwell))
        }
        #expect(EngineParameters.Runner.cusumExcludedLabels.isDisjoint(with: [.altitude, .clockShift, .feelingUnwell]))
    }

    @Test("掩码与观测：ALTITUDE 同 TRAVEL 不更新；FEELING_UNWELL 让 HRV / RHR 观测缺失、其余照常；CLOCK_SHIFT 什么都不改")
    func masksAndObservations() {
        for key in FeatureKey.allCases {
            #expect(FeatureFilter.mask(key: key, labels: [.altitude], cusumFrozen: false) == .none, "\(key)")
            #expect(FeatureFilter.mask(key: key, labels: [.clockShift], cusumFrozen: false) == .all, "\(key)")
        }
        let unwell = row(labels: [.feelingUnwell])
        #expect(FeatureFilter.observationValue(key: .lnRMSSD, row: unwell) == nil)
        #expect(FeatureFilter.observationValue(key: .sleepRHR, row: unwell) == nil)
        #expect(FeatureFilter.observationValue(key: .respiratoryRate, row: unwell) == 14.2)
        #expect(FeatureFilter.observationValue(key: .spo2, row: unwell) == 96.5)
        let clock = row(labels: [.clockShift])
        #expect(FeatureFilter.observationValue(key: .sleepRHR, row: clock) == 52)
    }
}
