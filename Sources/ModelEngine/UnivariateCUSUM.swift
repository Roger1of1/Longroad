import Foundation

/// 规格 7.1 确认层：单变量单边 CUSUM，主通道 = 睡眠 RHR 的滞后基线 z 值（Task 7 `BaselineAssessment.z[.sleepRHR]`）。
///
/// 纯函数：同一 (state, residual, thresholdMultiplier, dayIndex) 两次调用结果逐位相同。
/// 只看恶化方向（RHR 升高 → z 为正），负残差把统计量压回 0，不会积累。
/// 常量全部来自 Task 1 的 `EngineParameters.CUSUM.k` 与 `EngineParameters.ColdStart.detectorResetMissingDays`，本文件没有魔法数字。
public enum UnivariateCUSUM {

    /// 推进一夜。
    ///
    /// - `residual`：当夜 RHR 的基线 z 值；nil = 缺失（RHR 缺失、基线未建立、或 Task 14 因 R0 / R1 / EXOGENOUS / TRANSIENT_IMMUNE 决定当夜不入确认层）。
    ///   非有限值（NaN / ±∞）也按缺失处理：`max(0, NaN)` 会静默归零，R-2-2 要求非有限值绝不传播。
    /// - `thresholdMultiplier`：R0 给的当夜阈值倍数（1.0，或带 TRAVEL / TRAINING / LATE / WEEKEND 标签时
    ///   `EngineParameters.AcuteRules.contextThresholdMultiplier` = 1.5）。只作用于当夜判定，不写回 `state.threshold`。必须是正有限数。
    /// - `dayIndex`：行下标。激活期内必须逐周期连续（缺失周期也要调用一次并传 nil），确认红色依赖 `dayIndex − 1`（R-9-5）。
    ///
    /// 观测夜：
    /// 1. `consecutiveMissing = 0`
    /// 2. `S_t = max(0, S_{t−1} + z_t − k)`，k = `EngineParameters.CUSUM.k` = 0.5（规格 7.1）
    /// 3. `isOverThreshold = S_t > threshold × thresholdMultiplier`（严格大于）
    /// 4. 越阈：`isConfirmedRed = (alarmDay == dayIndex − 1)`，然后 `alarmDay = dayIndex`；不越阈：`alarmDay = nil`
    ///
    /// 缺失夜（R-9-1）：`consecutiveMissing += 1`，统计量与 `alarmDay` 不动；严格大于 `EngineParameters.ColdStart.detectorResetMissingDays`（14）时
    /// `resetDetector()`。不判越阈、不确认红色（没有观测就没有「当夜越阈」），但 `freezesLevel` 仍按当前统计量算，冻结继续生效。
    /// 推论：越阈 → 缺失 → 越阈不是红色，第三夜只是重新首次越阈。
    ///
    /// 红色后统计量**不**在这里清零：规格 7.1 没有规定报警后重置。归零只来自残差自然回落、连续缺失 >14 夜、
    /// 或调用方（Task 14）在 R3 撤销簇、`ResetKind.detectors`、确认红色后调用 `CUSUMState.resetDetector()`。
    public static func step(
        _ state: inout CUSUMState,
        residual: Double?,
        thresholdMultiplier: Double,
        dayIndex: Int
    ) -> CUSUMStep {
        precondition(
            thresholdMultiplier.isFinite && thresholdMultiplier > 0,
            "thresholdMultiplier 必须是正有限数（R0 给 1.0 或 1.5），收到 \(thresholdMultiplier)"
        )

        guard let z = residual, z.isFinite else {
            return stepMissing(&state)
        }

        state.consecutiveMissing = 0

        // 规格 7.1：单边 CUSUM，S_t = max(0, S_{t−1} + z_t − k)，k = 0.5。
        state.statistic = max(0, state.statistic + z - EngineParameters.CUSUM.k)

        // 规格 7.1 R0：当夜带上下文标签时确认层阈值 h × 1.5。倍数只作用于当夜，阈值本身由校准维护。
        let effectiveThreshold = state.threshold * thresholdMultiplier
        let isOverThreshold = state.statistic > effectiveThreshold

        var isConfirmedRed = false
        if isOverThreshold {
            // 规格 7.1 推送规则：「确认层越阈且次夜仍越阈为红」。
            // 上一夜必须是越阈的观测夜——缺失夜不写 alarmDay，所以中间隔一个缺失夜就对不上。
            // 「次夜」= EngineParameters.CUSUM.redConfirmationNights − 1 = 1 夜；契约的状态没有连续计数字段，N ≠ 2 需改实现（测试钉住）。
            isConfirmedRed = (state.alarmDay == dayIndex - 1)
            state.alarmDay = dayIndex
        } else {
            // 回落：陈旧的 alarmDay 没有用途，清掉维持不变式「alarmDay 非 nil ⇔ 最近观测夜越阈」，回放对比直观。
            state.alarmDay = nil
        }

        return CUSUMStep(
            statistic: state.statistic,
            isOverThreshold: isOverThreshold,
            isConfirmedRed: isConfirmedRed,
            freezesLevel: state.statistic > 0
        )
    }

    // MARK: - 内部

    /// 缺失夜：只累计缺失计数，超过 14 夜清零（规格 7.1「缺失 >14 天重置基线」、规格 5.7「连续缺失 >14 天重置检测器统计量」）。
    private static func stepMissing(_ state: inout CUSUMState) -> CUSUMStep {
        state.consecutiveMissing += 1
        if state.consecutiveMissing > EngineParameters.ColdStart.detectorResetMissingDays {
            state.resetDetector()
        }
        return CUSUMStep(
            statistic: state.statistic,
            isOverThreshold: false,
            isConfirmedRed: false,
            freezesLevel: state.statistic > 0
        )
    }
}
