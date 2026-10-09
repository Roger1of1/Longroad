import Foundation

/// 长期层专用的趋势滤波器（裁定 R-F2，2026-09-24，ModelEngine 2.11.0；规格 7.2）。
///
/// 为什么另跑一份：ln rMSSD 的日常 DLM 是局部水平（规格 5.1），它的水平与 d_t 供年龄状态项、动作触发、实验远端结果与 δ_level 重选；
/// 改成趋势块会改动这些日常输出。规格 7.2 的长期层要的是「第 5 节 DLM 加局部线性趋势状态」的斜率后验，所以长期层自己跑一份
/// 同输入的趋势版（`FeatureModelSpecs.longTermTrendSpec`），8 周累计变化 Δ̂ = 56·β̂ 从它推（`LongTermChangeTest`）。
/// 它不产生任何日常输出，只在第 8 步被长期层读。
///
/// 与主滤波器同一行、同一协变量、同一冻结信号与同一 `FeatureFilter.step`（所以标签掩码、观测置空、噪声倍数、硬件更换倒计时都一样），
/// 同一 R-4-6 第 15 夜经验均值替换；模型状态损坏的兜底（规格 12）用自己的 `FeatureStateGuard`，与主滤波器互不牵连——
/// 回退或重新初始化只换这一份，重新初始化后 56 天「校准中」长期层不评估它。
public struct LongTermTrendFilter: Sendable, Equatable, Codable {
    /// 滤波器状态（DLM 与三个计数）。计数语义与主滤波器相同：打分夜数供 R-4-6，硬件更换倒计时供 ×10，连续缺失只作记录。
    public var filter: FeatureFilterState
    /// 规格 12 兜底的记录（连续被拒天数、每周一份健康状态、重新初始化的日子）。
    public var stateGuard: FeatureStateGuard

    public init(filter: FeatureFilterState, stateGuard: FeatureStateGuard = FeatureStateGuard()) {
        self.filter = filter
        self.stateGuard = stateGuard
    }

    /// 冷启动初值：`EngineParameters.LongTerm.trendFilterKeys` 每个键一份，DLM 取 `FeatureModelSpecs.longTermTrendPrior`。
    public static func initial(profile: UserProfile) -> [FeatureKey: LongTermTrendFilter] {
        var result: [FeatureKey: LongTermTrendFilter] = [:]
        for key in EngineParameters.LongTerm.trendFilterKeys {
            result[key] = LongTermTrendFilter(
                filter: FeatureFilterState(dlm: FeatureModelSpecs.longTermTrendPrior(for: key, profile: profile))
            )
        }
        return result
    }
}
