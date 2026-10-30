import Foundation

/// LP4 Step B freshness check (LP4 design §4.3, "Freshness check"): how long does an explicit energy answer stay true? Descriptive
/// only — nothing is fitted and nothing in the app changes; Roger revisits LP4-D2 (validity) and LP4-D3 (fade) with this table
/// before Step C. Pure and deterministic; independent of input order.
///
/// Rules, fixed here (30 October 2026) before any stored answer is read:
///
/// 1. **Answers**: the explicit energy answers (`CurrentEnergyReport`) with a value the LP4-D5 mapping covers. They are grouped by
///    scene day (`SceneHorizon`, local 04:00 with the given calendar); within a day they are sorted by (`observedAt`, `recordID`) and
///    corrections are merged as in the policy (LP4-D15: an answer followed by a newer one at most 5 minutes later is dropped).
/// 2. **Pairs**: consecutive answers of the same scene day with no recorded sleep episode (main sleep or nap) overlapping the time
///    between them. The pair's age is the later answer's `observedAt` minus the earlier one's.
/// 3. **Bands**: LP6's three bands of the answer, 1–2 low, 3 mid, 4–5 high (ordinal 0, 1, 2).
/// 4. **Rules compared**: `hold` (LP4-D3 default: the earlier answer's band, unchanged) and `fadeAfter90Minutes` (when the pair's age
///    is over 90 minutes, the earlier band moved one step toward mid). Each rule predicts the later answer's band.
/// 5. **Age buckets**: (0, 90 min], (90 min, 3 h], (3 h, 6 h]. Pairs older than 6 h are counted (`pairsBeyond6Hours`) but not tabled.
///    Per bucket and rule: the pair count, the exact-match rate and the mean absolute band error (nil without pairs).
/// 6. **Coverage**: for validity windows of 90 minutes, 3 hours and "until the next sleep", the share of waking time spirit would show
///    a reported band. Each answer is shown from its `observedAt` until the earliest of: + validity, the next answer, the next sleep
///    start, the end of its scene day; time inside recorded sleep is not counted. Waking time is the length of every scene day from the
///    first answer's to the last answer's, including days without answers, minus recorded sleep (a day without sleep records counts
///    whole). This mirrors the policy's display rule, which also stops at the next answer, sleep and 04:00.
/// 7. **Readable**: at least `readableMinimumPairs` (20) tabled pairs. Below it, the defaults stand and only the counts are recorded.
public enum CurrentEnergyFreshness {

    /// Rule 7: tabled pairs needed before the table is read as evidence.
    public static let readableMinimumPairs = 20
    /// Rule 4: the fade starts after this age.
    public static let fadeAfter: TimeInterval = 90 * 60

    public enum AgeBucket: String, Sendable, CaseIterable {
        case upTo90Minutes
        case upTo3Hours
        case upTo6Hours

        /// Rule 5's upper bound (inclusive); the lower bound is the previous bucket's (exclusive), 0 for the first.
        public var upperBound: TimeInterval {
            switch self {
            case .upTo90Minutes: 90 * 60
            case .upTo3Hours: 3 * 3_600
            case .upTo6Hours: 6 * 3_600
            }
        }

        static func of(age: TimeInterval) -> AgeBucket? {
            guard age > 0 else { return nil }
            return allCases.first { age <= $0.upperBound }
        }
    }

    public enum Rule: String, Sendable, CaseIterable {
        case hold
        case fadeAfter90Minutes
    }

    /// One bucket × rule cell.
    public struct Cell: Sendable, Equatable {
        public let pairs: Int
        public let exactMatches: Int
        /// Σ |predicted band − later band| over the pairs.
        public let absoluteErrorSum: Int

        public var exactMatchRate: Double? { pairs == 0 ? nil : Double(exactMatches) / Double(pairs) }
        public var meanAbsoluteError: Double? { pairs == 0 ? nil : Double(absoluteErrorSum) / Double(pairs) }
    }

    public struct Row: Sendable, Equatable {
        public let bucket: AgeBucket
        public let hold: Cell
        public let fade: Cell
    }

    public enum CoverageWindow: String, Sendable, CaseIterable {
        case ninetyMinutes
        case threeHours
        case untilNextSleep

        /// nil = no validity limit (only the next answer, the next sleep and the scene day's end stop it).
        public var validity: TimeInterval? {
            switch self {
            case .ninetyMinutes: 90 * 60
            case .threeHours: 3 * 3_600
            case .untilNextSleep: nil
            }
        }
    }

    public struct Coverage: Sendable, Equatable {
        public let window: CoverageWindow
        public let shownSeconds: TimeInterval
        public let wakingSeconds: TimeInterval
        public var share: Double? { wakingSeconds > 0 ? shownSeconds / wakingSeconds : nil }
    }

    public struct Report: Sendable, Equatable {
        /// Usable answers after corrections were merged (rule 1).
        public let answers: Int
        /// Answers dropped as corrections.
        public let corrections: Int
        /// Scene days from the first answer's to the last answer's (rule 6), and how many of them have an answer.
        public let sceneDays: Int
        public let daysWithAnswers: Int
        /// All same-day pairs without sleep between them (rule 2), and those older than 6 hours (not tabled).
        public let pairs: Int
        public let pairsBeyond6Hours: Int
        public let rows: [Row]
        public let coverage: [Coverage]

        /// Rule 7.
        public var isReadable: Bool { pairs - pairsBeyond6Hours >= CurrentEnergyFreshness.readableMinimumPairs }
    }

    // MARK: - Report

    public static func report(answers: [CurrentEnergyReport], sleeps: [SleepEpisode], calendar: Calendar) -> Report {
        let usable = answers.filter { $0.band != nil }.sorted(by: CurrentEnergyReport.isEarlier)
        let sleepIntervals = merged(sleeps)
        // Rule 1: group by scene day (keyed by the day's start), corrections merged inside each day.
        var byDay: [Date: [CurrentEnergyReport]] = [:]
        for answer in usable {
            byDay[SceneHorizon.dayStart(containing: answer.observedAt, calendar: calendar), default: []].append(answer)
        }
        let days = byDay.keys.sorted()
        let kept = Dictionary(uniqueKeysWithValues: days.map { ($0, CurrentEnergyPolicy.withoutCorrections(byDay[$0] ?? [])) })
        let keptCount = kept.values.reduce(0) { $0 + $1.count }

        // Rules 2–5.
        var cells: [AgeBucket: (hold: Cell, fade: Cell)] = [:]
        var pairCount = 0
        var beyond = 0
        for day in days {
            let list = kept[day] ?? []
            for (earlier, later) in zip(list, list.dropFirst()) {
                guard !sleepIntervals.contains(where: { $0.start < later.observedAt && $0.end > earlier.observedAt }) else { continue }
                pairCount += 1
                let age = later.observedAt.timeIntervalSince(earlier.observedAt)
                guard let bucket = AgeBucket.of(age: age) else {
                    beyond += age > 0 ? 1 : 0
                    continue
                }
                let from = threeBand(earlier.value)
                let to = threeBand(later.value)
                let faded = age > fadeAfter ? from + (1 - from).signum() : from
                let current = cells[bucket] ?? (Cell(pairs: 0, exactMatches: 0, absoluteErrorSum: 0), Cell(pairs: 0, exactMatches: 0, absoluteErrorSum: 0))
                cells[bucket] = (adding(current.hold, predicted: from, actual: to), adding(current.fade, predicted: faded, actual: to))
            }
        }
        let empty = Cell(pairs: 0, exactMatches: 0, absoluteErrorSum: 0)
        let rows = AgeBucket.allCases.map { bucket in
            Row(bucket: bucket, hold: cells[bucket]?.hold ?? empty, fade: cells[bucket]?.fade ?? empty)
        }

        // Rule 6.
        var sceneDays: [(start: Date, end: Date)] = []
        if let first = days.first, let last = days.last {
            var start = first
            while start <= last {
                let end = SceneHorizon.after(start, calendar: calendar)
                sceneDays.append((start, end))
                start = end
            }
        }
        let waking = sceneDays.reduce(0.0) { total, day in
            total + (day.end.timeIntervalSince(day.start) - overlap(day.start, day.end, with: sleepIntervals))
        }
        let coverage = CoverageWindow.allCases.map { window in
            var shown: TimeInterval = 0
            for day in days {
                let list = kept[day] ?? []
                let dayEnd = SceneHorizon.after(day, calendar: calendar)
                for (index, answer) in list.enumerated() {
                    var end = dayEnd
                    if let validity = window.validity { end = Swift.min(end, answer.observedAt.addingTimeInterval(validity)) }
                    if index + 1 < list.count { end = Swift.min(end, list[index + 1].observedAt) }
                    if let sleep = sleepIntervals.first(where: { $0.start > answer.observedAt }), sleep.start < end { end = sleep.start }
                    guard end > answer.observedAt else { continue }
                    shown += end.timeIntervalSince(answer.observedAt) - overlap(answer.observedAt, end, with: sleepIntervals)
                }
            }
            return Coverage(window: window, shownSeconds: shown, wakingSeconds: waking)
        }

        return Report(
            answers: keptCount, corrections: usable.count - keptCount, sceneDays: sceneDays.count, daysWithAnswers: days.count,
            pairs: pairCount, pairsBeyond6Hours: beyond, rows: rows, coverage: coverage
        )
    }

    // MARK: - Helpers

    /// Rule 3: 1–2 → 0, 3 → 1, 4–5 → 2.
    static func threeBand(_ value: Int) -> Int {
        value <= 2 ? 0 : (value == 3 ? 1 : 2)
    }

    private static func adding(_ cell: Cell, predicted: Int, actual: Int) -> Cell {
        Cell(
            pairs: cell.pairs + 1,
            exactMatches: cell.exactMatches + (predicted == actual ? 1 : 0),
            absoluteErrorSum: cell.absoluteErrorSum + abs(predicted - actual)
        )
    }

    /// Sleep episodes as sorted, disjoint intervals (zero-length and inverted ones dropped; overlapping or touching ones merged).
    static func merged(_ sleeps: [SleepEpisode]) -> [SleepEpisode] {
        let sorted = sleeps.filter { $0.end > $0.start }.sorted { ($0.start, $0.end) < ($1.start, $1.end) }
        var result: [SleepEpisode] = []
        for sleep in sorted {
            if let last = result.last, sleep.start <= last.end {
                result[result.count - 1] = SleepEpisode(start: last.start, end: Swift.max(last.end, sleep.end))
            } else {
                result.append(sleep)
            }
        }
        return result
    }

    /// Seconds of `[start, end)` inside the disjoint `intervals`.
    static func overlap(_ start: Date, _ end: Date, with intervals: [SleepEpisode]) -> TimeInterval {
        intervals.reduce(0) { total, interval in
            let lower = Swift.max(start, interval.start)
            let upper = Swift.min(end, interval.end)
            return upper > lower ? total + upper.timeIntervalSince(lower) : total
        }
    }
}
