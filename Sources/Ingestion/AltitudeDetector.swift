import Foundation
import ModelEngine
import VitalsCore

/// ALTITUDE 的判定（阶段 7 Task 15，裁定 R-P7-24；执行口径见计划 T15、裁定 R-P7-H8）。纯函数、确定性。
///
/// 在已贴好其它标签的行上逐行往前走（标签序列器之后、引擎之前）：
/// - **可判**：当夜有 SpO₂、且滞后稳健基线给得出 SpO₂ 的中心（辅助通道 `bloodOxygen`）；起段另要睡眠 RHR 的基线 z。不可判的行跳过——
///   不打、不打断也不计数（段内同样不打、不结束段）。
/// - **降幅** d = SpO₂ 基线中心 − 当夜 SpO₂。**起段**：连续 K 个可判行都是 d ≥ D 且 RHR z ≥ R → 从这 K 行的第一行起打；
///   **续段**：之后的可判行 d ≥ 1.5 接着打，第一次 d < 1.5 的那一行仍打，其后结束；下一段重新满足起段条件。
/// - 打上的行立刻进后面各行的基线剔除（ALTITUDE 在 `EngineParameters.Baseline.excludedLabels` 里），与引擎看到的窗一致。
///
/// 刻度与下限取 `AcuteTuning.production`（与急性层同一来源），但急性激活日集合取空——判定在引擎之前跑，拿不到引擎状态；
/// 档案选项取 `BaselineOptions.forProfile`（月经处理为旧口径时与引擎相同）。
public enum AltitudeDetector {

    /// 要加 ALTITUDE 的行下标（升序）。
    public static func nights(
        rows: [FeatureRow], profile: UserProfile, settings: AltitudeSettings, tuning: AcuteTuning = .production
    ) -> [Int] {
        events(rows: rows, profile: profile, settings: settings, tuning: tuning).map(\.index)
    }

    /// 同上，另给每一行「哪一行处理完才知道它该打」（`knownAt`）：起段那 K 行在第 K 行才知道（前 K − 1 行是事后补标），
    /// 续段的行当夜就知道。判定只往前看，所以用前 t 行跑出来的结果与用全部行跑、只取 `knownAt ≤ t` 的逐行相同——
    /// 回放实验室按它复原生产每天运行时看到的标签（事后补标从受影响的夜续跑、已推的不撤回）。
    public static func events(
        rows: [FeatureRow], profile: UserProfile, settings: AltitudeSettings, tuning: AcuteTuning = .production
    ) -> [(index: Int, knownAt: Int)] {
        let base = tuning.baselineScale(profile: profile, acuteActiveDays: [])
        let scale = BaselineScale(source: base.source, floors: base.floors, acuteActiveDays: [], auxiliary: [.bloodOxygen])
        let options = BaselineOptions.forProfile(profile)
        var working = rows
        var labeled: [(index: Int, knownAt: Int)] = []
        var pending: [Int] = []
        var inSegment = false

        func mark(_ index: Int, knownAt: Int) {
            working[index] = working[index].adding(labels: [.altitude])
            labeled.append((index, knownAt))
        }

        for t in rows.indices {
            guard let spo2 = working[t].spo2,
                  let assessment = RobustBaseline.assess(rows: working, at: t, options: options, scale: scale),
                  let center = assessment.auxiliaryMedian[.bloodOxygen] else { continue }
            let drop = center - spo2
            if inSegment {
                mark(t, knownAt: t)
                if drop < AltitudeSettings.continueDrop { inSegment = false }
                continue
            }
            guard let rhrZ = assessment.z[.sleepRHR] else { continue }
            if drop >= settings.spo2Drop && rhrZ >= settings.rhrZ {
                pending.append(t)
            } else {
                pending.removeAll()
            }
            if pending.count >= settings.consecutiveNights {
                for index in pending { mark(index, knownAt: t) }
                pending.removeAll()
                inSegment = true
            }
        }
        return labeled
    }

    /// 把 `nights` 的结果贴到行上。
    public static func labeling(
        rows: [FeatureRow], profile: UserProfile, settings: AltitudeSettings?, tuning: AcuteTuning = .production
    ) -> [FeatureRow] {
        guard let settings else { return rows }
        var result = rows
        for index in nights(rows: rows, profile: profile, settings: settings, tuning: tuning) {
            result[index] = result[index].adding(labels: [.altitude])
        }
        return result
    }
}
