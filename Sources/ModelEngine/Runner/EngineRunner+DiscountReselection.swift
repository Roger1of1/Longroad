import Foundation
import VitalsCore

// 第 6b 步：δ_level 第 12 周重选（阶段 4 Task 5，ModelEngine 2.6.0；规格 5.1 / 14）。
extension EngineRunner {

    /// 收集期里把每个重选键的影子推进一天，输入与主滤波器逐项相同：改标后的当夜行 `todayRow`、协变量、CUSUM 冻结信号、
    /// lnRMSSD 第 15 夜的经验均值替换（影子的 `scoredNightCount` 与主滤波器相同，替换同一天发生）；硬件更换倒计时已由第 0 步
    /// 一起置位。采纳规则也与主滤波器相同（R-2-2：非有限的一步回退、不计入 ℓ；2.9.0 起协方差不正定同样回退，规格 12），
    /// 所以 δ = 0.97 的影子与主滤波器逐位相同。影子没有「模型状态损坏」的周回退（`FeatureStateGuard` 只管主滤波器）：影子停摆时
    /// 它的贡献步数与主滤波器不一致，选定日按 `.insufficient` 保持 0.97（`DiscountReselector`），不会被换入。
    /// 影子彼此独立、也不影响主滤波器，放在主循环之后逐键按 `FeatureKey.allCases`、每键按 δ 升序推进。
    static func stepShadows(
        _ snapshot: inout EngineSnapshot,
        rows: [FeatureRow],
        at t: Int,
        todayRow: FeatureRow,
        regressors: Regressors,
        cusumFrozen: Bool,
        context: EngineRunContext,
        quantileByDF: inout [Double: Double]
    ) {
        guard snapshot.discountSelection.phase == .collecting else { return }
        for key in FeatureKey.allCases {
            guard var shadows = snapshot.discountSelection.shadows[key] else { continue }
            for index in shadows.indices {
                var state = shadows[index].state
                if key == .lnRMSSD {
                    replaceLnRMSSDPriorMeanIfDue(
                        &state, rows: rows, at: t, todayRow: todayRow, relabels: snapshot.relabels, profile: snapshot.profile
                    )
                }
                guard let step = FeatureFilter.step(
                    &state, key: key, model: context.shadowModel(for: key, levelDiscount: shadows[index].levelDiscount),
                    row: todayRow, regressors: regressors, cusumFrozen: cusumFrozen, nightSource: snapshot.profile.nightSource
                ), finiteOutput(step: step, state: state, quantileByDF: &quantileByDF) != nil, isAdmissible(state) else { continue }
                shadows[index].state = state
                shadows[index].record(step.logPredictiveDensity)
            }
            snapshot.discountSelection.shadows[key] = shadows
        }
    }

    /// 选定日（首个打分日 + 84 天、第 6 步之后）判定并换入；其余日子 nil。只发生一次：判定后进入 `.selected`，
    /// 冷启动重置才回到收集期。
    static func reselectIfDue(_ snapshot: inout EngineSnapshot, at t: Int) -> DiscountReselection? {
        guard DiscountReselector.isDue(snapshot.discountSelection, firstScoredDay: snapshot.firstScoredDay, at: t) else {
            return nil
        }
        return DiscountReselector.reselect(&snapshot.discountSelection, filters: &snapshot.filters, at: t)
    }
}
