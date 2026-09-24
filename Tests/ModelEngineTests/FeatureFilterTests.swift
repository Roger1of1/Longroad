import Foundation
import Testing
import VitalsCore
@testable import ModelEngine

@Suite("特征滤波器：标签掩码、噪声倍数、硬件更换、连续缺失")
struct FeatureFilterTests {

    // MARK: - 夹具

    /// 规格 5.1 的折扣因子：δ_level 0.97、δ_regression 0.995、δ_dummy 0.99；观测方差折扣 0.98、ν = 4、残差裁剪 ±3。
    private static let levelDiscount = 0.97
    private static let regressionDiscount = 0.995
    private static let indicatorDiscount = 0.99

    /// 单水平块（呼吸率、皮温、SpO2 的布局，也用来单独看噪声倍数）。
    private let levelOnlySpec = DLMSpec(
        blocks: [.level(discount: Self.levelDiscount)],
        varianceDiscount: 0.98, robustDF: 4, residualClip: 3
    )

    /// 水平 + 3 个回归项（ln rMSSD 的布局，规格 5.3）。
    private let levelRegressionSpec = DLMSpec(
        blocks: [.level(discount: Self.levelDiscount), .regression(count: 3, discount: Self.regressionDiscount)],
        varianceDiscount: 0.98, robustDF: 4, residualClip: 3
    )

    /// 水平 + 工作日二值项（步数等行为特征的布局，规格 5.1）。
    private let levelIndicatorSpec = DLMSpec(
        blocks: [.level(discount: Self.levelDiscount), .indicator(discount: Self.indicatorDiscount)],
        varianceDiscount: 0.98, robustDF: 4, residualClip: 3
    )

    /// ln rMSSD 单水平先验：均值 4.0 ln ms、先验 SD 0.6（规格 5.6 表）、观测噪声 0.15²（规格 5.6）。
    private func lnRMSSDLevelState() -> FeatureFilterState {
        FeatureFilterState(dlm: DLMState(
            prior: [4.0], covariance: [0.36], degreesOfFreedom: 5, scale: 0.0225
        ))
    }

    /// ln rMSSD 水平 + 3 个回归项，先验协方差**对角**。
    /// β1、β2 先验 SD 取规格 5.3 的 0.03、0.04；β3 取 0.1 示例值。
    /// 对角先验让「β 的后验符号」可以由残差符号与回归量符号直接推出。
    private func lnRMSSDRegressionState() -> FeatureFilterState {
        FeatureFilterState(dlm: DLMState(
            prior: [4.0, 0, 0, 0],
            covariance: diagonal([0.36, 0.0009, 0.0016, 0.01]),
            degreesOfFreedom: 5, scale: 0.0225
        ))
    }

    /// 呼吸率单水平先验：14.0 rpm、先验 SD 1.0（规格 5.6 表）、观测噪声 1.0²（规格 5.6）。
    private func respiratoryState() -> FeatureFilterState {
        FeatureFilterState(dlm: DLMState(
            prior: [14.0], covariance: [1.0], degreesOfFreedom: 5, scale: 1.0
        ))
    }

    /// 步数：水平 8000 步、工作日项 +500 步；观测噪声 2500²（R-4-2 补值）。
    private func stepsState() -> FeatureFilterState {
        FeatureFilterState(dlm: DLMState(
            prior: [8000, 500],
            covariance: diagonal([1_000_000, 10_000]),
            degreesOfFreedom: 5, scale: 6_250_000
        ))
    }

    private func diagonal(_ values: [Double]) -> [Double] {
        let n = values.count
        var matrix = [Double](repeating: 0, count: n * n)
        for (i, value) in values.enumerated() { matrix[i * n + i] = value }
        return matrix
    }

    /// 三个回归项齐全、工作日。
    private let fullRegressors = Regressors(values: [0.8, -0.3, 0.5], indicator: 1, phase: nil)
    /// 协变量缺失（R-5-1：任一回归项缺失则 values 为 nil），工作日项照常。
    private let noValueRegressors = Regressors(values: nil, indicator: 1, phase: nil)

    /// 全局约束要求的浮点断言形式：abs(a − b) <= tol。
    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    /// 一个「正常」的打分夜，周期时区 +08:00。
    /// slowWaveTime 80 分钟 ≥ 30 分钟，保证 hrvNoiseMultiplier 不因慢波过短而 ×4（Task 1：慢波未知也按不足处理）。
    private func row(
        day: Int,
        labels: Set<ContextLabel> = [],
        lnRMSSD: Double? = 4.2,
        sleepRHR: Double? = 52,
        spo2: Double? = 96.5,
        skinTemp: Double? = 33.4,
        isCalibrating: Bool = false,
        isScored: Bool = true,
        totalSleepTime: TimeInterval? = 27000,
        slowWaveTime: TimeInterval? = 4800,
        respiratoryRate: Double? = 14.2,
        sleepOnset: Date? = nil,
        timezoneOffset: TimeInterval = 8 * 3600,
        steps: Double? = 8200,
        walkingSpeed: Double? = 1.3,
        vo2Max: Double? = nil,
        standHours: Double? = 11
    ) -> FeatureRow {
        // R-1-1：cycleStart = 主睡眠入睡时刻。这里取当地 23:00（15:00Z）；FeatureFilter 不读 cycleStart，值只求合理。
        let defaultStart = Date(timeIntervalSince1970: TimeInterval(day) * 86400 + 15 * 3600)
        return FeatureRow(
            cycleID: CycleID("c\(day)"),
            cycleStart: sleepOnset ?? defaultStart,
            timezoneOffset: timezoneOffset,
            labels: labels,
            lnRMSSD: lnRMSSD, sleepRHR: sleepRHR, spo2: spo2, skinTemp: skinTemp,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: 5400, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: nil,
            strain: 10.5,
            steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours
        )
    }

    /// 整个周期缺失（占位行）。
    private func missingRow(day: Int) -> FeatureRow {
        FeatureRow.missing(
            cycleID: CycleID("m\(day)"),
            cycleStart: Date(timeIntervalSince1970: TimeInterval(day) * 86400 + 15 * 3600),
            timezoneOffset: 8 * 3600
        )
    }

    // MARK: - mask（规格 5.2 表「对模型的影响」列 + R-6-1 按键区分）

    @Test("无标签且 CUSUM 未冻结时所有特征全量更新")
    func maskAllByDefault() {
        for key in FeatureKey.allCases {
            #expect(FeatureFilter.mask(key: key, labels: [], cusumFrozen: false) == .all, "\(key)")
        }
    }

    @Test("TRAVEL 夜所有特征都不入滤波")
    func travelMasksEveryKey() {
        for key in FeatureKey.allCases {
            #expect(FeatureFilter.mask(key: key, labels: [.travel], cusumFrozen: false) == UpdateMask.none, "\(key)")
        }
    }

    @Test("TRAINING 夜只有 lnRMSSD 与 sleepRHR 冻结水平、只学 β，其余特征照常", arguments: FeatureKey.allCases)
    func trainingMasksOnlyCovariateKeys(key: FeatureKey) {
        // 规格 5.3：只有 ln rMSSD 与睡眠 RHR 两个模型有协变量；「只允许更新 β」对其它特征没有意义（R-6-1）。
        // 这里用字面量而不是 EngineParameters 的集合，常量写错时这条要能失败。
        let covariate: Set<FeatureKey> = [.lnRMSSD, .sleepRHR]
        let expected: UpdateMask = covariate.contains(key) ? .regressionOnly : .all
        #expect(FeatureFilter.mask(key: key, labels: [.training], cusumFrozen: false) == expected)
    }

    @Test("CUSUM 冻结只作用于五个生理特征", arguments: FeatureKey.allCases)
    func cusumFreezeMasksOnlyPhysiologicalKeys(key: FeatureKey) {
        // 规格 7.1：CUSUM 统计量 > 0 期间冻结第 5 节 DLM 的水平更新；R-6-1：只冻结生理特征，
        // 行为特征与 vo2Max / walkingSpeed 与 RHR 的疑似漂移无关。
        let physiological: Set<FeatureKey> = [.lnRMSSD, .sleepRHR, .respiratoryRate, .skinTemp, .spo2]
        let expected: UpdateMask = physiological.contains(key) ? .regressionOnly : .all
        #expect(FeatureFilter.mask(key: key, labels: [], cusumFrozen: true) == expected)
    }

    @Test(
        // EXOGENOUS / TRANSIENT_IMMUNE 的「不改掩码」是本任务对 TRANSIENT_IMMUNE 的扩大解释（规格原文只对
        // EXOGENOUS 写「视为缺失」）：两者都通过 observationValue 把 HRV/RHR 置 nil，不走这里的掩码路径；
        // 理由见 FeatureFilter.observationValue 的文档。
        "LATE / WEEKEND / EXOGENOUS / TRANSIENT_IMMUNE 单独出现不改任何特征的掩码",
        arguments: [ContextLabel.late, .weekend, .exogenous, .transientImmune]
    )
    func neutralLabelsKeepFullUpdate(label: ContextLabel) {
        // LATE / WEEKEND 规格写「正常更新」；EXOGENOUS / TRANSIENT_IMMUNE 通过把 HRV/RHR 观测置 nil 起作用，不走掩码。
        for key in FeatureKey.allCases {
            #expect(FeatureFilter.mask(key: key, labels: [label], cusumFrozen: false) == .all, "\(label) \(key)")
        }
    }

    @Test("TRAVEL 优先于 TRAINING 与 CUSUM 冻结；TRAINING 不吞并 CUSUM 冻结")
    func travelWins() {
        #expect(FeatureFilter.mask(key: .lnRMSSD, labels: [.travel, .training], cusumFrozen: true) == UpdateMask.none)
        #expect(FeatureFilter.mask(key: .steps, labels: [.travel], cusumFrozen: true) == UpdateMask.none)
        // 审查发现 4：TRAINING 命中（非协变量键提前返回 .all）不能让 CUSUM 冻结判定被跳过——
        // 无协变量的生理特征在 TRAINING 夜仍应因 CUSUM 冻结而 .regressionOnly；行为特征两者都不影响。
        #expect(FeatureFilter.mask(key: .respiratoryRate, labels: [.training], cusumFrozen: true) == .regressionOnly)
        #expect(FeatureFilter.mask(key: .steps, labels: [.training], cusumFrozen: true) == .all)
    }

    @Test("回归块键集合与 FeatureModelSpecs 的状态布局一致")
    func covariateKeysMatchFeatureModelSpecs() {
        // mask 的 TRAINING 规则按键集合判，step 的协变量缺失规则按 spec 的块布局判；两者必须是同一件事。
        let profiles = [
            UserProfile(sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil),
            UserProfile(sex: .female, ageYears: 30, isRegularlyTrained: true, menstrualCycleLengthDays: 28),
        ]
        for profile in profiles {
            let withRegression = Set(FeatureKey.allCases.filter { key in
                FeatureModelSpecs.spec(for: key, profile: profile).blocks.contains { block in
                    if case .regression = block { return true }
                    return false
                }
            })
            #expect(withRegression == EngineParameters.FeatureModel.covariateFeatureKeys, "\(profile.sex)")
            #expect(withRegression == [.lnRMSSD, .sleepRHR], "\(profile.sex)")
        }
    }

    // MARK: - observationValue

    @Test(
        "EXOGENOUS / TRANSIENT_IMMUNE 下 HRV 与 RHR 视为缺失，其余通道照常",
        arguments: [ContextLabel.exogenous, .transientImmune]
    )
    func autonomicChannelsHiddenByLabel(label: ContextLabel) {
        let r = row(day: 1, labels: [label])
        #expect(FeatureFilter.observationValue(key: .lnRMSSD, row: r) == nil)
        #expect(FeatureFilter.observationValue(key: .sleepRHR, row: r) == nil)
        // 规格 5.2：EXOGENOUS「睡眠字段照常记录」；皮温、SpO2 也不在被遮蔽之列
        #expect(FeatureFilter.observationValue(key: .respiratoryRate, row: r) == 14.2)
        #expect(FeatureFilter.observationValue(key: .skinTemp, row: r) == 33.4)
        #expect(FeatureFilter.observationValue(key: .spo2, row: r) == 96.5)
        #expect(FeatureFilter.observationValue(key: .totalSleepTime, row: r) == 450)
        #expect(FeatureFilter.observationValue(key: .steps, row: r) == 8200)
    }

    @Test("未打分夜的 recovery 四字段视为缺失，睡眠与 Apple 字段照常")
    func unscoredHidesRecoveryFields() {
        // 规格 5.7：score_state == SCORED 才入模
        let r = row(day: 1, isScored: false)
        for key in [FeatureKey.lnRMSSD, .sleepRHR, .spo2, .skinTemp] {
            #expect(FeatureFilter.observationValue(key: key, row: r) == nil, "\(key)")
        }
        #expect(FeatureFilter.observationValue(key: .respiratoryRate, row: r) == 14.2)
        #expect(FeatureFilter.observationValue(key: .totalSleepTime, row: r) == 450)
        #expect(FeatureFilter.observationValue(key: .steps, row: r) == 8200)
    }

    @Test("打分且无标签时 recovery 四字段直通")
    func scoredPassesRecoveryFields() {
        let r = row(day: 1)
        #expect(FeatureFilter.observationValue(key: .lnRMSSD, row: r) == 4.2)
        #expect(FeatureFilter.observationValue(key: .sleepRHR, row: r) == 52)
        #expect(FeatureFilter.observationValue(key: .spo2, row: r) == 96.5)
        #expect(FeatureFilter.observationValue(key: .skinTemp, row: r) == 33.4)
    }

    @Test("总睡眠时长以分钟入模")
    func totalSleepTimeInMinutes() {
        // 27000 秒 = 450 分钟；规格 5.6 的观测噪声初值「TST 33 min」与此同量纲（R-4-7）
        #expect(FeatureFilter.observationValue(key: .totalSleepTime, row: row(day: 1, totalSleepTime: 27000)) == 450)
    }

    @Test("入睡钟点按周期时区取，以正午为零点，跨午夜连续")
    func sleepOnsetHoursAnchoredAtNoon() throws {
        // 1970-01-02 15:00:00Z。周期时区 +08:00 → 当地 23:00 → 距正午 11 h
        let instant = Date(timeIntervalSince1970: 86400 + 15 * 3600)
        let elevenPM = row(day: 1, sleepOnset: instant, timezoneOffset: 8 * 3600)
        // 同一时刻在 UTC 下是 15:00 → 3 h：用的是行自己的时区，不是固定时区
        let threePM = row(day: 1, sleepOnset: instant, timezoneOffset: 0)
        // 16:30Z → 当地次日 00:30 → 12.5 h（按午夜为零点会得到 0.5，与 23:00 的 23.0 相差 22.5 h）
        let halfPastMidnight = row(
            day: 1, sleepOnset: Date(timeIntervalSince1970: 86400 + 16 * 3600 + 1800), timezoneOffset: 8 * 3600
        )
        // 19:00Z → 当地 03:00 → 15 h
        let threeAM = row(day: 1, sleepOnset: Date(timeIntervalSince1970: 86400 + 19 * 3600), timezoneOffset: 8 * 3600)
        // 04:00Z → 当地 12:00 → 0 h（锚点本身）
        let noon = row(day: 1, sleepOnset: Date(timeIntervalSince1970: 86400 + 4 * 3600), timezoneOffset: 8 * 3600)

        let a = try #require(FeatureFilter.observationValue(key: .sleepOnsetShift, row: elevenPM))
        let b = try #require(FeatureFilter.observationValue(key: .sleepOnsetShift, row: halfPastMidnight))
        let c = try #require(FeatureFilter.observationValue(key: .sleepOnsetShift, row: threeAM))
        let d = try #require(FeatureFilter.observationValue(key: .sleepOnsetShift, row: noon))
        let e = try #require(FeatureFilter.observationValue(key: .sleepOnsetShift, row: threePM))
        // 容差 1e-9：只涉及整数秒的加减、取余与一次除法，舍入误差远小于此
        #expect(isApproximatelyEqual(a, 11.0, tolerance: 1e-9))
        #expect(isApproximatelyEqual(b, 12.5, tolerance: 1e-9))
        #expect(isApproximatelyEqual(c, 15.0, tolerance: 1e-9))
        #expect(isApproximatelyEqual(d, 0.0, tolerance: 1e-9))
        #expect(isApproximatelyEqual(e, 3.0, tolerance: 1e-9))
        #expect(isApproximatelyEqual(b - a, 1.5, tolerance: 1e-9))
    }

    @Test("睡眠字段缺失时对应特征为 nil")
    func missingSleepFieldsAreNil() {
        let r = row(day: 1, totalSleepTime: nil, respiratoryRate: nil, sleepOnset: nil)
        #expect(FeatureFilter.observationValue(key: .totalSleepTime, row: r) == nil)
        #expect(FeatureFilter.observationValue(key: .respiratoryRate, row: r) == nil)
        #expect(FeatureFilter.observationValue(key: .sleepOnsetShift, row: r) == nil)
    }

    @Test("Apple 日聚合字段直通，VO2 max 无新估计时为 nil")
    func appleDailyFieldsPassThrough() {
        let r = row(day: 1, vo2Max: 41.5)
        #expect(FeatureFilter.observationValue(key: .steps, row: r) == 8200)
        #expect(FeatureFilter.observationValue(key: .walkingSpeed, row: r) == 1.3)
        #expect(FeatureFilter.observationValue(key: .standHours, row: r) == 11)
        #expect(FeatureFilter.observationValue(key: .vo2Max, row: r) == 41.5)
        #expect(FeatureFilter.observationValue(key: .vo2Max, row: row(day: 2)) == nil)
    }

    @Test("占位行的每个特征都是 nil")
    func placeholderRowIsNilForEveryKey() {
        for key in FeatureKey.allCases {
            #expect(FeatureFilter.observationValue(key: key, row: missingRow(day: 1)) == nil, "\(key)")
        }
    }

    // MARK: - step：掩码接线

    @Test("无标签夜：水平向观测移动，创新与 d_t 都等于观测减先验水平")
    func plainNightUpdatesLevel() throws {
        var state = lnRMSSDRegressionState()
        let step = try #require(FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelRegressionSpec,
            row: row(day: 1, lnRMSSD: 4.5), regressors: fullRegressors, cusumFrozen: false
        ))
        #expect(state.dlm.mean[0] > 4.0)
        #expect(state.dlm.mean[0] < 4.5)
        // β 先验均值为 0，所以 f = a_level = 4.0；e = y − f = 0.5，d_t = y − a_level = 0.5。容差 1e-12，只涉及减法
        let innovation = try #require(step.innovation)
        let deviation = try #require(step.deviationFromLevel)
        #expect(isApproximatelyEqual(innovation, 0.5, tolerance: 1e-12))
        #expect(isApproximatelyEqual(deviation, 0.5, tolerance: 1e-12))
        #expect(state.consecutiveMissing == 0)
        #expect(state.scoredNightCount == 1)
    }

    @Test("TRAVEL 夜观测保留但不入滤波：均值不动、协方差按折扣推进、创新为 nil、不算缺失")
    func travelNightDoesNotUpdate() throws {
        var state = lnRMSSDRegressionState()
        let step = try #require(FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelRegressionSpec,
            row: row(day: 1, labels: [.travel], lnRMSSD: 4.5), regressors: fullRegressors, cusumFrozen: false
        ))
        // 掩码 none：后验 = 折扣后的先验。G = I 下 a = m，均值逐分量不变。容差 1e-12
        for (i, expected) in [4.0, 0, 0, 0].enumerated() {
            #expect(isApproximatelyEqual(state.dlm.mean[i], expected, tolerance: 1e-12), "分量 \(i)")
        }
        // 协方差已按 δ_level 折扣（R_00 = C_00/0.97）：证明 DLM 被推进了一天，而不是根本没调。容差 1e-12
        #expect(isApproximatelyEqual(state.dlm.covariance[0], 0.36 / Self.levelDiscount, tolerance: 1e-12))
        // R-3-6：.none 与缺失同形
        #expect(step.innovation == nil)
        #expect(step.deviationFromLevel == nil)
        // 观测在、只是不入滤波：不算缺失，算 SCORED 夜
        #expect(state.consecutiveMissing == 0)
        #expect(state.scoredNightCount == 1)
    }

    @Test(
        "TRAINING 夜与 CUSUM 冻结期：lnRMSSD 水平固定在先验均值，β 按残差与回归量的符号学习",
        arguments: [(Set<ContextLabel>([.training]), false), (Set<ContextLabel>(), true)]
    )
    func levelFrozenRegressionLearns(labels: Set<ContextLabel>, frozen: Bool) throws {
        var state = lnRMSSDRegressionState()
        let step = try #require(FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelRegressionSpec,
            row: row(day: 1, labels: labels, lnRMSSD: 4.5), regressors: fullRegressors, cusumFrozen: frozen
        ))
        // regressionOnly：「水平固定在先验均值」。容差 1e-12
        #expect(isApproximatelyEqual(state.dlm.mean[0], 4.0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(step.level, 4.0, tolerance: 1e-12))
        // 残差 +0.5、回归量 [+0.8, −0.3, +0.5]、对角先验 → β 后验均值的符号与回归量相同
        #expect(state.dlm.mean[1] > 0)
        #expect(state.dlm.mean[2] < 0)
        #expect(state.dlm.mean[3] > 0)
        // d_t 仍给出（TRAINING 夜的偏离量供状态项使用）
        let deviation = try #require(step.deviationFromLevel)
        #expect(isApproximatelyEqual(deviation, 0.5, tolerance: 1e-12))
    }

    @Test("CUSUM 冻结对无回归块的生理特征退化为不更新，对行为特征不生效")
    func cusumFreezeWithoutRegressionBlock() throws {
        var rr = respiratoryState()
        let before = rr
        let rrStep = try #require(FeatureFilter.step(
            &rr, key: .respiratoryRate, spec: levelOnlySpec, row: row(day: 1), regressors: nil, cusumFrozen: true
        ))
        // 没有回归块可更新：均值不动，协方差只按折扣推进，n、S 不变（R-3-3）
        #expect(isApproximatelyEqual(rr.dlm.mean[0], 14.0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(rr.dlm.covariance[0], 1.0 / Self.levelDiscount, tolerance: 1e-12))
        #expect(rr.dlm.degreesOfFreedom == before.dlm.degreesOfFreedom)
        #expect(rr.dlm.scale == before.dlm.scale)
        // 预测量与掩码无关（R-3-6）：创新 e = 14.2 − 14.0 照样给出
        let innovation = try #require(rrStep.innovation)
        #expect(isApproximatelyEqual(innovation, 0.2, tolerance: 1e-12))

        var steps = stepsState()
        _ = try #require(FeatureFilter.step(
            &steps, key: .steps, spec: levelIndicatorSpec,
            row: row(day: 1, steps: 9000), regressors: noValueRegressors, cusumFrozen: true
        ))
        // 行为特征不受 CUSUM 冻结影响：观测 9000 > 预测 8500，水平上移
        #expect(steps.dlm.mean[0] > 8000)
    }

    @Test("TRAINING 夜对无回归块的特征照常更新")
    func trainingDoesNotAffectFeaturesWithoutRegression() throws {
        var rr = respiratoryState()
        _ = try #require(FeatureFilter.step(
            &rr, key: .respiratoryRate, spec: levelOnlySpec,
            row: row(day: 1, labels: [.training]), regressors: nil, cusumFrozen: false
        ))
        #expect(rr.dlm.mean[0] > 14.0)
    }

    @Test("协变量缺失：lnRMSSD 该夜不入滤波，呼吸率照常，行为特征仍用工作日项")
    func missingCovariatesSkipOnlyCovariateKeys() throws {
        // R-6-1：regressors.values == nil 且特征有回归块 → .none；其它特征照常用 indicator / phase
        var hrv = lnRMSSDRegressionState()
        let hrvStep = try #require(FeatureFilter.step(
            &hrv, key: .lnRMSSD, spec: levelRegressionSpec,
            row: row(day: 1, lnRMSSD: 4.5), regressors: noValueRegressors, cusumFrozen: false
        ))
        for (i, expected) in [4.0, 0, 0, 0].enumerated() {
            #expect(isApproximatelyEqual(hrv.dlm.mean[i], expected, tolerance: 1e-12), "分量 \(i)")
        }
        #expect(isApproximatelyEqual(hrv.dlm.covariance[0], 0.36 / Self.levelDiscount, tolerance: 1e-12))
        #expect(hrvStep.innovation == nil)
        #expect(hrvStep.deviationFromLevel == nil)
        // 观测在：不算缺失，算 SCORED 夜（规格 5.6「前 14 个 SCORED 夜只累积」正是这种夜）
        #expect(hrv.consecutiveMissing == 0)
        #expect(hrv.scoredNightCount == 1)

        var rr = respiratoryState()
        _ = try #require(FeatureFilter.step(
            &rr, key: .respiratoryRate, spec: levelOnlySpec,
            row: row(day: 1), regressors: noValueRegressors, cusumFrozen: false
        ))
        #expect(rr.dlm.mean[0] > 14.0)

        var steps = stepsState()
        let stepsStep = try #require(FeatureFilter.step(
            &steps, key: .steps, spec: levelIndicatorSpec,
            row: row(day: 1, steps: 9000), regressors: noValueRegressors, cusumFrozen: false
        ))
        // 工作日项 1 进了观测向量：f = 8000 + 500 × 1。容差 1e-9（两个整数的加法）
        #expect(isApproximatelyEqual(stepsStep.forecastMean, 8500, tolerance: 1e-9))
        #expect(steps.dlm.mean[0] > 8000)
    }

    @Test("有回归量但特征没有回归块：照常用 indicator，回归量本身不影响它")
    func fullRegressorsIgnoredByFeaturesWithoutRegressionBlock() throws {
        // 审查发现 1：Task 14 把 CovariateBuilder 的返回值「原样」传给全部 11 个键（契约修订第 5 条），
        // 第 15 夜起 values 非 nil，会送进 steps / respiratoryRate 这类没有回归块的键。必须验证
        // regressionColumns == 0 分支先于「values 是否为 nil」判断，否则这里会被误判为长度不符而返回 nil。
        var steps = stepsState()
        let stepsStep = try #require(FeatureFilter.step(
            &steps, key: .steps, spec: levelIndicatorSpec,
            row: row(day: 1, steps: 9000), regressors: fullRegressors, cusumFrozen: false
        ))
        #expect(isApproximatelyEqual(stepsStep.forecastMean, 8500, tolerance: 1e-9))
        #expect(steps.dlm.mean[0] > 8000)

        var rr = respiratoryState()
        let rrStep = try #require(FeatureFilter.step(
            &rr, key: .respiratoryRate, spec: levelOnlySpec,
            row: row(day: 1), regressors: fullRegressors, cusumFrozen: false
        ))
        #expect(rr.dlm.mean[0] > 14.0)
        #expect(rrStep.innovation != nil)
    }

    @Test("regressors 参数为 nil：等同协变量缺失，工作日项按 0")
    func nilRegressorsParameter() throws {
        var steps = stepsState()
        let stepsStep = try #require(FeatureFilter.step(
            &steps, key: .steps, spec: levelIndicatorSpec,
            row: row(day: 1, steps: 9000), regressors: nil, cusumFrozen: false
        ))
        // indicator 0：f = 8000 + 500 × 0
        #expect(isApproximatelyEqual(stepsStep.forecastMean, 8000, tolerance: 1e-9))

        var hrv = lnRMSSDRegressionState()
        let hrvStep = try #require(FeatureFilter.step(
            &hrv, key: .lnRMSSD, spec: levelRegressionSpec,
            row: row(day: 1, lnRMSSD: 4.5), regressors: nil, cusumFrozen: false
        ))
        #expect(hrvStep.innovation == nil)
        #expect(isApproximatelyEqual(hrv.dlm.mean[0], 4.0, tolerance: 1e-12))
    }

    // MARK: - step：噪声倍数

    @Test("校准期夜 HRV 与 RHR 观测噪声方差 ×4：一步预测尺度恰好增加 3·S，呼吸率不受影响")
    func calibratingInflatesForecastScale() throws {
        let plain = row(day: 1)
        let calibrating = row(day: 1, isCalibrating: true)
        // 单水平块时 Q = C/δ + S·k_obs，在更新前算、只依赖先验与噪声倍数；k_obs 从 1 变 4 让 Q 恰好增加 3·S = 3 × 0.0225。
        for key in [FeatureKey.lnRMSSD, .sleepRHR] {
            var a = lnRMSSDLevelState()
            var b = lnRMSSDLevelState()
            let stepA = try #require(FeatureFilter.step(
                &a, key: key, spec: levelOnlySpec, row: plain, regressors: nil, cusumFrozen: false
            ))
            let stepB = try #require(FeatureFilter.step(
                &b, key: key, spec: levelOnlySpec, row: calibrating, regressors: nil, cusumFrozen: false
            ))
            // 容差 1e-12：两个 Q 只差一次加法，舍入误差在 1e-16 量级
            #expect(isApproximatelyEqual(stepB.forecastScale - stepA.forecastScale, 3 * 0.0225, tolerance: 1e-12), "\(key)")
        }
        var c = respiratoryState()
        var d = respiratoryState()
        let stepC = try #require(FeatureFilter.step(
            &c, key: .respiratoryRate, spec: levelOnlySpec, row: plain, regressors: nil, cusumFrozen: false
        ))
        let stepD = try #require(FeatureFilter.step(
            &d, key: .respiratoryRate, spec: levelOnlySpec, row: calibrating, regressors: nil, cusumFrozen: false
        ))
        #expect(stepD.forecastScale == stepC.forecastScale)
    }

    @Test("慢波不足的夜只有 HRV 观测噪声 ×4，RHR 不受影响")
    func shortSlowWaveOnlyInflatesHRV() throws {
        // 规格 5.6：慢波睡眠 <30 分钟 → 该夜 HRV 观测噪声方差 ×4；RHR 没有这条规则。
        // 若实现对两个键都取 hrvNoiseMultiplier，sleepRHR 这里会多出 3·S。
        let plain = row(day: 1)
        let shortSlowWave = row(day: 1, slowWaveTime: 1500)
        var a = lnRMSSDLevelState()
        var b = lnRMSSDLevelState()
        let hrvPlain = try #require(FeatureFilter.step(
            &a, key: .lnRMSSD, spec: levelOnlySpec, row: plain, regressors: nil, cusumFrozen: false
        ))
        let hrvShort = try #require(FeatureFilter.step(
            &b, key: .lnRMSSD, spec: levelOnlySpec, row: shortSlowWave, regressors: nil, cusumFrozen: false
        ))
        #expect(isApproximatelyEqual(hrvShort.forecastScale - hrvPlain.forecastScale, 3 * 0.0225, tolerance: 1e-12))

        var c = lnRMSSDLevelState()
        var d = lnRMSSDLevelState()
        let rhrPlain = try #require(FeatureFilter.step(
            &c, key: .sleepRHR, spec: levelOnlySpec, row: plain, regressors: nil, cusumFrozen: false
        ))
        let rhrShort = try #require(FeatureFilter.step(
            &d, key: .sleepRHR, spec: levelOnlySpec, row: shortSlowWave, regressors: nil, cusumFrozen: false
        ))
        #expect(rhrShort.forecastScale == rhrPlain.forecastScale)
    }

    // MARK: - step：硬件更换

    @Test("硬件更换期过程噪声 ×10：一步预测尺度按水平过程噪声 ×10 增加，倒计时随之减一")
    func hardwareChangeInflatesForecastScale() throws {
        var plain = lnRMSSDLevelState()
        var changed = lnRMSSDLevelState()
        changed.hardwareChangeDaysRemaining = 1
        let r = row(day: 1)
        let stepPlain = try #require(FeatureFilter.step(
            &plain, key: .lnRMSSD, spec: levelOnlySpec, row: r, regressors: nil, cusumFrozen: false
        ))
        let stepChanged = try #require(FeatureFilter.step(
            &changed, key: .lnRMSSD, spec: levelOnlySpec, row: r, regressors: nil, cusumFrozen: false
        ))
        // R4-4-1：k 倍过程噪声只加在水平那一格，R₀₀ = C/δ + (k − 1)·W_level，W_level = C/δ − C，
        // ΔQ = C·(k − 1)(1 − δ)/δ = 0.36 × 9 × 0.03 / 0.97。容差 1e-9（若倍数没生效，ΔQ = 0，差 0.1）
        let expectedDelta = 0.36 * (EngineParameters.hardwareChangeProcessNoiseMultiplier - 1)
            * (1 - Self.levelDiscount) / Self.levelDiscount
        #expect(EngineParameters.hardwareChangeProcessNoiseMultiplier == 10)   // 规格 5.7
        #expect(isApproximatelyEqual(stepChanged.forecastScale - stepPlain.forecastScale, expectedDelta, tolerance: 1e-9))
        #expect(changed.hardwareChangeDaysRemaining == 0)
        #expect(plain.hardwareChangeDaysRemaining == 0)
    }

    @Test("硬件更换倒计时 14 天逐日递减到 0，缺失日也计数，归零后倍数回到 1")
    func hardwareChangeCountdown() throws {
        #expect(EngineParameters.hardwareChangeDurationDays == 14)   // 规格 5.7
        var state = lnRMSSDLevelState()
        state.hardwareChangeDaysRemaining = EngineParameters.hardwareChangeDurationDays
        // 第 1 天缺失：倒计时按日历天走，不看观测（规格说的是「持续 14 天」，不是「14 个观测」）
        _ = FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelOnlySpec, row: missingRow(day: 1), regressors: nil, cusumFrozen: false
        )
        #expect(state.hardwareChangeDaysRemaining == 13)
        for day in 2...14 {
            _ = FeatureFilter.step(
                &state, key: .lnRMSSD, spec: levelOnlySpec, row: row(day: day), regressors: nil, cusumFrozen: false
            )
            #expect(state.hardwareChangeDaysRemaining == 14 - day, "第 \(day) 天")
        }
        #expect(state.hardwareChangeDaysRemaining == 0)

        // 第 15 天：倍数已回到 1。用步前状态算期望 Q = C/δ + S·1（正常夜 k_obs = 1）；
        // 若 ×10 还在生效，Q 会是 C/δ′ + S，差约 0.27·C/δ。容差 1e-12
        let c = state.dlm.covariance[0]
        let s = state.dlm.scale
        let step15 = try #require(FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelOnlySpec, row: row(day: 15), regressors: nil, cusumFrozen: false
        ))
        #expect(isApproximatelyEqual(step15.forecastScale, c / Self.levelDiscount + s, tolerance: 1e-12))
        #expect(state.hardwareChangeDaysRemaining == 0)
    }

    // MARK: - step：计数

    @Test("连续缺失计数：观测缺失递增，出现观测即清零，TRAVEL 有观测不算缺失")
    func consecutiveMissingCounts() {
        var state = lnRMSSDLevelState()
        _ = FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelOnlySpec, row: missingRow(day: 1), regressors: nil, cusumFrozen: false
        )
        #expect(state.consecutiveMissing == 1)
        // EXOGENOUS 夜 lnRMSSD 视为缺失，也计入
        _ = FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelOnlySpec, row: row(day: 2, labels: [.exogenous]), regressors: nil, cusumFrozen: false
        )
        #expect(state.consecutiveMissing == 2)
        // 未打分夜同样缺失
        _ = FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelOnlySpec, row: row(day: 3, isScored: false), regressors: nil, cusumFrozen: false
        )
        #expect(state.consecutiveMissing == 3)
        // 打分但该字段本身缺失
        _ = FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelOnlySpec, row: row(day: 4, lnRMSSD: nil), regressors: nil, cusumFrozen: false
        )
        #expect(state.consecutiveMissing == 4)
        // TRAVEL：观测在、只是不入滤波，计数清零
        _ = FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelOnlySpec, row: row(day: 5, labels: [.travel]), regressors: nil, cusumFrozen: false
        )
        #expect(state.consecutiveMissing == 0)
        // 再缺一天从 1 重新数
        _ = FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelOnlySpec, row: missingRow(day: 6), regressors: nil, cusumFrozen: false
        )
        #expect(state.consecutiveMissing == 1)
    }

    @Test("SCORED 夜计数只在打分且该特征观测非 nil 时递增，与掩码无关")
    func scoredNightCounting() {
        var state = lnRMSSDLevelState()
        func advance(_ r: FeatureRow) {
            _ = FeatureFilter.step(
                &state, key: .lnRMSSD, spec: levelOnlySpec, row: r, regressors: nil, cusumFrozen: false
            )
        }
        advance(row(day: 1))
        #expect(state.scoredNightCount == 1)
        advance(row(day: 2, labels: [.exogenous]))          // 打分但 lnRMSSD 被标签遮蔽
        #expect(state.scoredNightCount == 1)
        advance(row(day: 3, isScored: false))               // 未打分
        #expect(state.scoredNightCount == 1)
        advance(row(day: 4, lnRMSSD: nil))                  // 打分但该字段缺失
        #expect(state.scoredNightCount == 1)
        advance(row(day: 5, isCalibrating: true))           // 校准期仍是 SCORED，计入（规格 5.7）
        #expect(state.scoredNightCount == 2)
        advance(row(day: 6, labels: [.travel]))             // TRAVEL：观测在，掩码 none，仍计入
        #expect(state.scoredNightCount == 3)
        advance(missingRow(day: 7))
        #expect(state.scoredNightCount == 3)
    }

    @Test("未打分但睡眠字段在场：呼吸率不算 SCORED 夜，但也不算缺失")
    func unscoredNightWithSleepFieldCountsNeither() {
        // 审查发现 2：respiratoryRate 不受 isScored 门控（observationValue 对它不看 isScored），
        // 所以「isScored 且观测非 nil」这句话在只用 .lnRMSSD 的计数测试里从未被真正考验过——
        // lnRMSSD 非 nil 已经蕴含 isScored == true。这里用 respiratoryRate 单独考验 `if row.isScored` 那一行。
        var state = respiratoryState()
        _ = FeatureFilter.step(&state, key: .respiratoryRate, spec: levelOnlySpec,
                               row: missingRow(day: 1), regressors: nil, cusumFrozen: false)
        #expect(state.consecutiveMissing == 1)
        _ = FeatureFilter.step(&state, key: .respiratoryRate, spec: levelOnlySpec,
                               row: row(day: 2, isScored: false), regressors: nil, cusumFrozen: false)
        #expect(state.consecutiveMissing == 0)      // 观测在，不算缺失
        #expect(state.scoredNightCount == 0)        // 未打分，不算 SCORED
        _ = FeatureFilter.step(&state, key: .respiratoryRate, spec: levelOnlySpec,
                               row: row(day: 3), regressors: nil, cusumFrozen: false)
        #expect(state.scoredNightCount == 1)
    }

    @Test("新建状态三个计数都是 0")
    func freshStateHasZeroCounters() {
        let state = lnRMSSDLevelState()
        #expect(state.scoredNightCount == 0)
        #expect(state.hardwareChangeDaysRemaining == 0)
        #expect(state.consecutiveMissing == 0)
    }

    // MARK: - step：守卫与确定性

    @Test("状态布局与 spec 不匹配时返回 nil 且状态不变")
    func layoutMismatchReturnsNil() {
        // 1 维状态配 4 维 spec
        var state = lnRMSSDLevelState()
        let before = state
        let result = FeatureFilter.step(
            &state, key: .lnRMSSD, spec: levelRegressionSpec, row: row(day: 1), regressors: fullRegressors, cusumFrozen: false
        )
        #expect(result == nil)
        #expect(state == before)

        // 回归项个数 2 配 regression(count: 3)
        var state4 = lnRMSSDRegressionState()
        let before4 = state4
        let short = Regressors(values: [0.8, -0.3], indicator: 1, phase: nil)
        let result4 = FeatureFilter.step(
            &state4, key: .lnRMSSD, spec: levelRegressionSpec, row: row(day: 1), regressors: short, cusumFrozen: false
        )
        #expect(result4 == nil)
        #expect(state4 == before4)

        // 审查发现 3：维数对、协方差长度错（解码自旧快照的形状）。DLMState 的 mean/covariance 是 public var，
        // Codable 解码不经 init 的 precondition，所以这种「维数对但协方差长度不对」的状态是可能出现的数据。
        var badCovariance = lnRMSSDLevelState()
        badCovariance.dlm.covariance = [0.36, 0, 0, 0.36]
        let beforeBad = badCovariance
        let resultBad = FeatureFilter.step(
            &badCovariance, key: .lnRMSSD, spec: levelOnlySpec, row: row(day: 1), regressors: nil, cusumFrozen: false
        )
        #expect(resultBad == nil)
        #expect(badCovariance == beforeBad)
    }

    @Test("回放确定性：同一序列两次得到相同状态与输出，且 Codable 往返相等")
    func replayIsDeterministicAndCodable() throws {
        let rows: [FeatureRow] = [
            row(day: 1),
            missingRow(day: 2),
            row(day: 3, labels: [.training], lnRMSSD: 3.9),
            row(day: 4, labels: [.travel]),
            row(day: 5, lnRMSSD: 4.6, isCalibrating: true),
            row(day: 6, labels: [.exogenous]),
            row(day: 7, isScored: false),
            row(day: 8, lnRMSSD: 4.1, slowWaveTime: 1200),
            row(day: 9, labels: [.late, .weekend], lnRMSSD: 4.4),
            row(day: 10, lnRMSSD: 4.0),
        ]
        func run() -> (state: FeatureFilterState, steps: [DLMStep?]) {
            var state = lnRMSSDRegressionState()
            state.hardwareChangeDaysRemaining = 3
            var steps: [DLMStep?] = []
            for (i, r) in rows.enumerated() {
                // 每三天一次协变量缺失（.none），其余用完整回归项
                let reg = i.isMultiple(of: 3) ? noValueRegressors : fullRegressors
                steps.append(FeatureFilter.step(
                    &state, key: .lnRMSSD, spec: levelRegressionSpec, row: r, regressors: reg, cusumFrozen: i == 8
                ))
            }
            return (state, steps)
        }
        let first = run()
        let second = run()
        #expect(first.state == second.state)
        #expect(first.steps == second.steps)
        #expect(first.steps.allSatisfy { $0 != nil })
        #expect(first.state.hardwareChangeDaysRemaining == 0)

        let data = try JSONEncoder().encode(first.state)
        let decoded = try JSONDecoder().decode(FeatureFilterState.self, from: data)
        #expect(decoded == first.state)
        #expect(decoded.scoredNightCount == first.state.scoredNightCount)
        #expect(decoded.consecutiveMissing == first.state.consecutiveMissing)
        #expect(decoded.dlm.mean == first.state.dlm.mean)
    }
}
