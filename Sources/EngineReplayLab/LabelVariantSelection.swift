import Foundation
import Ingestion

/// W2 表的选格与采纳判定（阶段 7 Task 15；规则原文见计划 T15「执行口径」、裁定 R-P7-H8）。按未取整的点估计比（R-P7-C5）。
///
/// **ALTITUDE**（调参种子，只在八格里选）：目标 = 高原段红色 / 100 段最低；可行 ⇔ 空跑 ALTITUDE 起段 ≤ 0.5 / 人年、感染检出 ≥ 现行 − 1 个百分点、
/// 红色 ≤ 3.00、推送 ≤ 6.0、长期 ≤ 2、行为 ≤ 4、DLM 失效 0；目标差 < 0.5 / 100 段为并列，取 D、K、R 依次更大（更严）。
/// 留出：选中的格起段 ≤ 0.5、检出 ≥ 现行 − 2 个百分点、红色 ≤ 3.15、推送 ≤ 6.0、长期 ≤ 2，且高原段红色 / 100 段低于留出上的现行 → 采纳。
/// **T15₀**（CLOCK_SHIFT 与 FEELING_UNWELL，不选格）：调参种子红色 ≤ 3.00、检出 ≥ 现行 − 1、推送 ≤ 6.0、长期 ≤ 2、行为 ≤ 4；
/// 留出红色 ≤ 3.15、检出 ≥ 现行 − 2，其余同 → 采纳。
public enum LabelVariantSelection {

    public static let nullSegmentBudget = 0.5
    public static let redBudget = 3.0
    public static let holdoutRedBudget = 3.15
    public static let pushBudget = 6.0
    public static let longTermBudget = 2.0
    public static let behaviorBudget = 4.0
    public static let tie = 0.5

    /// 一格对现行的预算逐条（标题, 成不成立）。`altitude` 为 true 时加起段一条；留出时另加「高原段红色低于现行」。
    public static func checks(
        _ tally: LabelVariantTally, control: LabelVariantTally, isHoldout: Bool, altitude: Bool
    ) -> [(title: String, passed: Bool)] {
        var result: [(title: String, passed: Bool)] = []
        if altitude {
            result.append(("空跑高原起段 ≤ 0.5 / 人年", tally.nullAltitudeSegmentsPerYear.map { $0 <= nullSegmentBudget } ?? false))
        }
        let tolerance = isHoldout ? 0.02 : 0.01
        if let mine = tally.detection, let reference = control.detection {
            result.append(("感染检出 ≥ 现行 − \(isHoldout ? 2 : 1) 个百分点", mine >= reference - tolerance))
        } else {
            result.append(("感染检出 ≥ 现行 − \(isHoldout ? 2 : 1) 个百分点", false))
        }
        let red = isHoldout ? holdoutRedBudget : redBudget
        result.append(("红色 ≤ \(ReplayReport.fixed(red))", tally.redEventRate.map { $0 <= red } ?? false))
        result.append(("推送 ≤ 6.0", tally.pushRate.map { $0 <= pushBudget } ?? false))
        result.append(("长期 ≤ 2", tally.longTermRate.map { $0 <= longTermBudget } ?? false))
        if !isHoldout {
            result.append(("行为 ≤ 4", tally.behaviorRate.map { $0 <= behaviorBudget } ?? false))
            if altitude { result.append(("DLM 失效用户 0", tally.numericallyBrokenUsers == 0)) }
        } else if altitude, let mine = tally.altitudeRedPer100, let reference = control.altitudeRedPer100 {
            result.append(("高原段红色低于现行", mine < reference))
        } else if altitude {
            result.append(("高原段红色低于现行", false))
        }
        return result
    }

    /// 调参种子上选出的 ALTITUDE 格；没有可行格为 nil。
    public static func selectAltitude(_ tallies: [LabelVariant: LabelVariantTally]) -> LabelVariant? {
        guard let control = tallies[.control] else { return nil }
        let feasible = LabelVariant.altitudeCells.compactMap { variant -> (variant: LabelVariant, altitude: AltitudeSettings, target: Double)? in
            guard let altitude = variant.settings.altitude, let tally = tallies[variant], let target = tally.altitudeRedPer100,
                  checks(tally, control: control, isHoldout: false, altitude: true).allSatisfy(\.passed) else { return nil }
            return (variant, altitude, target)
        }
        guard let best = feasible.map(\.target).min() else { return nil }
        return feasible.filter { $0.target < best + tie }.max { $0.altitude < $1.altitude }?.variant
    }

    /// T15₀ 在一组种子上过不过预算。
    public static func withoutAltitudePasses(_ tallies: [LabelVariant: LabelVariantTally], isHoldout: Bool) -> Bool {
        guard let control = tallies[.control], let tally = tallies[.withoutAltitude] else { return false }
        return checks(tally, control: control, isHoldout: isHoldout, altitude: false).allSatisfy(\.passed)
    }
}
