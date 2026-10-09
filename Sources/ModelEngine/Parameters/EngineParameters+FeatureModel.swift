import Foundation
import VitalsCore

// Task 4 补的常量。按 R-1-2 / R-4-2：规格给了数值的常量只在 Task 1 的 `EngineParameters.swift`；
// 这里只收规格没给数值、由本任务裁定的，每条带「裁定值，规格未给」注释。核对日期 2026-09-17。
extension EngineParameters.FeatureModel {

    // MARK: - 折扣因子（R-4-2）

    /// 裁定值，规格未给：趋势块折扣。规格 7.2 只要求「加局部线性趋势状态」未另给折扣，取与 δ_level 相同的 0.97。
    public static let trendDiscount: Double = 0.97
    /// 裁定值,规格未给：月经周期 Fourier 块折扣。规格 5.1 未单列，按 δ_dummy = 0.99 处理（同为慢变的确定性周期成分）。
    public static let fourierDiscount: Double = 0.99

    // MARK: - 观测方差先验（R-4-2）

    /// 裁定值，规格未给：inverse-gamma 先验自由度 n 初值 = 1（弱先验；规格 5.6 只给了 S 初值 = 噪声²，在线重估几夜内即主导）。
    public static let initialDegreesOfFreedom: Double = 1

    // MARK: - 观测噪声补值（R-4-2）

    /// 裁定值，规格未给：规格 5.6 观测噪声初值表没有的四个特征。**标准差**，与特征同单位。
    /// 与 `specifiedObservationNoiseSD`、`EngineParameters.Cardio.observationNoiseSD`（阶段 7 Task 18）的键互不重叠，三表合起来正好覆盖 `FeatureKey.allCases`。
    public static let supplementaryObservationNoiseSD: [FeatureKey: Double] = [
        .spo2: 1.0,             // 百分点。腕式脉搏血氧 ±2 点精度之半
        .steps: 2500,           // 步/日。日步数的日间变异量级
        .standHours: 2.0,       // 小时/日
        .sleepOnsetShift: 1.0,  // 小时（距正午的入睡钟点，R-4-7）。入睡钟点的夜间变异量级
    ]

    /// 全部 13 个特征的观测噪声 SD：规格给的 7 个取 `specifiedObservationNoiseSD`，裁定的 4 个取 `supplementaryObservationNoiseSD`，
    /// 阶段 7 Task 18 的两个心肺通道取 `EngineParameters.Cardio.observationNoiseSD`。三表都没有的键是编程错误（表被改坏），不静默回退。
    public static func observationNoiseSD(for key: FeatureKey) -> Double {
        if let specified = specifiedObservationNoiseSD[key] {
            return specified
        }
        if let supplementary = supplementaryObservationNoiseSD[key] {
            return supplementary
        }
        if let cardio = EngineParameters.Cardio.observationNoiseSD[key] {
            return cardio
        }
        preconditionFailure(
            "\(key.rawValue) 没有观测噪声初值：规格给的放 specifiedObservationNoiseSD，裁定的放 supplementaryObservationNoiseSD"
        )
    }

    // MARK: - β 先验补值（规格 5.3 只给了中心；R-4-3）

    /// 裁定值，规格未给：β3（bedtimeShift → ln rMSSD）先验 SD 0.05 ln/小时（中心 0 在 Task 1 的 `FeatureModel.bedtimeShiftBetaPriorMeanHRV`）。
    public static let bedtimeShiftBetaPriorSDHRV: Double = 0.05
    /// 裁定值，规格未给：β1′（z(Strain_{t−1}) → 睡眠 RHR）先验 N(0, 1.0²) bpm/z。低置信，交给在线学习。
    public static let strainBetaPriorMeanRHR: Double = 0
    public static let strainBetaPriorSDRHR: Double = 1.0
    /// 裁定值，规格未给：β2′（z(TST_t) → 睡眠 RHR）先验 N(0, 1.0²) bpm/z。
    public static let totalSleepBetaPriorMeanRHR: Double = 0
    public static let totalSleepBetaPriorSDRHR: Double = 1.0
    /// 裁定值，规格未给：β3′（bedtimeShift → 睡眠 RHR）先验 SD 0.55 bpm/小时，与中心 +0.55 同量级
    ///（中心在 Task 1 的 `FeatureModel.bedtimeShiftBetaPriorMeanRHR`）。
    public static let bedtimeShiftBetaPriorSDRHR: Double = 0.55

    /// 按回归量顺序 β1 z(Strain_{t−1})、β2 z(TST_t)、β3 bedtimeShift_t 的 (均值, SD)。
    /// 只有 lnRMSSD 与 sleepRHR 有回归块；其余特征返回空数组。长度必须等于 `regressorCount`。
    /// 不带限定名的 `strainBetaPriorMean` 等六个是 Task 1 在 `EngineParameters.FeatureModel` 本体里声明的（R-4-2），
    /// 本 extension 与它同一命名空间，直接引用；带 `RHR` / `SDHRV` 后缀的是本任务补的。
    public static func betaPriors(for key: FeatureKey) -> [(mean: Double, sd: Double)] {
        betaPriors(for: key, nightSource: .whoop)
    }

    /// 阶段 7 车道 I Task 33（T33a）：HRV / RHR 回归块的列数按夜间设备。WHOOP 三列 z(Strain_{t−1})、z(TST_t)、bedtimeShift_t；
    /// Apple Watch 没有 strain，两列 z(TST_t)、bedtimeShift_t（缺列若边缘化，β 从不被观测、方差被折扣无界放大，HRV / RHR 实质静音）。
    /// 车道 I T33b（裁定 R-P7-I24）：`appleLoad` 为 L1 时 Apple 档案三列 z(负荷_{t−1})、z(TST_t)、bedtimeShift_t。
    public static func regressorCount(for nightSource: NightSource, appleLoad: AppleLoadUse = .off) -> Int {
        switch nightSource {
        case .whoop: regressorCount
        case .appleWatch: appleLoad.addsRegressionColumn ? regressorCount : regressorCount - 1
        }
    }

    /// Apple 负荷列（L1）的 β 先验 SD 相对 WHOOP strain 列的倍数（车道 I T33b，裁定 R-P7-I24：中心同 WHOOP、SD 加倍——活动能量与 strain
    /// 都按人 z 化，但两者与 HRV / RHR 的关系没有直接证据）。
    public static let appleLoadBetaPriorSDMultiplier: Double = 2

    /// 同 `betaPriors(for:)`，按夜间设备：Apple Watch 去掉第一列（strain）的 β，其余两列与 WHOOP 相同；L1 时第一列换成负荷列
    ///（中心同 WHOOP strain、SD × `appleLoadBetaPriorSDMultiplier`）。
    public static func betaPriors(
        for key: FeatureKey, nightSource: NightSource, appleLoad: AppleLoadUse = .off
    ) -> [(mean: Double, sd: Double)] {
        let all = whoopBetaPriors(for: key)
        switch nightSource {
        case .whoop: return all
        case .appleWatch:
            guard appleLoad.addsRegressionColumn, let load = all.first else { return Array(all.dropFirst()) }
            return [(mean: load.mean, sd: load.sd * appleLoadBetaPriorSDMultiplier)] + all.dropFirst()
        }
    }

    private static func whoopBetaPriors(for key: FeatureKey) -> [(mean: Double, sd: Double)] {
        switch key {
        case .lnRMSSD:
            return [
                (mean: strainBetaPriorMean, sd: strainBetaPriorSD),
                (mean: totalSleepBetaPriorMean, sd: totalSleepBetaPriorSD),
                (mean: bedtimeShiftBetaPriorMeanHRV, sd: bedtimeShiftBetaPriorSDHRV),
            ]
        case .sleepRHR:
            return [
                (mean: strainBetaPriorMeanRHR, sd: strainBetaPriorSDRHR),
                (mean: totalSleepBetaPriorMeanRHR, sd: totalSleepBetaPriorSDRHR),
                (mean: bedtimeShiftBetaPriorMeanRHR, sd: bedtimeShiftBetaPriorSDRHR),
            ]
        case .respiratoryRate, .skinTemp, .spo2, .vo2Max, .walkingSpeed,
             .steps, .standHours, .sleepOnsetShift, .totalSleepTime, .walkingHeartRate, .heartRateRecovery:
            return []
        }
    }

    // MARK: - 趋势斜率与 Fourier 先验（R-4-4）

    /// 趋势块斜率先验 SD = 水平先验 SD / slopeHorizonDays，含义是「8 周累计变化的先验不确定性 = 水平先验不确定性」。
    /// 数值只取 Task 1 的 `LongTerm.cumulativeWindowDays`（56），不另立数字；Task 12 的 Δ̂ = 56·β̂ 用同一个常量。
    public static var slopeHorizonDays: Double {
        Double(EngineParameters.LongTerm.cumulativeWindowDays)
    }

    /// 裁定值，规格未给：lnRMSSD 的 Fourier 系数先验 SD 0.10 ln（中心 0）。取 SWC 带宽量级（规格 5.5 下限 0.06）。
    public static let lnRMSSDFourierPriorSD: Double = 0.10
    /// 裁定值，规格未给：sleepRHR 的 Fourier 系数先验 SD 2.0 bpm（中心 0）。规格 5.1 黄体期 RHR +2.7–3.9 bpm，基波振幅约为峰谷差之半。
    public static let sleepRHRFourierPriorSD: Double = 2.0

    // MARK: - warmup 为空时的宽先验（R-4-5，两行按 R-4-7 换单位）

    /// 裁定值，规格未给：(中心, SD)，与特征同单位。只在没有任何观测时用，几夜内即被数据主导。
    /// warmup 统计类特征（skinTemp、spo2、行为类）在 warmup 只有单值时也用这里的 SD。
    public static func fallbackPrior(for key: FeatureKey) -> (center: Double, sd: Double) {
        switch key {
        case .lnRMSSD: return (center: 3.8, sd: 0.60)      // 不会用到：lnRMSSD 总有 Natarajan 表；保持穷举
        case .sleepRHR: return (center: 60, sd: 15)        // bpm
        case .respiratoryRate: return (center: 15, sd: 3)  // rpm
        case .skinTemp: return (center: 33.5, sd: 2.0)     // °C，WHOOP 腕部皮温典型值
        case .spo2: return (center: 96, sd: 3)             // 百分点
        case .vo2Max: return (center: 40, sd: 12)          // mL/kg/min
        case .walkingSpeed: return (center: 1.2, sd: 0.5)  // m/s
        case .steps: return (center: 7000, sd: 4000)       // 步/日
        case .standHours: return (center: 10, sd: 4)       // 小时/日
        case .sleepOnsetShift: return (center: 11.0, sd: 2.0)  // 距正午小时：典型 23:00 入睡（R-4-7）
        case .totalSleepTime: return (center: 420, sd: 90)     // 分钟：7 h ± 1.5 h（R-4-7）
        case .walkingHeartRate: return EngineParameters.Cardio.walkingHeartRatePrior   // bpm（阶段 7 Task 18）
        case .heartRateRecovery: return EngineParameters.Cardio.heartRateRecoveryPrior // bpm（阶段 7 Task 18）
        }
    }
}

// 阶段 4 Task 5（δ_level 第 12 周重选，ModelEngine 2.6.0）裁定的常量。规格 5.1 / 14 只给了「12 周后在 0.95–0.98 网格按一步预测
// 对数似然重选」（区间 `levelDiscountGrid` 与周次 `ColdStart.discountReselectionWeek` 在 Task 1 的本体里），其余由本任务裁定。录入 2026-09-24。
extension EngineParameters.FeatureModel {

    /// 重选网格，升序。裁定值，规格未给：规格 5.1 只给区间 0.95–0.98，步长取 0.01（与折扣因子的有效数字一致；四个点、三个影子）。
    public static let levelDiscountGridValues: [Double] = [0.95, 0.96, 0.97, 0.98]

    /// 参与重选的键：首块是 `.level`（规格 5.1 的 δ_level）的八个键，顺序按 `FeatureKey.allCases`。
    /// 裁定值，规格未给：趋势块（sleepRHR、vo2Max、walkingSpeed）不重选——它们的折扣是阶段 2 裁定的 `trendDiscount`，不是规格的
    /// δ_level；长期层 8 周检验的误报率（阶段 4 Task 1）是在固定 0.97 下校的，按人改趋势折扣会让那次回放失效。
    /// 趋势特征的 ℓ(δ) 曲线由 Mac 工具在真实数据上算，供以后裁定（需要真实数据校准的参数清单）。
    public static let reselectedFeatureKeys: [FeatureKey] = [
        .lnRMSSD, .respiratoryRate, .skinTemp, .spo2, .steps, .standHours, .sleepOnsetShift, .totalSleepTime,
    ]

    /// 燃烧期：前这么多个贡献步只计数、不进 ℓ。裁定值，规格未给：先验主导期内各 δ 的差异来自先验而不是动态；
    /// 取 14 与 lnRMSSD 第 15 夜经验均值替换（规格 5.6）同一个数。
    public static let reselectionBurnInSteps: Int = 14

    /// 燃烧期后至少这么多个贡献步才重选，否则保持 0.97。裁定值，规格未给：6 周（42 夜）——84 天减去 14 天燃烧期后至少一半的夜有观测。
    public static let reselectionMinimumSteps: Int = 42

    /// 换的门槛：ℓ(g*) − ℓ(0.97) ≥ 1.0 nat（对数贝叶斯因子）。裁定值，规格未给：Kass & Raftery (1995) 证据分级「positive」档的下界
    /// 2 ln BF = 2；不到这个量级的领先按噪声处理，保持规格默认 0.97。
    public static let reselectionLogBayesFactorThreshold: Double = 1.0

    /// 规格 5.1 / 14「12 周后」换成天数：首个打分日 + 12 × 7 = 84 天那天判定（第 6 步之后）。
    public static var reselectionDaysAfterFirstScored: Int {
        EngineParameters.ColdStart.discountReselectionWeek * 7
    }
}
