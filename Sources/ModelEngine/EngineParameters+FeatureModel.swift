import Foundation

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
    /// 与 `specifiedObservationNoiseSD` 的键互不重叠，两表合起来正好覆盖 `FeatureKey.allCases`。
    public static let supplementaryObservationNoiseSD: [FeatureKey: Double] = [
        .spo2: 1.0,             // 百分点。腕式脉搏血氧 ±2 点精度之半
        .steps: 2500,           // 步/日。日步数的日间变异量级
        .standHours: 2.0,       // 小时/日
        .sleepOnsetShift: 1.0,  // 小时（距正午的入睡钟点，R-4-7）。入睡钟点的夜间变异量级
    ]

    /// 全部 11 个特征的观测噪声 SD：规格给的 7 个取 `specifiedObservationNoiseSD`，其余 4 个取 `supplementaryObservationNoiseSD`。
    /// 两表都没有的键是编程错误（表被改坏），不静默回退。
    public static func observationNoiseSD(for key: FeatureKey) -> Double {
        if let specified = specifiedObservationNoiseSD[key] {
            return specified
        }
        if let supplementary = supplementaryObservationNoiseSD[key] {
            return supplementary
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
             .steps, .standHours, .sleepOnsetShift, .totalSleepTime:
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
        }
    }
}
