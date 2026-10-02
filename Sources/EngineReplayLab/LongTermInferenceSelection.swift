import Foundation
import ModelEngine

/// T17 的选择与采纳判定（计划 T17「执行口径」，裁定 R-P7-H9）。规则原文见计划；本类型是它的可执行形式，按未取整的点估计比（R-P7-C5）。
///
/// - **可行**（调参种子）：(i) 空跑 8 周长期发现 / 长期层激活人年 ≤ C0 的同一数；(ii) 只有噪声的 ln rMSSD 发现 ≤ 0.05；(iii) 长期 ≤ 2；
///   (iv) 无意义推送 ≤ 6.0。C0 自己按 (ii)–(iv) 判（(i) 对自己恒成立）；C0 不可行时只作对照。
/// - **目标**：五个慢变化同方向检出的不加权平均最大；相差 < 0.5 个百分点为并列，取改动更少的（C0 < C1 < C2）。没有可行格保留 C0。
/// - **防变哑**：选中者的目标比 C0 低 5 个百分点以上（任一组种子）→ 不自动采纳，交 owner。
/// - **留出**：选中者 (i)–(iv) 照调参口径都过、且没有触发防变哑 → 采纳。
/// - **同比**：只在选中 C1 或 C2 时判：两组种子上空跑同比 ≤ 0.3 / 长期层激活人年 → 同比进周报，(iii) 用含同比的数再判一次。
public enum LongTermInferenceSelection {

    public static let noiseHRVBudget = 0.05
    public static let longTermBudget = 2.0
    public static let pushBudget = 6.0
    public static let tieDetection = 0.005
    public static let muteMargin = 0.05
    public static let yearOverYearBudget = 0.3

    public enum Constraint: String, Sendable, CaseIterable {
        case nullNotAboveCurrent
        case noiseHRV
        case longTerm
        case pushes

        public var title: String {
            switch self {
            case .nullNotAboveCurrent: "(i) 空跑长期发现 ≤ C0"
            case .noiseHRV: "(ii) 只有噪声的 ln rMSSD ≤ 0.05"
            case .longTerm: "(iii) 长期 ≤ 2"
            case .pushes: "(iv) 推送 ≤ 6.0"
            }
        }
    }

    /// 一个候选对 C0 的四条约束。
    public static func constraints(_ counts: LongTermInferenceCounts, current: LongTermInferenceCounts) -> [Constraint: Bool] {
        var result: [Constraint: Bool] = [:]
        if let mine = counts.longTermRate, let reference = current.longTermRate {
            result[.nullNotAboveCurrent] = mine <= reference
        } else {
            result[.nullNotAboveCurrent] = false
        }
        result[.noiseHRV] = counts.noiseHRVRate.map { $0 <= noiseHRVBudget } ?? false
        result[.longTerm] = counts.longTermRate.map { $0 <= longTermBudget } ?? false
        result[.pushes] = counts.pushRate.map { $0 <= pushBudget } ?? false
        return result
    }

    public static func isFeasible(_ counts: LongTermInferenceCounts, current: LongTermInferenceCounts) -> Bool {
        constraints(counts, current: current).values.allSatisfy { $0 }
    }

    /// 预注册选出的候选；没有可行格为 C0（保留现行，`nil` 表示连对照都没有数）。
    public static func select(_ tallies: [LongTermInferenceSettings: LongTermInferenceCounts]) -> LongTermInferenceSettings? {
        guard let current = tallies[.production] else { return nil }
        let feasible = tallies.filter { isFeasible($0.value, current: current) && $0.value.meanDetection != nil }
        guard let best = feasible.values.compactMap(\.meanDetection).max() else { return .production }
        let tied = feasible.filter { ($0.value.meanDetection ?? -1) > best - tieDetection }
        return tied.keys.min() ?? .production
    }

    /// 防变哑：选中者的目标比 C0 低超过 5 个百分点。
    public static func isMuted(_ counts: LongTermInferenceCounts, current: LongTermInferenceCounts) -> Bool {
        guard let mine = counts.meanDetection, let reference = current.meanDetection else { return false }
        return mine < reference - muteMargin
    }

    /// 采纳 ⇔ 调参种子上选中非 C0、留出种子上 (i)–(iv) 都过、两组都没有触发防变哑。
    public static func adopted(
        tuning: [LongTermInferenceSettings: LongTermInferenceCounts], holdout: [LongTermInferenceSettings: LongTermInferenceCounts]
    ) -> LongTermInferenceSettings? {
        guard let selected = select(tuning), selected != .production,
              let tuned = tuning[selected], let tuningCurrent = tuning[.production],
              let held = holdout[selected], let holdoutCurrent = holdout[.production],
              isFeasible(held, current: holdoutCurrent),
              !isMuted(tuned, current: tuningCurrent), !isMuted(held, current: holdoutCurrent) else { return nil }
        return selected
    }

    /// 同比进周报 ⇔ 两组种子上空跑同比 ≤ 0.3、含同比的长期 ≤ 2。
    public static func yearOverYearIntoDigest(_ counts: [LongTermInferenceCounts]) -> Bool {
        !counts.isEmpty && counts.allSatisfy { counts in
            (counts.yearOverYearRate.map { $0 <= yearOverYearBudget } ?? false)
                && (counts.longTermRateWithYearOverYear.map { $0 <= longTermBudget } ?? false)
        }
    }
}
