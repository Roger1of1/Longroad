import Foundation
import Ingestion

/// X 表跨源行比较的三种判据（阶段 7 Task 5）：阶段 4 的固定带（对照）、R-P7-22 的个人偏移（生产）、计划预注册的唯一备选带宽。
/// D_d 三者同一个（生产的 `CrossSourceRHRCheck.differences`，计划「D_d 的算法不变」）。
public enum CrossSourceRule: String, Sendable, CaseIterable {
    /// 阶段 4 Task 6 的生产判据（阶段 7 之前）：最近 14 个日历日的 D_d 全在且全在 [0, 10] 之外 →「不一致」、抑制。
    /// 只留在实验室作对照：同一次回放里给出「改动前」的列，逐位复现第 16 节 X 表的固定带行。
    case legacyFixedBand
    /// 生产（裁定 R-P7-22）：`CrossSourceRHRCheck.timeline(…, tuning: .production)`，抑制 ⇔ `shifted`。
    case production
    /// 计划 Task 5 预注册的唯一备选：带 = 偏移 ± max(6, 3.5 × 1.4826 × MAD)。
    case preregisteredFallback

    /// 阶段 4 的固定带（规格 4.4 原文；已从生产撤下）。
    public static let legacyBand: ClosedRange<Double> = 0...10

    public var title: String {
        switch self {
        case .legacyFixedBand: "旧固定带 [0, 10]（阶段 7 之前的生产）"
        case .production: "个人偏移 max(5, 3s)（R-P7-22，生产）"
        case .preregisteredFallback: "预注册备选 max(6, 3.5s)"
        }
    }

    /// 逐日的判定：`suppressed[i]` = 第 i 个日历日推送是否被抑制；`statuses` 是个人偏移两种判据的逐日状态（固定带为 nil）。
    public func evaluate(days: [CrossSourceRHRDay], restarts: [String]) -> (suppressed: [Bool], statuses: [CrossSourceRHRStatus]?) {
        switch self {
        case .legacyFixedBand:
            let differences = CrossSourceRHRCheck.differences(days: days, restarts: restarts)
            let run = CrossSourceRHRCheck.runDays
            let suppressed = differences.indices.map { index in
                index >= run - 1 && differences[(index - run + 1)...index].allSatisfy { value in
                    value.map { !Self.legacyBand.contains($0) } ?? false
                }
            }
            return (suppressed, nil)
        case .production, .preregisteredFallback:
            let tuning: CrossSourceRHRTuning = self == .production ? .production : .preregisteredFallback
            let statuses = CrossSourceRHRCheck.timeline(days: days, restarts: restarts, tuning: tuning)
            return (statuses.map(\.suppressesRHRAlerts), statuses)
        }
    }
}
