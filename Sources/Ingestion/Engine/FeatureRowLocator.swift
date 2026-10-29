import Foundation
import VitalsCore

/// 把时刻定位到引擎的行（阶段 4 收口，控制者裁定 R4-C-3），不建整张行表。
///
/// 某晚没戴 WHOOP，WHOOP 的周期会拉长到下一次入睡；`FeatureRowBuilder` 在这样的空洞里插占位行（相邻周期开始相距
/// > `missingCycleGapThreshold`）。按「开始 ≤ 时刻的最后一个**周期**」归属时，没戴那晚之后那天的时刻会挂到拉长的前一周期上，
/// 套用前一晚的标签与急性判定；按「开始 ≤ 时刻的最后一**行**」归属，它落在占位行上，与引擎看到的那一天是同一行。
///
/// 规则与 `FeatureRowBuilder.rows` 逐项相同：同一阈值（36 h）、同一名义间隔（24 h，从前一真实周期的开始逐次累加，Date 逐位相同）、
/// 同一占位行号口径（`missingCycleID`：占位开始在前一真实周期时区下的本地日历日）、占位行沿用前一真实周期的时区；周期按
/// (开始, 周期号) 排序（`sortedByStart`）。只看时刻前后两个真实周期，所以与库里更早的周期无关。
///
/// 库里最后一个周期之后（今晚的周期还没来）的时刻：建行还没插占位（占位只插在两个真实周期之间），这里先认**以后一定会插**的那些——
/// 下一个周期的开始晚于该时刻，所以该时刻离当前行开始已满 36 h 时，当前行 + 24 h 一定会成为占位行；不满 36 h 的那一段
/// 拿不准（今晚早点入睡就不插），按当前行。
public struct FeatureRowLocator: Sendable {
    /// 按 (开始, 周期号) 升序。
    private let cycles: [CycleRecord]

    public init(cycles: [CycleRecord]) {
        self.cycles = FeatureRowBuilder.sortedByStart(cycles)
    }

    /// `date` 所在的行：行开始 ≤ `date` 的最后一行（真实周期或占位行，见类型注释）。早于第一个周期为 nil；锚定这一行的真实周期
    /// （开始 ≤ `date` 的最后一个周期）早于 `date − anchoredWithin` 时也为 nil（调用方的防御上限：周期表缺了一大段）。
    public func row(containing date: Date, anchoredWithin lookback: TimeInterval = .infinity) -> FeatureRowSlot? {
        guard let index = lastIndex(startingAtOrBefore: date) else { return nil }
        let previous = cycles[index]
        guard date.timeIntervalSince(previous.start) <= lookback else { return nil }
        let next = index + 1 < cycles.count ? cycles[index + 1] : nil
        var cursor = previous.start
        var placeholders = 0
        while true {
            let candidate = cursor.addingTimeInterval(FeatureRowBuilder.nominalCycleLength)
            guard candidate <= date else { break }
            // 建行插下一条占位 ⇔ 下一个真实周期离当前行开始 > 36 h。下一个周期还没来时它的开始晚于 date：
            // date 离当前行开始满 36 h 就一定插（类型注释最后一段）。
            let inserted = next.map { $0.start.timeIntervalSince(cursor) > FeatureRowBuilder.missingCycleGapThreshold }
                ?? (date.timeIntervalSince(cursor) >= FeatureRowBuilder.missingCycleGapThreshold)
            guard inserted else { break }
            cursor = candidate
            placeholders += 1
        }
        guard placeholders > 0 else { return Self.slot(previous) }
        return Self.placeholder(at: cursor, timezoneOffset: previous.timezoneOffset)
    }

    /// `slot` 的下一行：下一个真实周期离 `slot` 开始 ≤ 36 h 时是它，否则是 `slot` 开始 + 24 h 的占位行（时区沿用 `slot` 的）；
    /// `slot` 之后库里还没有真实周期（引擎还没有这一行）、或 `slot` 是库里没有的真实周期时为 nil。
    public func row(after slot: FeatureRowSlot) -> FeatureRowSlot? {
        let nextIndex: Int
        if slot.isPlaceholder {
            guard let index = firstIndex(startingAfter: slot.start) else { return nil }
            nextIndex = index
        } else {
            guard let index = cycles.firstIndex(where: { $0.cycleID == slot.cycleID }), index + 1 < cycles.count else { return nil }
            nextIndex = index + 1
        }
        let next = cycles[nextIndex]
        guard next.start.timeIntervalSince(slot.start) > FeatureRowBuilder.missingCycleGapThreshold else { return Self.slot(next) }
        return Self.placeholder(
            at: slot.start.addingTimeInterval(FeatureRowBuilder.nominalCycleLength), timezoneOffset: slot.timezoneOffset
        )
    }

    /// The cycle IDs of every row from the one containing `date` (from the first cycle when `date` is earlier) on: the real
    /// cycles and the placeholder rows `FeatureRowBuilder.rows` inserts between them, under which the engine records their
    /// `engineRun` events (29 October 2026). Readers of one window's events ask by these
    /// (`VitalsStore.events(kind:cycleIDs:recordedSince:)`); for the row containing `date`, `cycles` must hold the last
    /// cycle that starts before it.
    public func rowCycleIDs(from date: Date) -> Set<String> {
        guard let first = cycles.first else { return [] }
        var ids: Set<String> = []
        var visited: Set<SlotKey> = []
        var slot: FeatureRowSlot? = row(containing: date) ?? Self.slot(first)
        // `visited` only guards against a cycle ID listed twice (`row(after:)` finds the first); rows never repeat otherwise.
        while let current = slot, visited.insert(SlotKey(cycleID: current.cycleID.rawValue, start: current.start)).inserted {
            ids.insert(current.cycleID.rawValue)
            slot = row(after: current)
        }
        return ids
    }

    // MARK: - 私有

    private struct SlotKey: Hashable {
        let cycleID: String
        let start: Date
    }

    private static func slot(_ cycle: CycleRecord) -> FeatureRowSlot {
        FeatureRowSlot(cycleID: cycle.cycleID, start: cycle.start, timezoneOffset: cycle.timezoneOffset, isPlaceholder: false)
    }

    private static func placeholder(at start: Date, timezoneOffset: TimeInterval) -> FeatureRowSlot {
        FeatureRowSlot(
            cycleID: FeatureRowBuilder.missingCycleID(at: start, timezoneOffset: timezoneOffset),
            start: start, timezoneOffset: timezoneOffset, isPlaceholder: true
        )
    }

    /// 开始 ≤ `date` 的最后一个周期的下标（二分）；没有为 nil。
    private func lastIndex(startingAtOrBefore date: Date) -> Int? {
        let insertion = firstIndex(startingAfter: date) ?? cycles.count
        return insertion > 0 ? insertion - 1 : nil
    }

    /// 开始 > `date` 的第一个周期的下标（二分）；没有为 nil。
    private func firstIndex(startingAfter date: Date) -> Int? {
        var low = 0
        var high = cycles.count
        while low < high {
            let middle = (low + high) / 2
            if cycles[middle].start <= date {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low < cycles.count ? low : nil
    }
}
