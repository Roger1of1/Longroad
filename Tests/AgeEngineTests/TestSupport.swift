import Foundation
import ModelEngine
@testable import AgeEngine

/// 浮点近似比较，容差显式写出（阶段 3 计划 Global Constraints「浮点断言」）。
func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
    abs(a - b) <= tolerance
}

/// 测试画像：默认 40 岁男（步速 w = 0），其余由各测试显式传。
func makeProfile(sex: Sex = .male, ageYears: Double = 40) -> UserProfile {
    UserProfile(sex: sex, ageYears: ageYears, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
}

/// 简写观测：后验 SD 1、不过期。
func observation(_ value: Double, isStale: Bool = false) -> MetricObservation {
    MetricObservation(value: value, posteriorSD: 1, isStale: isStale)
}

// MARK: - Task 4：状态项与周更器的替身

import VitalsCore

/// 一夜的引擎输出替身：只填状态项要读的字段（lnRMSSD / sleepRHR 的 d_t 与水平区间、标签、带位置、急性黄与确认红）。
func makeOutput(
    hrvDeviation: Double? = 0,
    hrvLevelInterval: ClosedRange<Double> = -0.2...0.2,
    rhrDeviation: Double? = 0,
    includeHRV: Bool = true,
    labels: Set<ContextLabel> = [],
    band: BandPosition = .within,
    sustainedBand: BandPosition? = nil,
    acuteIsYellow: Bool = false,
    cusumIsRed: Bool = false,
    dayIndex: Int = 0
) -> DailyEngineOutput {
    var features: [FeatureKey: FeatureDailyOutput] = [:]
    if includeHRV {
        features[.lnRMSSD] = FeatureDailyOutput(
            level: 4.0, levelInterval: hrvLevelInterval, deviationFromLevel: hrvDeviation,
            standardizedInnovation: nil, logPredictiveDensity: nil
        )
    }
    features[.sleepRHR] = FeatureDailyOutput(
        level: 58, levelInterval: 56...60, deviationFromLevel: rhrDeviation,
        standardizedInnovation: nil, logPredictiveDensity: nil
    )
    return DailyEngineOutput(
        cycleID: CycleID("c\(dayIndex)"),
        dayIndex: dayIndex,
        activeLayers: ActiveLayers(acuteRules: true, acuteCUSUM: true, longTerm: false, behavior: false, swcBand: true),
        labels: labels,
        features: features,
        baselineZ: [:],
        acute: .none,
        acuteIsYellow: acuteIsYellow,
        cusumStatistic: 0,
        cusumIsRed: cusumIsRed,
        band: band,
        sustainedBand: sustainedBand,
        longTermFindings: [],
        behaviorFindings: [],
        degradations: []
    )
}

/// 一行特征替身：只关心 isScored / isCalibrating（→ isDetectorEligible）与标签。
func makeRow(isScored: Bool = true, isCalibrating: Bool = false, labels: Set<ContextLabel> = []) -> FeatureRow {
    FeatureRow(
        cycleID: CycleID("row"), cycleStart: Date(timeIntervalSince1970: 0), timezoneOffset: 0, labels: labels,
        lnRMSSD: 4.0, sleepRHR: 58, spo2: 97, skinTemp: 33.5,
        isCalibrating: isCalibrating, isScored: isScored,
        totalSleepTime: nil, remTime: nil, slowWaveTime: nil, respiratoryRate: nil, sleepOnset: nil, sleepEnd: nil,
        strain: nil, steps: nil, walkingSpeed: nil, vo2Max: nil, standHours: nil
    )
}

/// 规格 6.4「典型」回归夹具：40 岁男、VO2 max 已校准（偏置 0）、四项各在有利一侧、后验 SD 取 60 日均值量级。
/// 半宽约 3.02 岁（AgeEngine 3.8.0；3.7.x 是 1.63，3.4.0–3.6.0 带 SBP 112 时是 2.07）；数值推导见
/// `AgeIntervalPropagatorTests.typicalInputsHalfWidth`。
func makeTypicalInputs() -> AgeInputs {
    AgeInputs(
        profile: makeProfile(sex: .male, ageYears: 40),
        metrics: [
            .vo2Max: MetricObservation(value: 55, posteriorSD: 2.0),
            .sleepRHR: MetricObservation(value: 52, posteriorSD: 1.5),
            .sleepRegularity: MetricObservation(value: 88, posteriorSD: 3.0),
            .walkingSpeed: MetricObservation(value: 1.4, posteriorSD: 0.05),
        ],
        vo2MaxCalibrationOffset: 0
    )
}

/// A stored lag state with every field given.
func makeLagState(displayed: Int, lastRounded: Int, levels: [AgeMetric: Double], weekIndex: Int) -> DisplayLagState {
    var state = DisplayLagState()
    state.displayedDelta = displayed
    state.lastRounded = lastRounded
    state.levelsAtLastChange = levels
    state.weekIndex = weekIndex
    return state
}

// MARK: - Task 5：微生命的寿命表替身

/// 合成寿命表：35 岁男 RLE 恰为 45 年（规格 6.6 校验用例），其余点只为插值可行。
func makeSpiegelhalterTable() -> LifeTable {
    LifeTable(region: "TEST", ages: [0, 35, 85], maleRemaining: [80, 45, 5], femaleRemaining: [84, 48, 6])
}

/// 常数寿命表：任何年龄性别 RLE 都是 `rle`，k 只随 s(age) 变；用来构造超截断的数值或排除寿命表差异。
func makeFlatTable(rle: Double) -> LifeTable {
    LifeTable(region: "FLAT", ages: [0, 100], maleRemaining: [rle, rle], femaleRemaining: [rle, rle])
}
