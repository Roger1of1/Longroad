import Foundation
import VitalsCore

/// 合格读段判定（规格 9.2「合格条件」），**在分析时做**：EXOGENOUS 要到次夜才改标，所以标签与急性候选都用分析时的最新值，
/// 单元里的 `labelsAtStart` 只留作审计。
///
/// 条件（全部满足才合格）：会话已结束并写了结束字段；会话未被 3 小时兜底截断（整场口径，裁定 R4-7-1：兜底收尾那场的读段
/// 全部不合格）；读段有效 ≥ 10 分钟；当日不带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE；当日急性候选（R2）未激活。
/// 前三条的口径由 `ExperimentUnit.recordSessionEnd` 定，与 `FocusSessionMachine.isEligibleReadingSegment` 相同。
public enum UnitEligibility {

    /// 不合格原因的词表；`reasons` 按这里的顺序列出（截断 → 过短 → 排除标签按 rawValue → 急性候选），全部成立的都列。
    public enum Reason {
        /// 结束字段未写（会话未结束，结局未定）；此时不再看截断与时长。
        public static let notEnded = "notEnded"
        public static let truncatedByTimeout = "truncatedByTimeout"
        public static let tooShort = "tooShort"
        public static let acuteCandidate = "acuteCandidate"

        /// 当日带排除标签：`"label:<rawValue>"`。
        public static func label(_ label: ContextLabel) -> String {
            "label:" + label.rawValue
        }
    }

    public static func evaluate(unit: ExperimentUnit, dayLabels: Set<ContextLabel>, acuteCandidateActive: Bool) -> EligibilityVerdict {
        var reasons: [String] = []
        if let minutes = unit.effectiveMinutes, let truncated = unit.truncatedByTimeout {
            if truncated {
                reasons.append(Reason.truncatedByTimeout)
            }
            if minutes < Double(ExperimentConstants.minimumEligibleReadingMinutes) {
                reasons.append(Reason.tooShort)
            }
        } else {
            reasons.append(Reason.notEnded)
        }
        let excluded = dayLabels.intersection(ExperimentConstants.excludedLabels).sorted { $0.rawValue < $1.rawValue }
        reasons.append(contentsOf: excluded.map(Reason.label))
        if acuteCandidateActive {
            reasons.append(Reason.acuteCandidate)
        }
        return EligibilityVerdict(eligible: reasons.isEmpty, reasons: reasons)
    }
}
