import Foundation
import Storage
import VitalsCore

/// 导入的 WHOOP journal 标签对齐到库里的周期（规格 11.7「按 cycle 起止时间与 API 的 cycle.id 对齐」）。纯函数。实验的调节项、行为关联（T25）、
/// 准备度解释（T20）与「有点不对劲」的日常原因（T21）共用这一个对齐：结算在 Ingestion 里算，所以放在这里。
///
/// 每条标签配 `cycles` 里起点离它的 `cycleStart` 最近的周期，相差超过容差的丢掉（库里没有那个周期）；等距取起点较早的（确定性）。
/// 同一周期同一问有多条（问题改版前后各一条）时任一为「是」即是。WHOOP 的周期从入睡起，答案挂在喝的那一天的周期上。
public enum JournalAlignment {

    /// 标签起点与周期起点的容差（`AppCoreConstants.ExperimentData.journalCycleMatchTolerance` 取的就是它）：CSV 到秒、API 到毫秒，
    /// 事后编辑入睡时刻也会让两边差几分钟；周期之间相隔一整夜到一天，1 小时内不会有第二个周期。
    public static let cycleMatchTolerance: TimeInterval = 3_600

    /// 五问之一的答案，按周期（cycleID → 是否答「是」）；配不到答案的周期不在字典里。
    public static func answers(
        _ question: JournalQuestion, tags: [ExportEnvelope.JournalTag], cycles: [CycleRecord],
        tolerance: TimeInterval = cycleMatchTolerance
    ) -> [String: Bool] {
        let starts = sortedStarts(cycles)
        guard !starts.isEmpty else { return [:] }
        var answers: [String: Bool] = [:]
        for tag in tags where JournalQuestion.classify(tag.question) == question {
            guard let cycle = nearestCycle(to: tag.cycleStart, in: starts, tolerance: tolerance) else { continue }
            answers[cycle] = (answers[cycle] ?? false) || tag.answeredYes
        }
        return answers
    }

    /// `starts`（按 (起点, id) 升序）里起点离 `date` 最近、且相差不超过 `tolerance` 的周期 id；等距取较早的。二分找插入点，
    /// 只比它两边的两个。
    static func nearestCycle(to date: Date, in starts: [(start: Date, id: String)], tolerance: TimeInterval) -> String? {
        var low = 0
        var high = starts.count
        while low < high {
            let middle = (low + high) / 2
            if starts[middle].start < date {
                low = middle + 1
            } else {
                high = middle
            }
        }
        // low = 第一个起点 ≥ date 的下标；候选是它与它前一个。
        var best: (distance: TimeInterval, id: String)?
        for index in [low - 1, low] where index >= 0 && index < starts.count {
            let distance = abs(starts[index].start.timeIntervalSince(date))
            guard distance <= tolerance else { continue }
            if let current = best, current.distance <= distance { continue }
            best = (distance, starts[index].id)
        }
        return best?.id
    }

    /// 周期按 (起点, id) 升序的 (起点, id) 表。
    static func sortedStarts(_ cycles: [CycleRecord]) -> [(start: Date, id: String)] {
        cycles
            .map { (start: $0.start, id: $0.cycleID.rawValue) }
            .sorted { ($0.start, $0.id) < ($1.start, $1.id) }
    }
}
