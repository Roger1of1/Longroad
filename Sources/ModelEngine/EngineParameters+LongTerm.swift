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
    /// VO2 max 与步速升高为好转，睡眠 RHR 降低为好转，夜间 ln rMSSD 升高为好转（裁定 R-F2，ModelEngine 2.11.0：
    /// 迷走神经介导的 HRV 走低是恶化的方向，规格 7.1 急性层的 ln rMSSD↓ 通道同一方向）。
    /// 只有这四个特征是长期层对象（VO2 max、步速、睡眠 RHR 的主滤波器有趋势块；ln rMSSD 的趋势在 `trendFilterKeys` 的专用滤波器里）；
    /// 其余返回 nil，`LongTermChangeTest.evaluate` 据此拒绝评估。穷举不用 default：给 `FeatureKey` 加 case 时这里必须表态。
    public static func higherIsBetter(for key: FeatureKey) -> Bool? {
        switch key {
        case .vo2Max, .walkingSpeed, .lnRMSSD:
            return true
        case .sleepRHR:
            return false
        case .respiratoryRate, .skinTemp, .spo2,
             .steps, .standHours, .sleepOnsetShift, .totalSleepTime:
            return nil
        }
    }

    /// 长期层用**专用趋势滤波器**评估的特征（裁定 R-F2，2026-09-24，ModelEngine 2.11.0）：它们的日常 DLM 是局部水平（规格 5.1），
    /// 水平与 d_t 供年龄状态项、动作触发、实验远端结果与 δ_level 重选（规格 5.1 / 6.5 / 8 / 9），不能换成趋势块——那会改动一眼坡度之外
    /// 的全部日常输出。长期层另跑一份同输入的「局部线性趋势 + 同样的回归项（+ 女性月经 Fourier）」滤波器（`LongTermTrendFilter`，
    /// 首块换成 `.trend(trendDiscount)`，其余块与先验同主滤波器），8 周累计变化按规格 7.2 从它的斜率后验推。同一行、同一协变量、同一冻结
    /// 信号、同一标签掩码（TRAVEL 不入滤波、EXOGENOUS / TRANSIENT_IMMUNE 视为缺失、TRAINING 只更新 β）、同一硬件更换 ×10（只加在水平那一格，
    /// R4-4-1，斜率不吸收设备阶跃）、同一 R-4-6 第 15 夜经验均值替换。趋势折扣不重选（与睡眠 RHR 同一理由：长期层误报率在固定 0.97 下校）。
    public static let trendFilterKeys: [FeatureKey] = [.lnRMSSD]
}
