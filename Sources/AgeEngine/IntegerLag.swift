import Foundation

/// 显示整数的滞后规则（规格 6.4）：避免 Δ 在 x.5 附近来回时显示每周跳。
///
/// **滞后带**：显示整数 D 的带是「round(Δ) == D」的 Δ 区间，即 D > 0 时 [D − 0.5, D + 0.5)、D < 0 时 (D − 0.5, D + 0.5]、
/// D = 0 时 (−0.5, 0.5)（half away from zero）。Δ 在带内 → 显示不动，且 `lastRounded` 记回 D，出带计数从头来。
/// Δ 出带（候选 C ≠ D）时，改显示当且仅当下列之一：
/// - (a) 还没显示过（`displayedDelta == nil`）——首次显示不等待；
/// - (b) 上一次周更的候选也出了带、且与 C 在 D 的同一侧（`lastRounded` 与 C 同为 > D 或同为 < D；规格 6.4「连续 2 次周更
///   仍在同侧」，`Display.lagConsecutiveWeeks` = 2）——两次候选不必是同一个整数（D = 3 时先 4 后 5 也算），改成本次的 C；
/// - (c) 任一指标 |level − levelsAtLastChange| > 该指标 MDC95（累计变化超过最小可检测变化，立即改）。
/// 改后记 `levelsAtLastChange = levels`。每个新周的调用都更新 `lastRounded` 与 `weekIndex`。
/// 回带的那一周 `lastRounded` 记回 D，所以 Δ 在 x.5 两边来回（出带、回带、出带）永远凑不成连续两次。
///
/// **一周只算一次**：已经显示过、且 `weekIndex` ≤ 上次的调用（结算重试、`AgeEngine.version` 升级让 `_ageWeekly`
/// 过期后的本周重算、周更估计解不开）不算又一次周更——原样返回当前显示、状态不动。否则同周第二次调用会把本周
/// 自己刚记下的候选当成「上一次周更的候选」，一周之内就满足 (b)，绕过连续两周的要求。与 `BodyShapeSmoother` 同一约定。
///
/// **One exception, once** (AgeEngine 3.8.0): when the number in the state was made by an older formula, `commitAtOnce` replaces it
/// straight away. The lag keeps a number from jumping with a person's weeks; it is not there to hide that the formula changed.
public enum IntegerLag {

    /// 返回本次显示整数（可能不变）。`delta` 必须有限。
    @discardableResult
    public static func update(
        _ state: inout DisplayLagState,
        delta: Double,
        levels: [AgeMetric: Double],
        weekIndex: Int
    ) -> Int {
        precondition(delta.isFinite, "delta 必须是有限数")
        if let lastWeek = state.weekIndex, weekIndex <= lastWeek, let displayed = state.displayedDelta {
            return displayed
        }
        let candidate = roundedCandidate(delta)
        let previousRounded = state.lastRounded
        state.lastRounded = candidate
        state.weekIndex = weekIndex

        guard let displayed = state.displayedDelta else {
            // (a) 首次显示
            commit(candidate, levels: levels, to: &state)
            return candidate
        }
        guard candidate != displayed else {
            // 带内：不跳，也不重置 levelsAtLastChange（累计变化要跨周累计）
            return displayed
        }
        let consecutiveSameSide = previousRounded.map {                             // (b)
            $0 != displayed && ($0 > displayed) == (candidate > displayed)
        } ?? false
        let exceedsMDC = exceedsAnyMDC95(levels, since: state.levelsAtLastChange)   // (c)
        if consecutiveSameSide || exceedsMDC {
            commit(candidate, levels: levels, to: &state)
            return candidate
        }
        return displayed
    }

    /// Shows round(Δ) now, whatever the state holds and whichever weeks it has seen (type doc). The state ends as after a first showing,
    /// so the lag goes on from there. The week never moves back: a settlement of an older cycle must not let a week count twice.
    @discardableResult
    public static func commitAtOnce(
        _ state: inout DisplayLagState,
        delta: Double,
        levels: [AgeMetric: Double],
        weekIndex: Int
    ) -> Int {
        precondition(delta.isFinite, "delta 必须是有限数")
        let candidate = roundedCandidate(delta)
        state.lastRounded = candidate
        state.weekIndex = max(weekIndex, state.weekIndex ?? weekIndex)
        commit(candidate, levels: levels, to: &state)
        return candidate
    }

    /// 候选整数 = round(Δ)，half away from zero（`FloatingPointRoundingRule.toNearestOrAwayFromZero`）。
    public static func roundedCandidate(_ delta: Double) -> Int {
        Int(delta.rounded(.toNearestOrAwayFromZero))
    }

    /// 任一指标的水平自上次改显示以来变化 > MDC95。只比较两边都有的指标；按 `AgeMetric.allCases` 顺序遍历（确定性）。
    static func exceedsAnyMDC95(_ levels: [AgeMetric: Double], since reference: [AgeMetric: Double]) -> Bool {
        for metric in AgeMetric.allCases {
            guard let now = levels[metric], let then = reference[metric] else { continue }
            if abs(now - then) > AgeParameters.Display.mdc95(for: metric) {
                return true
            }
        }
        return false
    }

    private static func commit(_ candidate: Int, levels: [AgeMetric: Double], to state: inout DisplayLagState) {
        state.displayedDelta = candidate
        state.levelsAtLastChange = levels
    }
}
