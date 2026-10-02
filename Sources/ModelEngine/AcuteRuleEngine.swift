import Foundation
import VitalsCore

/// 规格 7.1 急性层规则集 R0–R4。
///
/// 纯函数状态机：同一 (state, dayIndex, baseline, row, previousRow) 永远给出同一输出与同一新状态；
/// 不看日历、不用随机数、不遍历无序集合（`relabelDays` 由整数区间生成，`AcuteChannel.allCases` 顺序固定）。
///
/// 每夜判定顺序（固定）：
/// 1. R0  上下文调阈：只看 `row.labels`，与基线是否存在无关。
/// 2. R1b 确认前一夜的待定外源：`pendingExogenous == dayIndex − 1` 且当夜 RHR < 基线中位数 + 2 bpm
///        → `relabelDays[dayIndex − 1] = .exogenous`；无论成否清空待定。
/// 3. 清理 R3 窗口（簇第 3–4 夜）已过的簇起点。
/// 4. 无基线 → streak 清零、返回 `.none`（R0 字段仍有效）。
/// 5. R4  热夜：皮温_z ≥ 2 且（RHR↑ 或 rMSSD_z ≤ −2）且 RR_z < 1。RHR↑ 与 R2 同判据（见 `isRHRElevated`）。
/// 6. R1a 当夜外源待定：非热夜、候选尚未成立（R-8-9）、RHR_z ≥ 2 或 rMSSD_z ≤ −2、RR_z < 1.5、皮温_z < 1.5、
///        睡眠结构较前一夜变差 → `pendingExogenous = dayIndex`。
/// 7. R2  候选：热夜清零 streak；否则 RHR ≥ 中位数 + 4 或 RHR_z ≥ 2 → streak += 1
///        （RR_z ≥ 2 或皮温_z ≥ 2 记 `lastSecondaryDay`），否则清零；
///        streak ≥ 2 且 streak 内有次要通道 且 R1a 未成立 → 写 `clusterStartDay = dayIndex − streak + 1`（不看 R0）；
///        再且 R0 允许 → 当夜判候选、置黄。
/// 8. R3  撤销：当夜是簇的第 3–4 夜（簇起点为第 1 夜）、当夜 RHR 不再升高、有基线的通道齐全且 |z| < inBandZ
///        → `relabelDays[clusterStartDay..<dayIndex] = .transientImmune`，清簇起点。
/// 9. 判定优先级：热夜 > 候选 > 外源 > 无（三者的条件互斥，优先级只是成文）。
///
/// R1b 放在 R4 之前，是因为它只关心前一夜，与当夜属于哪条规则无关。
///
/// 校准夜（规格 5.7，阶段 3 Task 2）：`EngineRunner` 传进来的 `row` / `previousRow` 是 `FeatureRow.detectorRow`——
/// `user_calibrating` 的夜四个清晨字段已置 nil，基线的 `z` 也为空，状态机按下面「有基线但当夜缺观测」处理，本类型不另判。
///
/// 两种缺失（骨架 R-8-5 + 风险闸裁定 R-8-8）：
/// - 通道**有基线但当夜缺观测**（`baseline.median[c] != nil`、`baseline.z[c] == nil`）：对所有「< 上限」与「≥ 阈值」
///   条件一律视为不成立——判定需要正向证据。
/// - 通道**没有基线**（`baseline.median[c] == nil`，例如皮温常年缺席的设备）：R1 的上限判定与 R3 的带内判定
///   **跳过**该通道（它给不出任何方向的证据，不能让 R1、R3 整体失效）；R2 的次要通道、R4 的皮温仍要正向证据。
public enum AcuteRuleEngine {

    private typealias Rules = EngineParameters.AcuteRules

    /// `sleepWorsened`：R1「睡眠结构较前一夜变差」的判据（阶段 7 Task 10，`AcuteTuning`）；缺省 `.fixedDeltas` 即 2.11.0 的规则。
    /// `.zBased` 读 `baseline.auxiliaryZ`（调用方须让 `RobustBaseline.assess` 算辅助通道）。
    /// `r0Labels`：R0 看的标签集合（阶段 7 Task 12，`MenstrualHandling.r0Labels`：LUTEAL 留不留在 R0）；缺省 `Rules.contextLabels`（2.12.0）。
    public static func step(
        _ state: inout AcuteRuleState,
        dayIndex: Int,
        baseline: BaselineAssessment?,
        row: FeatureRow,
        previousRow: FeatureRow?,
        sleepWorsened criteria: AcuteTuning.SleepWorsenedCriteria = .fixedDeltas,
        r0Labels: Set<ContextLabel> = EngineParameters.AcuteRules.contextLabels
    ) -> AcuteStepOutput {
        // R0 上下文调阈：只看当夜标签，与基线是否存在无关。倍数按标签取最大（阶段 7 Task 15，`EngineParameters.Labels`）。
        let contextMultiplier = EngineParameters.Labels.thresholdMultiplier(labels: row.labels, r0Labels: r0Labels)
        let hasContextLabel = contextMultiplier != nil
        // 1.0 是乘法单位元（不调阈），不是可调参数。
        let thresholdMultiplier = contextMultiplier ?? 1.0
        let allowsStandaloneTrigger = !hasContextLabel

        var relabelDays: [Int: ContextLabel] = [:]

        // R1b：确认前一夜的待定外源判定。待定只对紧接的下一夜有效，过期或无法确认即丢弃。
        if let pending = state.pendingExogenous {
            if pending == dayIndex - 1,
               let rhr = row.sleepRHR,
               let median = baseline?.median[.sleepRHR],
               rhr < median + Rules.exogenousRecoveryMarginBPM {
                relabelDays[pending] = .exogenous
            }
            state.pendingExogenous = nil
        }

        // R3 窗口已过的簇起点不再有用，清掉以便下一个簇能重新记起点。
        expireCluster(&state, dayIndex: dayIndex)

        guard let baseline else {
            // 无基线：当夜无法判定 RHR 是否升高，按「缺观测视为条件不成立」处理，streak 断开。
            state.candidateStreak = 0
            state.lastSecondaryDay = nil
            return AcuteStepOutput(
                verdict: .none,
                addedLabels: [],
                relabelDays: relabelDays,
                thresholdMultiplier: thresholdMultiplier,
                allowsStandaloneTrigger: allowsStandaloneTrigger,
                isYellow: false
            )
        }

        let rhrZ = baseline.z[.sleepRHR]
        let respiratoryZ = baseline.z[.respiratoryRate]
        let skinTempZ = baseline.z[.skinTemp]
        let lnRMSSDZ = baseline.z[.lnRMSSD]

        // RHR↑（R2 / R4 共用）：RHR ≥ 中位数 + 4 bpm 或 RHR_z ≥ 2。
        let rhrElevated = isRHRElevated(row: row, baseline: baseline, rhrZ: rhrZ)
        // HRV↓（R1 / R4 共用）：ln rMSSD_z ≤ −2。
        let hrvDepressed = meets(lnRMSSDZ, atMost: Rules.lnRMSSDZTrigger)

        // R4 热夜：皮温_z ≥ 2 且（RHR↑ 或 HRV↓）且 RR_z < 1。只记录，不通知，不进 R2。
        // 规格 R4 的「RHR↑」没有单独定义，取与 R2 相同的判据（绝对值或 z）：否则 MAD 大的用户
        // RHR = 中位数 + 5 bpm 但 z = 1.8 的过热夜会漏出 R4、反而给 R2 的 streak 计一夜（审查发现 8）。
        let isHotNight = meets(skinTempZ, atLeast: Rules.hotNightSkinTempZ)
            && (rhrElevated || hrvDepressed)
            && meets(respiratoryZ, below: Rules.hotNightRespiratoryZCeiling)

        // R-8-9：进入当夜时候选已成立（streak ≥ 2 且 streak 内已有次要通道）→ 当夜不得退回 R1。
        // 真感染中途一夜呼吸率回落 + REM 缩短不该把候选打断（否则 Task 14 给它临时 EXOGENOUS、CUSUM 那夜喂 nil，红色推迟）。
        // 以进入时的状态计：streak 第 2 夜（候选尚未成立）的 REM 缩短仍按规格「退回 R1」。
        let candidateEstablished = state.candidateStreak >= Rules.candidateMinimumStreak
            && state.lastSecondaryDay != nil

        // R1a：RHR_z ≥ 2 或 rMSSD_z ≤ −2（规格 R1 原文只用 z），但 RR_z < 1.5 且皮温_z < 1.5，且睡眠结构较前一夜变差。
        // 热夜的皮温_z ≥ 2 已超过 1.5 上限，两者天然互斥；显式写 !isHotNight 是为了让顺序 R4 → R1 成文。
        // 上限判定对无基线的通道跳过（R-8-8）。
        let r1Fires = !isHotNight
            && !candidateEstablished
            && (meets(rhrZ, atLeast: Rules.rhrZTrigger) || hrvDepressed)
            && belowCeilingOrUnassessable(.respiratoryRate, baseline: baseline, ceiling: Rules.exogenousRespiratoryZCeiling)
            && belowCeilingOrUnassessable(.skinTemp, baseline: baseline, ceiling: Rules.exogenousSkinTempZCeiling)
            && sleepWorsened(row: row, previousRow: previousRow, baseline: baseline, criteria: criteria)
        if r1Fires {
            state.pendingExogenous = dayIndex
        }

        // R2 疑似疾病候选。
        var r2Fires = false
        if isHotNight {
            // R4：热夜不算病理性 RHR 升高，streak 断开、旧 streak 的次要通道一并作废（骨架 R-8-5）。
            state.candidateStreak = 0
            state.lastSecondaryDay = nil
        } else if rhrElevated {
            state.candidateStreak += 1
            let secondaryElevated = meets(respiratoryZ, atLeast: Rules.secondaryZTrigger)
                || meets(skinTempZ, atLeast: Rules.secondaryZTrigger)
            if secondaryElevated {
                state.lastSecondaryDay = dayIndex
            }
            // R2 的生理条件：连续 ≥ 2 夜、streak 内有次要通道、当夜没有「退回 R1」。
            let r2Conditions = state.candidateStreak >= Rules.candidateMinimumStreak
                && state.lastSecondaryDay != nil
                && !r1Fires
            if r2Conditions {
                // 簇起点 = streak 第一夜，同一 streak 内每夜重算得到同一值。
                // 不看 R0：带 WEEKEND 等标签的夜只是不置黄，簇仍然存在，否则 R3 看不见跨周末的疫苗簇（风险闸修正 1）。
                state.clusterStartDay = dayIndex - state.candidateStreak + 1
            }
            // R0 只压 verdict / isYellow：带上下文标签的夜不允许单独触发。
            r2Fires = r2Conditions && allowsStandaloneTrigger
        } else {
            state.candidateStreak = 0
            state.lastSecondaryDay = nil
        }

        // R3 短暂免疫撤销：当夜是簇的第 3–4 夜、当夜 RHR 不再升高、有基线的通道齐全且全部 |z| < inBandZ
        // → clusterStartDay..<dayIndex 改标 TRANSIENT_IMMUNE（回带的当夜不标，骨架 R-8-2）。
        // `!rhrElevated`（风险闸修正 2）：MAD > 2 bpm 时「RHR ≥ 中位数 + 4」与「|z| < 1.349」可以同时成立，
        // 没有这一条，候选夜会在置黄的同一步撤销自己所在的簇；比 `!r2Fires` 严，标签夜 RHR 仍高时同样不撤。
        // 同键覆盖 R1b 写入的 EXOGENOUS：簇的整体解释优先于单夜解释（R-8-9 之下已不可达，保留为防御性语义）。
        if let start = state.clusterStartDay,
           !rhrElevated,
           Rules.transientImmuneWindow.contains(clusterNight(dayIndex: dayIndex, start: start)),
           allChannelsInBand(baseline) {
            for day in start..<dayIndex {
                relabelDays[day] = .transientImmune
            }
            state.clusterStartDay = nil
        }

        let verdict: AcuteVerdict
        if isHotNight {
            verdict = .hotNight
        } else if r2Fires {
            verdict = .illnessCandidate
        } else if r1Fires {
            verdict = .exogenousSingleNight
        } else {
            verdict = .none
        }

        return AcuteStepOutput(
            verdict: verdict,
            addedLabels: [],
            relabelDays: relabelDays,
            thresholdMultiplier: thresholdMultiplier,
            allowsStandaloneTrigger: allowsStandaloneTrigger,
            isYellow: r2Fires
        )
    }

    // MARK: - 私有

    /// z ≥ threshold；缺观测视为不成立。
    private static func meets(_ z: Double?, atLeast threshold: Double) -> Bool {
        guard let z else { return false }
        return z >= threshold
    }

    /// z ≤ threshold；缺观测视为不成立。
    private static func meets(_ z: Double?, atMost threshold: Double) -> Bool {
        guard let z else { return false }
        return z <= threshold
    }

    /// z < threshold；缺观测视为不成立（「正常」也需要正向证据）。
    private static func meets(_ z: Double?, below threshold: Double) -> Bool {
        guard let z else { return false }
        return z < threshold
    }

    /// R2 / R4 的「RHR↑」：RHR ≥ 基线中位数 + 4 bpm 或 RHR_z ≥ 2。
    private static func isRHRElevated(row: FeatureRow, baseline: BaselineAssessment, rhrZ: Double?) -> Bool {
        if let rhr = row.sleepRHR,
           let median = baseline.median[.sleepRHR],
           rhr >= median + Rules.candidateRHRMarginBPM {
            return true
        }
        return meets(rhrZ, atLeast: Rules.rhrZTrigger)
    }

    /// R1 的「睡眠变差」。
    /// - `.fixedDeltas`（2.11.0）：REM 缩短 ≥ 900 s、总睡眠缩短 ≥ 1800 s、SpO2 下降 ≥ 0.5 点之一，与前一夜比。
    ///   无前一夜、或任一侧字段缺失（含 `FeatureRow.missing` 占位行）视为该条不成立。
    /// - `.zBased(threshold)`（阶段 7 Task 10，裁定 R-P7-16）：REM 或 SpO₂ 的滞后基线 z（`baseline.auxiliaryZ`）≤ threshold 之一，
    ///   或总睡眠比前一夜短 ≥ 1800 s（TST 的夜间噪声约 33 分，与 30 分同量级，保留）。没有辅助 z（缺基线或当夜缺观测）即该条不成立。
    private static func sleepWorsened(
        row: FeatureRow, previousRow: FeatureRow?, baseline: BaselineAssessment, criteria: AcuteTuning.SleepWorsenedCriteria
    ) -> Bool {
        switch criteria {
        case .fixedDeltas:
            return sleepWorsened(row: row, previousRow: previousRow)
        case .zBased(let threshold):
            if AuxiliaryChannel.sleepWorsenedChannels.contains(where: { meets(baseline.auxiliaryZ[$0], atMost: threshold) }) {
                return true
            }
            guard let previousRow, let tst = row.totalSleepTime, let previousTST = previousRow.totalSleepTime else { return false }
            return previousTST - tst >= Rules.tstReductionMinimum
        }
    }

    /// 2.11.0 的判据：REM 缩短 ≥ 900 s、总睡眠缩短 ≥ 1800 s、SpO2 下降 ≥ 0.5 点之一，与前一夜比。
    /// 无前一夜、或任一侧字段缺失（含 `FeatureRow.missing` 占位行）视为该条不成立。
    private static func sleepWorsened(row: FeatureRow, previousRow: FeatureRow?) -> Bool {
        guard let previousRow else { return false }
        if let rem = row.remTime, let previousREM = previousRow.remTime,
           previousREM - rem >= Rules.remReductionMinimum {
            return true
        }
        if let tst = row.totalSleepTime, let previousTST = previousRow.totalSleepTime,
           previousTST - tst >= Rules.tstReductionMinimum {
            return true
        }
        if let spo2 = row.spo2, let previousSpO2 = previousRow.spo2,
           previousSpO2 - spo2 >= Rules.spo2DropPoints {
            return true
        }
        return false
    }

    /// R1 的上限判定（R-8-8 两种缺失）：通道没有基线 → 跳过（视为成立）；有基线但当夜缺观测 → 不成立；否则 z < ceiling。
    private static func belowCeilingOrUnassessable(
        _ channel: AcuteChannel, baseline: BaselineAssessment, ceiling: Double
    ) -> Bool {
        guard baseline.median[channel] != nil else { return true }
        return meets(baseline.z[channel], below: ceiling)
    }

    /// R3：有基线的通道全部有观测且 |z| < inBandZ（= 2 / 1.4826，与典型范围 ±2 MAD 同一尺度，骨架 R-8-1）。
    /// 双侧：ln rMSSD 仍压在下侧同样不算回带。有基线但当夜缺观测的通道即不成立（回带需要每个通道的正向证据，
    /// 骨架 R-8-5）；没有基线的通道跳过（R-8-8，否则皮温常年缺席的用户永远撤销不了疫苗簇）。
    /// 簇存在就意味着 RHR 与至少一个次要通道有基线，所以这里不会四通道全部跳过。
    private static func allChannelsInBand(_ baseline: BaselineAssessment) -> Bool {
        AcuteChannel.allCases.allSatisfy { channel in
            guard baseline.median[channel] != nil else { return true }
            guard let value = baseline.z[channel] else { return false }
            return abs(value) < Rules.inBandZ
        }
    }

    /// 当夜在簇内的序号：簇起点为第 1 夜。规格 7.1 R3「第 3–4 夜全部通道回到带内（疫苗反应 4 夜内回基线）」
    /// 按这个序号读，`transientImmuneWindow = 3...4` 即簇的第 3、4 夜（审查发现 2 方案 (a)）。
    private static func clusterNight(dayIndex: Int, start: Int) -> Int {
        dayIndex - start + 1
    }

    /// R3 窗口（簇第 3–4 夜）已过的簇起点不再有用，清掉以便下一个簇能重新记起点。
    private static func expireCluster(_ state: inout AcuteRuleState, dayIndex: Int) {
        if let start = state.clusterStartDay,
           clusterNight(dayIndex: dayIndex, start: start) > Rules.transientImmuneWindow.upperBound {
            state.clusterStartDay = nil
        }
    }
}
