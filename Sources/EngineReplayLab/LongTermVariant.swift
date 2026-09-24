import Foundation
import ModelEngine

/// 长期层的反事实变体：在引擎已出的发现上再加一道更严的门（发现集合只会变小），不改引擎。
/// 更宽松的方向没法离线得到（引擎没报的不在轨迹里；重跑趋势 DLM 超出本实验的范围），报告只评估收紧。
public struct LongTermVariant: Sendable, Hashable {

    public enum Rule: String, Sendable, Hashable, CaseIterable {
        /// 现行规则（规格 7.2），全部发现。
        case current
        /// 连续两次 28 天评估同指标同向才报。首报推迟一个节拍。
        case consecutive
        /// 约 95% 可信区间不含 0（90% 半宽 × 1.96/1.645，正态近似；趋势 DLM 的 df 通常 >30）。
        case credible95
        /// 幅度门 1.5 × MCID。
        case strongerMagnitude
    }

    public let rule: Rule

    public init(rule: Rule) {
        self.rule = rule
    }

    public static let catalog: [LongTermVariant] = Rule.allCases.map(LongTermVariant.init)

    public var name: String {
        switch rule {
        case .current: "现行"
        case .consecutive: "连续两次评估同向"
        case .credible95: "95% 可信区间"
        case .strongerMagnitude: "1.5 × MCID"
        }
    }

    /// 正态 0.975 与 0.95 分位之比：把 90% 区间的半宽换成 95%。
    static let credible95Ratio = 1.959_964 / 1.644_854

    public func events(in days: [DayTrace]) -> [DetectionEvent] {
        let all = days.flatMap { day in day.longTermFindings.map { (day, $0) } }
        return all.compactMap { day, finding in
            let pass: Bool
            switch rule {
            case .current:
                pass = true
            case .consecutive:
                pass = all.contains { other, previous in
                    previous.key == finding.key && previous.isImprovement == finding.isImprovement
                        && (21...35).contains(day.row - other.row)
                }
            case .credible95:
                let halfWidth = (finding.credibleInterval.upperBound - finding.credibleInterval.lowerBound) / 2
                pass = abs(finding.cumulativeChange) > Self.credible95Ratio * halfWidth
            case .strongerMagnitude:
                pass = abs(finding.cumulativeChange) > 1.5 * (EngineParameters.LongTerm.mcid[finding.key] ?? 0)
            }
            return pass
                ? DetectionEvent(row: day.row, night: day.night, key: finding.key, isImprovement: finding.isImprovement)
                : nil
        }
    }
}
