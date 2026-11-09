import Foundation

/// 规格 7.1 确认层：单变量单边 CUSUM，主通道 = 睡眠 RHR 的滞后基线 z 值（Task 7 `BaselineAssessment.z[.sleepRHR]`）。
///
/// 纯函数：同一 (state, residual, thresholdMultiplier, dayIndex) 两次调用结果逐位相同。
/// 只看恶化方向（RHR 升高 → z 为正），负残差把统计量压回 0，不会积累。
/// 常量全部来自 Task 1 的 `EngineParameters.CUSUM.k` 与 `EngineParameters.ColdStart.detectorResetMissingDays`，本文件没有魔法数字。
public enum UnivariateCUSUM {

    /// 推进一夜。
    ///
    /// - `residual`：当夜 RHR 的基线 z 值；nil = 缺失（RHR 缺失、基线未建立、校准夜，或调用方对 R1 判定夜 / EXOGENOUS / TRANSIENT_IMMUNE 不喂，R-9-1；R0 夜照常喂，R-14-3）。
    ///   非有限值（NaN / ±∞）也按缺失处理：`max(0, NaN)` 会静默归零，R-2-2 要求非有限值绝不传播。
    /// - `thresholdMultiplier`：R0 给的当夜阈值倍数（1.0，或带 R0 标签时
    ///   `EngineParameters.Labels.thresholdMultiplier` 的 1.5 / 1.25）。只作用于当夜判定，不写回 `state.threshold`。必须是正有限数。
    /// - `dayIndex`：行下标。激活期内必须逐周期连续（缺失周期也要调用一次并传 nil），确认红色依赖 `dayIndex − 1`（R-9-5）。
    /// - `levelFreezeCapDays`：冻结上限 L（规格 7.1，控制者裁定 R4-5-1）。本段统计量连续 > 0 的天数（`CUSUMState.positiveStreakDays`，
    ///   含当天、按日历天）≤ L 时 `freezesLevel`，> L 起不再冻结、DLM 水平恢复更新；统计量、越阈与确认**不**看它。缺省取
    ///   `EngineParameters.CUSUM.levelFreezeCapDays`（28，ModelEngine 2.7.0）；nil = 不设上限（2.6.0）。必须 ≥ 0（0 = 从不冻结）。
    ///   同一条状态逐夜推进时要始终传同一个值。
    ///
    /// 观测夜：
    /// 1. `consecutiveMissing = 0`
    /// 2. `S_t = max(0, S_{t−1} + z_t − k)`，k = `EngineParameters.CUSUM.k` = 0.5（规格 7.1）
    /// 3. `isOverThreshold = S_t > threshold × thresholdMultiplier`（严格大于）
    /// 4. 越阈：`isConfirmedRed = (alarmDay == dayIndex − 1)`，然后 `alarmDay = dayIndex`；不越阈：`alarmDay = nil`
    /// 5. 记一天：S_t > 0 则 `positiveStreakDays` 加一，否则清成 nil；`freezesLevel = S_t > 0 且 positiveStreakDays ≤ L`
    ///
    /// 缺失夜（R-9-1）：`consecutiveMissing += 1`，统计量与 `alarmDay` 不动；严格大于 `EngineParameters.ColdStart.detectorResetMissingDays`（14）时
    /// `resetDetector()`。不判越阈、不确认红色（没有观测就没有「当夜越阈」），但照样记一天，`freezesLevel` 仍按当前统计量与本段天数算：
    /// 缺失不解冻，也不让冻结多出上限——上限按日历天，与「急性病簇平均约 6 天」同一把尺。
    /// 推论：越阈 → 缺失 → 越阈不是红色，第三夜只是重新首次越阈。
    ///
    /// 红色后统计量**不**在这里清零：规格 7.1 没有规定报警后重置。归零只来自残差自然回落、连续缺失 >14 夜、
    /// 或调用方（Task 14）在 R3 撤销簇、`ResetKind.detectors`、确认红色后调用 `CUSUMState.resetDetector()`。
    public static func step(
        _ state: inout CUSUMState,
        residual: Double?,
        thresholdMultiplier: Double,
        dayIndex: Int,
        levelFreezeCapDays: Int? = EngineParameters.CUSUM.levelFreezeCapDays
    ) -> CUSUMStep {
        precondition(
            thresholdMultiplier.isFinite && thresholdMultiplier > 0,
            "thresholdMultiplier must be positive and finite (1 without an R0 label, else the night's largest per-label multiplier, "
                + "1.5 or CLOCK_SHIFT's 1.25; the lab's C6 1.25), got \(thresholdMultiplier)"
        )
        precondition(
            levelFreezeCapDays.map { $0 >= 0 } ?? true,
            "levelFreezeCapDays 必须 ≥ 0（nil = 不设上限），收到 \(String(describing: levelFreezeCapDays))"
        )

        guard let z = residual, z.isFinite else {
            return stepMissing(&state, levelFreezeCapDays: levelFreezeCapDays)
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

        state.recordStreakDay()
        return CUSUMStep(
            statistic: state.statistic,
            isOverThreshold: isOverThreshold,
            isConfirmedRed: isConfirmedRed,
            freezesLevel: freezesLevel(state, levelFreezeCapDays: levelFreezeCapDays)
        )
    }

    /// 未确认 R1 夜的补喂（阶段 7 Task 10，裁定 R-P7-15；审计第 7 项、缺陷 5）。前一夜（`dayIndex` = 那一夜）因 R1 的临时 EXOGENOUS
    /// 已按缺失推进过；次夜 R1b 不成立时，调用方在次夜的 `step` **之前**调它，把前一夜的残差按那一夜的观测补进来：
    /// S ← max(0, S + z − k)；越阈（S > h × 那一夜的 R0 倍数）则 `alarmDay` = 那一夜，否则清空；缺失计数归零。
    /// 不记天（那一夜已按日历记过，`positiveStreakDays` 由次夜的 `step` 照常记）、不判确认——确认由次夜的 `step` 判：
    /// 次夜越阈且 `alarmDay` = 前一夜即确认成立，与两夜都按时喂入时相同。于是次夜的统计量
    /// S = max(0, max(0, S + z₍t−1₎ − k) + z_t − k)（计划 R-P7-15 的递推）。非有限残差不补（照旧按缺失）。
    public static func feedLate(
        _ state: inout CUSUMState,
        residual: Double,
        thresholdMultiplier: Double,
        dayIndex: Int
    ) {
        precondition(
            thresholdMultiplier.isFinite && thresholdMultiplier > 0,
            "thresholdMultiplier must be positive and finite (1 without an R0 label, else the night's largest per-label multiplier, "
                + "1.5 or CLOCK_SHIFT's 1.25; the lab's C6 1.25), got \(thresholdMultiplier)"
        )
        guard residual.isFinite else { return }
        state.consecutiveMissing = 0
        state.statistic = max(0, state.statistic + residual - EngineParameters.CUSUM.k)
        state.alarmDay = state.statistic > state.threshold * thresholdMultiplier ? dayIndex : nil
    }

    // MARK: - 内部

    /// 缺失夜：只累计缺失计数，超过 14 夜清零（规格 7.1「缺失 >14 天重置基线」、规格 5.7「连续缺失 >14 天重置检测器统计量」）。
    private static func stepMissing(_ state: inout CUSUMState, levelFreezeCapDays: Int?) -> CUSUMStep {
        state.consecutiveMissing += 1
        if state.consecutiveMissing > EngineParameters.ColdStart.detectorResetMissingDays {
            state.resetDetector()
        }
        state.recordStreakDay()
        return CUSUMStep(
            statistic: state.statistic,
            isOverThreshold: false,
            isConfirmedRed: false,
            freezesLevel: freezesLevel(state, levelFreezeCapDays: levelFreezeCapDays)
        )
    }

    /// 规格 7.1「统计量 > 0 期间冻结 DLM 水平更新」加冻结上限（R4-5-1）：本段连续 > 0 的第 1…L 天冻结，第 L + 1 天起水平恢复更新，
    /// 直到统计量回到 0 或被清零、下一段重新计。状态须已记过当天（`recordStreakDay`）。
    private static func freezesLevel(_ state: CUSUMState, levelFreezeCapDays: Int?) -> Bool {
        guard state.statistic > 0 else { return false }
        guard let cap = levelFreezeCapDays else { return true }
        return (state.positiveStreakDays ?? 0) <= cap
    }
}
