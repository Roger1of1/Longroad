import Foundation
import VitalsCore

/// `DayBoundary.mainSleep(for:recovery:in:)` 的批量版：对同一批睡眠建一次索引，之后每个周期 O(log S) 配对。
///
/// `DayBoundary.mainSleep` 每次线性扫全部睡眠；引擎一次运行要配 C 个周期、而且建行、配对不一致检查、标签序列器
/// 各配一遍——两年数据（C ≈ 730、S ≈ 1000 含小睡）约 3M 次比较。这里把睡眠只整理一次，三处共用。
///
/// **与逐周期调 `DayBoundary.mainSleep` 逐项相等**（`MainSleepIndexTests` 的性质测试钉住），规则一条不改：
/// 1. 有 recovery 且它的 `sleepID` 在候选里 → 数组里**第一条**同号睡眠（原实现是 `first(where:)`，小睡也算）。
/// 2. 否则：非小睡、|sleep.start − cycle.start| ≤ `DayBoundary.onsetTolerance` 之中按 (距离, sleepID) 取最小；
///    两者都相同的完全并列取原数组里先出现的那条（原实现 `min(by:)` 只在严格小于时替换）。
///
/// 实现：规则 1 查 `[SleepID: SleepRecord]`（重复号保留先出现的）；规则 2 在按 (start, 原下标) 排好的非小睡数组上
/// 二分到 `cycle.start − 容差 − 1 s`，向后扫到 `cycle.start + 容差 + 1 s`，窗内每条仍用原谓词
/// `abs(sleep.start.timeIntervalSince(cycle.start)) <= onsetTolerance` 复核——多留的 1 秒只是为了让浮点边界上的
/// 取舍完全交给原谓词。`start` 非有限的睡眠原谓词永远不成立，建索引时直接略去。
public struct MainSleepIndex: Sendable {
    /// 规则 1：按 sleepID 找第一条（含小睡）。
    private let firstBySleepID: [SleepID: SleepRecord]
    /// 规则 2 的候选：非小睡、`start` 有限，按 (start, 原下标) 升序。
    private let candidates: [Candidate]

    private struct Candidate: Sendable {
        let sleep: SleepRecord
        /// 在构造时传入的 `sleeps` 里的下标——完全并列时按它取先出现的。
        let position: Int
    }

    /// 二分窗口两侧多留的余量，秒。只决定扫哪些候选，取舍仍由原谓词定。
    private static let windowSlack: TimeInterval = 1

    public init(sleeps: [SleepRecord]) {
        var bySleepID: [SleepID: SleepRecord] = [:]
        bySleepID.reserveCapacity(sleeps.count)
        var candidates: [Candidate] = []
        candidates.reserveCapacity(sleeps.count)
        for (position, sleep) in sleeps.enumerated() {
            if bySleepID[sleep.sleepID] == nil { bySleepID[sleep.sleepID] = sleep }
            if !sleep.isNap && sleep.start.timeIntervalSinceReferenceDate.isFinite {
                candidates.append(Candidate(sleep: sleep, position: position))
            }
        }
        candidates.sort { ($0.sleep.start, $0.position) < ($1.sleep.start, $1.position) }
        self.firstBySleepID = bySleepID
        self.candidates = candidates
    }

    /// 该周期的主睡眠，与 `DayBoundary.mainSleep(for: cycle, recovery: recovery, in: sleeps)` 相同。
    public func mainSleep(for cycle: CycleRecord, recovery: RecoveryRecord?) -> SleepRecord? {
        if let recovery, let paired = firstBySleepID[recovery.sleepID] {
            return paired
        }
        let tolerance = DayBoundary.onsetTolerance
        let lowerBound = cycle.start.addingTimeInterval(-(tolerance + Self.windowSlack))
        let upperBound = cycle.start.addingTimeInterval(tolerance + Self.windowSlack)

        var best: (distance: TimeInterval, sleepID: String, position: Int, sleep: SleepRecord)?
        var index = firstIndex(notBefore: lowerBound)
        while index < candidates.count, candidates[index].sleep.start <= upperBound {
            let candidate = candidates[index]
            index += 1
            let distance = abs(candidate.sleep.start.timeIntervalSince(cycle.start))
            guard distance <= tolerance else { continue }
            let key = (distance, candidate.sleep.sleepID.rawValue, candidate.position)
            if let current = best, !(key < (current.distance, current.sleepID, current.position)) { continue }
            best = (distance, candidate.sleep.sleepID.rawValue, candidate.position, candidate.sleep)
        }
        return best?.sleep
    }

    /// `candidates` 里第一条 `start >= date` 的下标；都早于它时是 `candidates.count`。
    private func firstIndex(notBefore date: Date) -> Int {
        var low = 0
        var high = candidates.count
        while low < high {
            let middle = (low + high) / 2
            if candidates[middle].sleep.start < date {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}
