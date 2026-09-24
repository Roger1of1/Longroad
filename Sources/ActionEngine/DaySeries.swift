import Foundation

/// 今天 + 严格早于今天的历史，按 `dayIndex` 索引（阶段 4b 计划 Global Constraints「确定性」）：
/// 历史进来后丢掉不早于今天的、同一 `dayIndex` 取数组里最后一个；窗口一律按下标区间取，缺的下标不补、也不让窗口往前多伸
///（缺结算的日子不让「最近 60 条」跨出 60 天）。所以历史给入的顺序不影响任何结果。
struct DaySeries: Sendable {
    let today: ActionDay
    private let byIndex: [Int: ActionDay]

    init(today: ActionDay, history: [ActionDay]) {
        var byIndex: [Int: ActionDay] = [:]
        for day in history where day.dayIndex < today.dayIndex {
            byIndex[day.dayIndex] = day
        }
        byIndex[today.dayIndex] = today
        self.today = today
        self.byIndex = byIndex
    }

    /// 今天的下标 t。
    var t: Int { today.dayIndex }

    /// 下标为 `index` 的日子；没有为 nil。
    func day(at index: Int) -> ActionDay? {
        byIndex[index]
    }

    /// 下标在 [lower, upper] 内的日子，按 `dayIndex` 升序；缺的下标跳过。`lower > upper` 为空。
    func days(from lower: Int, through upper: Int) -> [ActionDay] {
        guard lower <= upper else { return [] }
        return (lower...upper).compactMap { byIndex[$0] }
    }

    /// 以今天为末尾、含今天的 `length` 个下标 [t − length + 1, t] 内的日子。
    func window(endingToday length: Int) -> [ActionDay] {
        days(from: t - length + 1, through: t)
    }
}
