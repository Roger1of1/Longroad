import Foundation

// 长期层里规格没给数值、由 Task 12 裁定的常量与派生量（R-1-2）。
// 规格给了数值的（evaluationIntervalDays 28、cumulativeWindowDays 56、credibleLevel 0.90、
// mdcMultiplier 2.77、minimumWeeklySamples 4、mdc95Single 表、mcid 表）只在 Task 1 的
// `EngineParameters+Detection.swift` 出现，这里不重复。核对日期 2026-09-17。
extension EngineParameters.LongTerm {

    /// 裁定值，规格未给：R-12-1。vo2Max 在 56 天窗内的最少有效样本数（总数，不折算成周）。
    /// 规格 7.2 的「周有效样本 ≥4」对 Apple 的 VO2 max 估计（只在 ≥20 分钟户外步行/跑步后产生，
    /// 一般用户每周 0–3 个）几乎永远达不到；R-12-1 把 vo2Max 的门槛放宽为总样本 ≥ 4，
    /// walkingSpeed / sleepRHR 仍用规格原门槛 `minimumWeeklySamples`（n_total / 8 ≥ 4）。
    public static let vo2MaxMinimumSampleCount56Days: Int = 4

    /// 56 天累计窗折成周数 = 56 / 7 = 8。规格 7.2 的 n_week = 56 天窗内有效样本数 ÷ 8，
    /// 按实数除（契约修订 2），不整除。
    public static var weeksInCumulativeWindow: Double {
        Double(cumulativeWindowDays) / 7
    }

    /// 规格 7.2「90% 可信区间」对应的上尾概率：0.5 + 0.90 / 2 = 0.95。
    /// Student-t 对称，下界取负分位；给 `DeterministicStats.studentTQuantile` 用。
    public static var credibleUpperTailProbability: Double {
        0.5 + credibleLevel / 2
    }

    /// 裁定值，规格未给：规格 7.2 只说「双向：好转与恶化都记入」，方向按指标医学含义定——
    /// VO2 max 与步速升高为好转，睡眠 RHR 降低为好转。
    /// 只有这三个特征是长期层对象（Task 4 只给它们趋势块）；其余返回 nil，
    /// `LongTermChangeTest.evaluate` 据此拒绝评估。穷举不用 default：Task 1 给 `FeatureKey` 加 case 时这里必须表态。
    public static func higherIsBetter(for key: FeatureKey) -> Bool? {
        switch key {
        case .vo2Max, .walkingSpeed:
            return true
        case .sleepRHR:
            return false
        case .lnRMSSD, .respiratoryRate, .skinTemp, .spo2,
             .steps, .standHours, .sleepOnsetShift, .totalSleepTime:
            return nil
        }
    }
}
