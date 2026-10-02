import Foundation
import Testing
@testable import ModelEngine

/// 浮点断言：abs(a − b) <= tolerance（全局约束）。文件私有，不与其它测试文件的同名助手冲突。
private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
    abs(a - b) <= tolerance
}

@Suite("特征模型规格：状态布局、先验表、观测噪声初值")
struct FeatureModelSpecsTests {

    // 测试只断言规格与裁定里的字面数值，不引用 EngineParameters 的常量，
    // 这样常量抄错时测试会失败，而不是跟着错。

    /// 35 岁男性、非训练者、无月经记录。Natarajan 表 35 岁男 = 3.76。
    private let male35 = UserProfile(
        sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: nil
    )
    /// 30 岁女性、有月经记录、实际中位周期 31 天。
    private let female30WithCycle = UserProfile(
        sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 31
    )

    /// 协方差对角元 (i, i)，行优先扁平 dim×dim。
    private func diagonal(_ state: DLMState, _ i: Int) -> Double {
        state.covariance[i * state.mean.count + i]
    }

    // MARK: - ln rMSSD 先验表（规格 5.6）

    @Test("Natarajan 表锚点：20 岁女 4.03、20 岁男 4.19")
    func tableAnchorAt20() {
        // 容差 1e-9：锚点上插值分数为 0，只剩浮点表示误差
        #expect(isApproximatelyEqual(
            FeatureModelSpecs.lnRMSSDPriorMean(sex: .female, age: 20), 4.03, tolerance: 1e-9))
        #expect(isApproximatelyEqual(
            FeatureModelSpecs.lnRMSSDPriorMean(sex: .male, age: 20), 4.19, tolerance: 1e-9))
    }

    @Test("Natarajan 表：9 个整 5 岁锚点两性逐行匹配")
    func tableAllAnchors() {
        // 与规格 5.6 表逐行对照；任何一行抄错或插值区间错位都会失败
        let rows: [(age: Double, female: Double, male: Double)] = [
            (20, 4.03, 4.19), (25, 3.87, 3.99), (30, 3.81, 3.89),
            (35, 3.71, 3.76), (40, 3.61, 3.64), (45, 3.50, 3.53),
            (50, 3.43, 3.43), (55, 3.37, 3.37), (60, 3.33, 3.30),
        ]
        for row in rows {
            #expect(isApproximatelyEqual(
                FeatureModelSpecs.lnRMSSDPriorMean(sex: .female, age: row.age),
                row.female, tolerance: 1e-9), "女 \(row.age) 岁")
            #expect(isApproximatelyEqual(
                FeatureModelSpecs.lnRMSSDPriorMean(sex: .male, age: row.age),
                row.male, tolerance: 1e-9), "男 \(row.age) 岁")
        }
    }

    @Test("锚点之间线性插值：22.5 岁女 3.95、37 岁男 3.712")
    func linearInterpolationBetweenAnchors() {
        // 22.5 女 = (4.03 + 3.87) / 2；37 男 = 3.76 + (3.64 − 3.76) × 2/5
        #expect(isApproximatelyEqual(
            FeatureModelSpecs.lnRMSSDPriorMean(sex: .female, age: 22.5), 3.95, tolerance: 1e-9))
        #expect(isApproximatelyEqual(
            FeatureModelSpecs.lnRMSSDPriorMean(sex: .male, age: 37), 3.712, tolerance: 1e-9))
    }

    @Test(">60 岁按幂律外推：70 岁男 3.12098066、75 岁女 3.16709847")
    func powerLawBeyond60() {
        // 男：ln(44.8) − 0.804·ln(70/30)；女：ln(43.7) − 0.666·ln(75/30)。期望值离线算到 1e-10，容差 1e-6
        #expect(isApproximatelyEqual(
            FeatureModelSpecs.lnRMSSDPriorMean(sex: .male, age: 70), 3.1209806597, tolerance: 1e-6))
        #expect(isApproximatelyEqual(
            FeatureModelSpecs.lnRMSSDPriorMean(sex: .female, age: 75), 3.1670984747, tolerance: 1e-6))
    }

    @Test("60 岁整用表值不用幂律：女 3.33、男 3.30")
    func exactly60UsesTable() {
        // 幂律在 60 岁给女 3.3157、男 3.2449，与表值差 >0.01，容差 1e-9 能区分
        #expect(isApproximatelyEqual(
            FeatureModelSpecs.lnRMSSDPriorMean(sex: .female, age: 60), 3.33, tolerance: 1e-9))
        #expect(isApproximatelyEqual(
            FeatureModelSpecs.lnRMSSDPriorMean(sex: .male, age: 60), 3.30, tolerance: 1e-9))
    }

    @Test("超过 60 岁立即切到幂律：60.5 岁女 3.31018508")
    func justAbove60UsesPowerLaw() {
        // 若错误地把 60.5 夹到表末行会得到 3.33
        #expect(isApproximatelyEqual(
            FeatureModelSpecs.lnRMSSDPriorMean(sex: .female, age: 60.5), 3.3101850772, tolerance: 1e-6))
    }

    @Test("低于 20 岁取 20 岁表值")
    func under20ClampsToFirstRow() {
        #expect(isApproximatelyEqual(
            FeatureModelSpecs.lnRMSSDPriorMean(sex: .female, age: 15), 4.03, tolerance: 1e-9))
        #expect(isApproximatelyEqual(
            FeatureModelSpecs.lnRMSSDPriorMean(sex: .male, age: 0), 4.19, tolerance: 1e-9))
    }

    // MARK: - 状态布局（规格 5.1、7.2）

    @Test("生理特征布局：HRV 水平+回归，RHR/VO2/步速趋势，RR/皮温/SpO2 纯水平，无周内项")
    func physiologicalLayoutsWithoutCycle() {
        let regression = StateBlock.regression(count: 3, discount: 0.995)
        #expect(FeatureModelSpecs.spec(for: .lnRMSSD, profile: male35).blocks
                == [.level(discount: 0.97), regression])
        #expect(FeatureModelSpecs.spec(for: .sleepRHR, profile: male35).blocks
                == [.trend(discount: 0.97), regression])
        #expect(FeatureModelSpecs.spec(for: .vo2Max, profile: male35).blocks
                == [.trend(discount: 0.97)])
        #expect(FeatureModelSpecs.spec(for: .walkingSpeed, profile: male35).blocks
                == [.trend(discount: 0.97)])
        #expect(FeatureModelSpecs.spec(for: .respiratoryRate, profile: male35).blocks
                == [.level(discount: 0.97)])
        #expect(FeatureModelSpecs.spec(for: .skinTemp, profile: male35).blocks
                == [.level(discount: 0.97)])
        #expect(FeatureModelSpecs.spec(for: .spo2, profile: male35).blocks
                == [.level(discount: 0.97)])
    }

    @Test("行为特征布局：水平 + 工作日/非工作日指示项")
    func behavioralLayouts() {
        let expected: [StateBlock] = [.level(discount: 0.97), .indicator(discount: 0.99)]
        for key in [FeatureKey.steps, .standHours, .sleepOnsetShift, .totalSleepTime] {
            #expect(FeatureModelSpecs.spec(for: key, profile: male35).blocks == expected, "\(key)")
        }
    }

    @Test("女性有月经记录：只有 lnRMSSD 与 sleepRHR 追加 2 阶 Fourier（R-4-4；契约修订 8），周期取实际中位周期")
    func femaleWithCycleAddsFourierToHRVAndRHROnly() {
        let fourier = StateBlock.fourier(harmonics: 2, period: 31, discount: 0.99)
        let hrv = FeatureModelSpecs.spec(for: .lnRMSSD, profile: female30WithCycle)
        let rhr = FeatureModelSpecs.spec(for: .sleepRHR, profile: female30WithCycle)
        #expect(hrv.blocks == [.level(discount: 0.97), .regression(count: 3, discount: 0.995), fourier])
        #expect(rhr.blocks == [.trend(discount: 0.97), .regression(count: 3, discount: 0.995), fourier])
        #expect(hrv.stateDimension == 8)
        #expect(rhr.stateDimension == 9)
        for key in FeatureKey.allCases where key != .lnRMSSD && key != .sleepRHR {
            let blocks = FeatureModelSpecs.spec(for: key, profile: female30WithCycle).blocks
            #expect(!blocks.contains(fourier), "\(key) 不应有 Fourier 块")
        }
    }

    @Test("男性即使带周期长度也不加 Fourier")
    func maleWithCycleLengthGetsNoFourier() {
        let profile = UserProfile(
            sex: .male, ageYears: 35, isRegularlyTrained: false, menstrualCycleLengthDays: 28
        )
        #expect(FeatureModelSpecs.spec(for: .lnRMSSD, profile: profile).stateDimension == 4)
        #expect(FeatureModelSpecs.spec(for: .sleepRHR, profile: profile).stateDimension == 5)
    }

    @Test("女性无月经记录不加 Fourier")
    func femaleWithoutCycleGetsNoFourier() {
        let profile = UserProfile(
            sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: nil
        )
        #expect(FeatureModelSpecs.spec(for: .lnRMSSD, profile: profile).stateDimension == 4)
        #expect(FeatureModelSpecs.spec(for: .sleepRHR, profile: profile).stateDimension == 5)
    }

    @Test("周期长度非正数视为无记录，不加 Fourier")
    func nonPositiveCycleLengthGetsNoFourier() {
        // 周期 0 会让 DLMSpec.init 的 period > 0 前置条件失败；这里必须在进入 DLMSpec 前挡掉
        let zero = UserProfile(
            sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: 0
        )
        let negative = UserProfile(
            sex: .female, ageYears: 30, isRegularlyTrained: false, menstrualCycleLengthDays: -28
        )
        #expect(FeatureModelSpecs.spec(for: .lnRMSSD, profile: zero).stateDimension == 4)
        #expect(FeatureModelSpecs.spec(for: .sleepRHR, profile: negative).stateDimension == 5)
    }

    @Test("所有特征共用：方差折扣 0.98、ν = 4、残差裁剪 3")
    func sharedSpecParameters() {
        for key in FeatureKey.allCases {
            let spec = FeatureModelSpecs.spec(for: key, profile: female30WithCycle)
            #expect(spec.varianceDiscount == 0.98, "\(key)")
            #expect(spec.robustDF == 4, "\(key)")
            #expect(spec.residualClip == 3, "\(key)")
        }
    }

    // MARK: - spec 与 prior 一致性

    @Test("每个 FeatureKey、两种画像、空与非空 warmup：prior.mean.count == spec.stateDimension，协方差长度 = 维度²")
    func dimensionMatchesPriorForEveryKeyAndProfile() {
        let warmup20 = (0..<20).map { Double($0) * 0.5 + 10 }
        for profile in [male35, female30WithCycle] {
            for key in FeatureKey.allCases {
                let spec = FeatureModelSpecs.spec(for: key, profile: profile)
                for warmup in [[], warmup20] {
                    let prior = FeatureModelSpecs.prior(for: key, profile: profile, warmup: warmup)
                    #expect(prior.mean.count == spec.stateDimension,
                            "\(key) \(profile.sex) warmup=\(warmup.count)")
                    #expect(prior.covariance.count == spec.stateDimension * spec.stateDimension,
                            "\(key) \(profile.sex) warmup=\(warmup.count)")
                }
            }
        }
    }

    @Test("先验协方差是对角阵：9 维 sleepRHR 的 72 个非对角元全为 0，9 个对角元全为正")
    func covarianceIsDiagonal() {
        let prior = FeatureModelSpecs.prior(for: .sleepRHR, profile: female30WithCycle, warmup: [])
        let dim = prior.mean.count
        #expect(dim == 9)
        var offDiagonalNonZero = 0
        for row in 0..<dim {
            for column in 0..<dim where row != column {
                if prior.covariance[row * dim + column] != 0 { offDiagonalNonZero += 1 }
            }
        }
        #expect(offDiagonalNonZero == 0)
        for index in 0..<dim {
            #expect(diagonal(prior, index) > 0, "对角元 \(index)")
        }
    }

    // MARK: - lnRMSSD 先验（规格 5.6）

    @Test("lnRMSSD 先验中心取表值、SD 0.60：35 岁男 3.76、方差 0.36")
    func lnRMSSDPriorFromTable() {
        let prior = FeatureModelSpecs.prior(for: .lnRMSSD, profile: male35, warmup: [])
        #expect(prior.mean.count == 4)
        #expect(isApproximatelyEqual(prior.mean[0], 3.76, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 0.36, tolerance: 1e-9))
    }

    @Test("lnRMSSD 先验 SD：45 岁前 0.60，45 岁起 0.55，>60 外推区也 0.55")
    func lnRMSSDPriorSDByAge() {
        func variance(sex: Sex, age: Double) -> Double {
            let profile = UserProfile(
                sex: sex, ageYears: age, isRegularlyTrained: false, menstrualCycleLengthDays: nil
            )
            return diagonal(FeatureModelSpecs.prior(for: .lnRMSSD, profile: profile, warmup: []), 0)
        }
        #expect(isApproximatelyEqual(variance(sex: .female, age: 44.9), 0.36, tolerance: 1e-9))
        #expect(isApproximatelyEqual(variance(sex: .female, age: 45), 0.3025, tolerance: 1e-9))
        #expect(isApproximatelyEqual(variance(sex: .male, age: 70), 0.3025, tolerance: 1e-9))
    }

    @Test("自述规律训练者先验中心上移 0.25 ln，SD 不变")
    func trainedShiftAdds025() {
        let trained = UserProfile(
            sex: .male, ageYears: 35, isRegularlyTrained: true, menstrualCycleLengthDays: nil
        )
        let prior = FeatureModelSpecs.prior(for: .lnRMSSD, profile: trained, warmup: [])
        #expect(isApproximatelyEqual(prior.mean[0], 3.76 + 0.25, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 0.36, tolerance: 1e-9))
    }

    @Test("lnRMSSD warmup：13 值用表值、14 值起换前 14 值均值、16 值仍只取前 14，训练者上移不再叠加")
    func lnRMSSDEmpiricalMeanReplacesAt14() {
        // 前 14 值均值 4.175；排序后中位数 (4.15 + 4.15) / 2 = 4.15 ≠ 均值，实现若误用 median 会被这里区分。
        // 前 13 值均值 4.1423，与表值 3.76 差 >0.3；13 值时若误用经验均值也会被区分。
        let first14: [Double] = [
            4.1, 4.2, 4.0, 4.3, 4.15, 4.05, 4.25, 4.1, 4.2, 4.0, 4.3, 4.15, 4.05, 4.6,
        ]
        // 后两个离群值：若实现用全部 16 值，均值会是 4.778125 而非 4.175
        let warmup16 = first14 + [9.0, 9.0]
        let with13 = FeatureModelSpecs.prior(for: .lnRMSSD, profile: male35, warmup: Array(first14.prefix(13)))
        // 恰好 14 值：R-4-6 规定 Task 14 在第 15 个 SCORED 夜正是传前 14 夜；实现若把 >= 写成 > 会在这里退回表值 3.76
        let with14 = FeatureModelSpecs.prior(for: .lnRMSSD, profile: male35, warmup: first14)
        let with16 = FeatureModelSpecs.prior(for: .lnRMSSD, profile: male35, warmup: warmup16)
        #expect(isApproximatelyEqual(with13.mean[0], 3.76, tolerance: 1e-9))
        #expect(isApproximatelyEqual(with14.mean[0], 4.175, tolerance: 1e-9))
        #expect(isApproximatelyEqual(with16.mean[0], 4.175, tolerance: 1e-9))
        // SD 仍是表的 0.60
        #expect(isApproximatelyEqual(diagonal(with14, 0), 0.36, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(with16, 0), 0.36, tolerance: 1e-9))
        let trained = UserProfile(
            sex: .male, ageYears: 35, isRegularlyTrained: true, menstrualCycleLengthDays: nil
        )
        let trainedWith16 = FeatureModelSpecs.prior(for: .lnRMSSD, profile: trained, warmup: warmup16)
        #expect(isApproximatelyEqual(trainedWith16.mean[0], 4.175, tolerance: 1e-9))
    }

    // MARK: - 其他生理特征先验（规格 5.6 表）

    @Test("sleepRHR 先验中心取前 7 值中位数、SD 5 bpm，斜率先验 N(0, (5/56)²)")
    func sleepRHRMedianOfFirst7() {
        // 前 7 值排序 [55, 58, 59, 61, 62, 70, 100] 中位数 61；均值是 66.43；全 9 值中位数是 59
        let warmup: [Double] = [58, 62, 70, 55, 61, 59, 100, 40, 45]
        let prior = FeatureModelSpecs.prior(for: .sleepRHR, profile: male35, warmup: warmup)
        #expect(prior.mean.count == 5)
        #expect(isApproximatelyEqual(prior.mean[0], 61, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 25, tolerance: 1e-9))
        #expect(prior.mean[1] == 0)
        // (5/56)² = 0.007971938775510204
        #expect(isApproximatelyEqual(diagonal(prior, 1), 0.007971938775510204, tolerance: 1e-12))
    }

    @Test("vo2Max 先验中心取前 3 值均值、SD 5.7，斜率先验 N(0, (5.7/56)²)")
    func vo2MaxMeanOfFirst3() {
        // 前 3 值均值 43；前 3 值中位数 41（误用 median 可区分）；第 4 值 60 若被计入会得到 47.25
        let prior = FeatureModelSpecs.prior(for: .vo2Max, profile: male35, warmup: [40, 41, 48, 60])
        #expect(prior.mean.count == 2)
        #expect(isApproximatelyEqual(prior.mean[0], 43, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 32.49, tolerance: 1e-9))
        #expect(prior.mean[1] == 0)
        // (5.7/56)² = 0.01036033163265306
        #expect(isApproximatelyEqual(diagonal(prior, 1), 0.01036033163265306, tolerance: 1e-12))
    }

    @Test("walkingSpeed 先验中心取前 28 值均值、SD 0.25 m/s，斜率先验 N(0, (0.25/56)²)")
    func walkingSpeedMeanOfFirst28() {
        // 27 个 1.2 + 一个 1.48 再接两个 5.0：前 28 值均值 (27 × 1.2 + 1.48) / 28 = 1.21，
        // 前 28 值中位数 1.2（误用 median 可区分）；若用全部 30 值均值会是 1.4627
        let warmup = [Double](repeating: 1.2, count: 27) + [1.48] + [5.0, 5.0]
        let prior = FeatureModelSpecs.prior(for: .walkingSpeed, profile: male35, warmup: warmup)
        #expect(prior.mean.count == 2)
        #expect(isApproximatelyEqual(prior.mean[0], 1.21, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 0.0625, tolerance: 1e-9))
        #expect(prior.mean[1] == 0)
        // (0.25/56)² = 1.992984693877551e-05
        #expect(isApproximatelyEqual(diagonal(prior, 1), 1.992984693877551e-05, tolerance: 1e-15))
    }

    @Test("respiratoryRate 先验中心取前 14 值中位数、SD 1.0 rpm")
    func respiratoryRateMedianOfFirst14() {
        // 前 14 值中位数 14.5；追加两个 30 后全 16 值中位数会是 14.75
        let first14: [Double] = [
            14.0, 15.5, 13.5, 14.5, 16.0, 14.0, 15.0, 13.0, 14.5, 15.5, 14.0, 16.5, 14.5, 15.0,
        ]
        let prior = FeatureModelSpecs.prior(
            for: .respiratoryRate, profile: male35, warmup: first14 + [30.0, 30.0]
        )
        #expect(prior.mean.count == 1)
        #expect(isApproximatelyEqual(prior.mean[0], 14.5, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 1.0, tolerance: 1e-9))
    }

    @Test("规格给定 SD 的特征在 warmup 不足窗口长度时用现有值：sleepRHR 3 值取中位数、SD 仍 5")
    func partialWarmupUsesAvailableValues() {
        let prior = FeatureModelSpecs.prior(for: .sleepRHR, profile: male35, warmup: [70, 64, 66])
        #expect(isApproximatelyEqual(prior.mean[0], 66, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 25, tolerance: 1e-9))
    }

    // MARK: - warmup 统计类特征（skinTemp、spo2、行为类）

    @Test("skinTemp 先验用 warmup 均值与样本 SD")
    func skinTempUsesWarmupMeanAndSampleSD() {
        // 均值 33.35；样本方差 0.116667（样本 SD 0.3416 高于 0.3 噪声下限，不触发抬底）
        let prior = FeatureModelSpecs.prior(
            for: .skinTemp, profile: male35, warmup: [33.0, 33.4, 33.2, 33.8]
        )
        #expect(prior.mean.count == 1)
        #expect(isApproximatelyEqual(prior.mean[0], 33.35, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 0.11666666666666667, tolerance: 1e-9))
    }

    @Test("warmup 样本 SD 低于观测噪声 SD 时抬到观测噪声：皮温四个相同值 → 方差 0.09，步数小抖动 → 2500²")
    func warmupSDFlooredAtObservationNoise() {
        let skin = FeatureModelSpecs.prior(
            for: .skinTemp, profile: male35, warmup: [33.2, 33.2, 33.2, 33.2]
        )
        #expect(isApproximatelyEqual(skin.mean[0], 33.2, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(skin, 0), 0.09, tolerance: 1e-9))
        // 样本 SD 81.6 < 2500
        let steps = FeatureModelSpecs.prior(
            for: .steps, profile: male35, warmup: [7000, 7100, 6900, 7000]
        )
        #expect(isApproximatelyEqual(steps.mean[0], 7000, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(steps, 0), 6_250_000, tolerance: 1e-6))
    }

    @Test("totalSleepTime 以分钟入模：warmup [420, 450, 400, 430] → 中心 425，SD 抬到 33 分钟 → 方差 1089")
    func totalSleepTimeInMinutes() {
        // R-4-7。样本 SD 20.8 < 33 触发抬底；若噪声仍按秒（1980）方差会是 3 920 400
        let prior = FeatureModelSpecs.prior(
            for: .totalSleepTime, profile: male35, warmup: [420, 450, 400, 430]
        )
        #expect(prior.mean.count == 2)
        #expect(isApproximatelyEqual(prior.mean[0], 425, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 1089, tolerance: 1e-9))
        #expect(isApproximatelyEqual(prior.scale, 1089, tolerance: 1e-9))
    }

    @Test("sleepOnsetShift 以距正午小时入模：warmup [11.0, 12.5, 10.5, 11.5] → 中心 11.375，SD 抬到 1.0 小时")
    func sleepOnsetShiftInHoursSinceNoon() {
        // R-4-7。样本 SD 0.854 < 1.0 触发抬底
        let prior = FeatureModelSpecs.prior(
            for: .sleepOnsetShift, profile: male35, warmup: [11.0, 12.5, 10.5, 11.5]
        )
        #expect(isApproximatelyEqual(prior.mean[0], 11.375, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 1.0, tolerance: 1e-9))
    }

    @Test("warmup 只有单值时中心取该值、SD 用宽先验 SD：spo2 [97] → (97, 3²)")
    func singleWarmupValueUsesFallbackSD() {
        let prior = FeatureModelSpecs.prior(for: .spo2, profile: male35, warmup: [97])
        #expect(isApproximatelyEqual(prior.mean[0], 97, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 9, tolerance: 1e-9))
    }

    @Test("行为特征的工作日项先验中心 0、方差与水平相同")
    func behaviorIndicatorPriorZeroWithLevelSD() {
        // 均值 7000；样本方差 13 333 333.33（样本 SD 3651 高于 2500 噪声下限）
        let prior = FeatureModelSpecs.prior(
            for: .steps, profile: male35, warmup: [3000, 9000, 5000, 11000]
        )
        #expect(prior.mean.count == 2)
        #expect(isApproximatelyEqual(prior.mean[0], 7000, tolerance: 1e-9))
        #expect(isApproximatelyEqual(diagonal(prior, 0), 13_333_333.333333334, tolerance: 1e-3))
        #expect(prior.mean[1] == 0)
        #expect(diagonal(prior, 1) == diagonal(prior, 0))
    }

    // MARK: - warmup 为空

    @Test("warmup 为空时每个特征、两种画像都不崩：方差 > 0、均值有限、S > 0、n = 1")
    func emptyWarmupDoesNotCrash() {
        for profile in [male35, female30WithCycle] {
            for key in FeatureKey.allCases {
                let prior = FeatureModelSpecs.prior(for: key, profile: profile, warmup: [])
                for index in 0..<prior.mean.count {
                    #expect(diagonal(prior, index) > 0, "\(key) 对角元 \(index)")
                    #expect(prior.mean[index].isFinite, "\(key) 均值 \(index)")
                }
                #expect(prior.scale > 0, "\(key)")
                #expect(prior.degreesOfFreedom == 1, "\(key)")
            }
        }
    }

    @Test("warmup 为空时的宽先验逐特征匹配 R-4-5 表（含 R-4-7 换单位的两行）")
    func emptyWarmupWidePriorTable() {
        let expected: [FeatureKey: (center: Double, sd: Double)] = [
            .sleepRHR: (60, 15),
            .vo2Max: (40, 12),
            .walkingSpeed: (1.2, 0.5),
            .respiratoryRate: (15, 3),
            .skinTemp: (33.5, 2.0),
            .spo2: (96, 3),
            .steps: (7000, 4000),
            .standHours: (10, 4),
            .sleepOnsetShift: (11.0, 2.0),   // 距正午小时
            .totalSleepTime: (420, 90),      // 分钟
            .walkingHeartRate: (105, 15),    // bpm（阶段 7 Task 18）
            .heartRateRecovery: (25, 10),    // bpm（阶段 7 Task 18）
        ]
        for key in FeatureKey.allCases where key != .lnRMSSD {
            let prior = FeatureModelSpecs.prior(for: key, profile: male35, warmup: [])
            let row = expected[key] ?? (center: Double.nan, sd: Double.nan)
            #expect(isApproximatelyEqual(prior.mean[0], row.center, tolerance: 1e-9), "\(key) 中心")
            #expect(isApproximatelyEqual(diagonal(prior, 0), row.sd * row.sd, tolerance: 1e-9), "\(key) 方差")
        }
    }

    @Test("warmup 为空时趋势斜率先验用宽先验 SD：sleepRHR 斜率方差 (15/56)²")
    func emptyWarmupTrendSlopeUsesFallbackSD() {
        let prior = FeatureModelSpecs.prior(for: .sleepRHR, profile: male35, warmup: [])
        #expect(prior.mean[1] == 0)
        // (15/56)² = 0.07174744897959183
        #expect(isApproximatelyEqual(diagonal(prior, 1), 0.07174744897959183, tolerance: 1e-12))
    }

    // MARK: - 观测噪声初值（规格 5.6、R-4-2、R-4-7）

    @Test("观测噪声初值：S = 噪声 SD²，n = 1；TST 按分钟 33²")
    func observationNoiseInitialValues() {
        let expectedScale: [FeatureKey: Double] = [
            .lnRMSSD: 0.0225,          // 0.15²
            .sleepRHR: 4.0,            // 2.0²
            .respiratoryRate: 1.0,     // 1.0²
            .skinTemp: 0.09,           // 0.3²
            .totalSleepTime: 1089,     // 33²（分钟，R-4-7）
            .vo2Max: 1.44,             // 1.2²
            .walkingSpeed: 0.0064,     // 0.08²
            // 以下四个规格未给，R-4-2 采纳的裁定值
            .spo2: 1.0,                // 1.0²
            .steps: 6_250_000,         // 2500²
            .standHours: 4.0,          // 2.0²
            .sleepOnsetShift: 1.0,     // 1.0²
            // 阶段 7 Task 18：MDC95 单次 / 2.77 的平方
            .walkingHeartRate: (6 / 2.77) * (6 / 2.77),
            .heartRateRecovery: (10 / 2.77) * (10 / 2.77),
        ]
        for key in FeatureKey.allCases {
            let prior = FeatureModelSpecs.prior(for: key, profile: male35, warmup: [])
            let expected = expectedScale[key] ?? -1
            #expect(isApproximatelyEqual(prior.scale, expected, tolerance: 1e-9), "\(key)")
            #expect(prior.degreesOfFreedom == 1, "\(key)")
        }
    }

    @Test("规格给的、裁定补的与心肺通道（阶段 7 Task 18）三张噪声表互不重叠、合起来正好覆盖 13 个特征")
    func noiseTablesDisjointAndCoverAllKeys() {
        let specified = Set(EngineParameters.FeatureModel.specifiedObservationNoiseSD.keys)
        let supplementary = Set(EngineParameters.FeatureModel.supplementaryObservationNoiseSD.keys)
        let cardio = Set(EngineParameters.Cardio.observationNoiseSD.keys)
        #expect(specified.isDisjoint(with: supplementary) && specified.isDisjoint(with: cardio) && supplementary.isDisjoint(with: cardio))
        #expect(specified.union(supplementary).union(cardio) == Set(FeatureKey.allCases))
        #expect(cardio == [.walkingHeartRate, .heartRateRecovery])
        #expect(supplementary == [.spo2, .steps, .standHours, .sleepOnsetShift])
        for key in FeatureKey.allCases {
            #expect(EngineParameters.FeatureModel.observationNoiseSD(for: key) > 0, "\(key)")
        }
    }

    // MARK: - β、指示、Fourier 先验（规格 5.3、R-4-3、R-4-4）

    @Test("lnRMSSD 的 β 先验：β1 N(−0.03, 0.03²)、β2 N(+0.03, 0.04²)、β3 N(0, 0.05²)")
    func lnRMSSDBetaPriors() {
        let prior = FeatureModelSpecs.prior(for: .lnRMSSD, profile: male35, warmup: [])
        #expect(isApproximatelyEqual(prior.mean[1], -0.03, tolerance: 1e-12))
        #expect(isApproximatelyEqual(prior.mean[2], 0.03, tolerance: 1e-12))
        #expect(prior.mean[3] == 0)
        #expect(isApproximatelyEqual(diagonal(prior, 1), 0.0009, tolerance: 1e-12))
        #expect(isApproximatelyEqual(diagonal(prior, 2), 0.0016, tolerance: 1e-12))
        #expect(isApproximatelyEqual(diagonal(prior, 3), 0.0025, tolerance: 1e-12))
    }

    @Test("sleepRHR 的 β′ 先验：趋势块之后 β1′ N(0, 1²)、β2′ N(0, 1²)、β3′ N(+0.55, 0.55²)")
    func sleepRHRBetaPriorsWithBeta3Center055() {
        // 布局 [level, slope, β1′, β2′, β3′]
        let prior = FeatureModelSpecs.prior(for: .sleepRHR, profile: male35, warmup: [60])
        #expect(prior.mean[2] == 0)
        #expect(prior.mean[3] == 0)
        #expect(isApproximatelyEqual(prior.mean[4], 0.55, tolerance: 1e-12))
        #expect(isApproximatelyEqual(diagonal(prior, 2), 1.0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(diagonal(prior, 3), 1.0, tolerance: 1e-12))
        #expect(isApproximatelyEqual(diagonal(prior, 4), 0.3025, tolerance: 1e-12))
    }

    @Test("Fourier 系数先验中心 0：lnRMSSD 方差 0.10²、sleepRHR 方差 2.0²")
    func fourierPriorZeroCenter() {
        let hrv = FeatureModelSpecs.prior(for: .lnRMSSD, profile: female30WithCycle, warmup: [])
        #expect(hrv.mean.count == 8)
        for index in 4..<8 {
            #expect(hrv.mean[index] == 0, "lnRMSSD Fourier 分量 \(index)")
            #expect(isApproximatelyEqual(diagonal(hrv, index), 0.01, tolerance: 1e-12), "lnRMSSD 分量 \(index)")
        }
        let rhr = FeatureModelSpecs.prior(for: .sleepRHR, profile: female30WithCycle, warmup: [])
        #expect(rhr.mean.count == 9)
        for index in 5..<9 {
            #expect(rhr.mean[index] == 0, "sleepRHR Fourier 分量 \(index)")
            #expect(isApproximatelyEqual(diagonal(rhr, index), 4.0, tolerance: 1e-12), "sleepRHR 分量 \(index)")
        }
    }

    @Test("斜率先验的时间跨度 slopeHorizonDays 是 56，与长期层累计窗同源")
    func slopeHorizonDaysIs56() {
        #expect(EngineParameters.FeatureModel.slopeHorizonDays == 56)
        #expect(EngineParameters.FeatureModel.slopeHorizonDays
                == Double(EngineParameters.LongTerm.cumulativeWindowDays))
    }

    // MARK: - 确定性与编解码

    @Test("同一输入两次调用 spec 与 prior 完全相等；DLMSpec 与 DLMState 的 Codable 往返相等")
    func specAndPriorAreDeterministic() throws {
        let warmup: [Double] = [62, 60, 61, 59, 63, 60, 58]
        let spec1 = FeatureModelSpecs.spec(for: .sleepRHR, profile: female30WithCycle)
        let spec2 = FeatureModelSpecs.spec(for: .sleepRHR, profile: female30WithCycle)
        #expect(spec1 == spec2)
        let prior1 = FeatureModelSpecs.prior(for: .sleepRHR, profile: female30WithCycle, warmup: warmup)
        let prior2 = FeatureModelSpecs.prior(for: .sleepRHR, profile: female30WithCycle, warmup: warmup)
        #expect(prior1 == prior2)
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()
        let decodedSpec = try decoder.decode(DLMSpec.self, from: try encoder.encode(spec1))
        #expect(decodedSpec == spec1)
        #expect(decodedSpec.stateDimension == 9)
        let decodedPrior = try decoder.decode(DLMState.self, from: try encoder.encode(prior1))
        #expect(decodedPrior == prior1)
    }
}
