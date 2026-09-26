import Foundation

/// Apple Watch 的睡眠分期样本 → 睡眠段 → 每个夜锚点日的主睡眠与小睡（阶段 7 车道 I，裁定 R-P7-I11）。纯函数、确定性。
///
/// - **分段**：四种 asleep* 样本按开始时刻排序，与当前段末尾的间隙 ≤ `maximumGap` 就并进当前段，否则另起一段；
///   段内 awake 只计入 `awakeTime`，不延长段（手表只在两段睡眠之间写 awake）；inBed 不用（watchOS 11 起手表不写）。
/// - **主睡眠**：按夜锚点日（入睡 − 12 h 的当地日）分组，每组里睡着最久、且 ≥ `minimumMainSleep` 的段；并列取开始更早的。
///   没有这样的段 = 这一夜没有（没戴、充电），不出主睡眠（R-P7-I2：没戴的夜按缺失）。
/// - **小睡**：不是主睡眠、睡着 ≥ `minimumNap` 的段，归到开始时刻在它之前的最近一个主睡眠（即它所在的周期）；
///   在第一个主睡眠之前的小睡没有周期可归，丢弃。
public enum SleepSessionBuilder {

    /// 并段的最大间隙。裁定值，规格未给：手表把夜里醒来记成两段 asleep 之间的 awake，或在 asleep 之间留空；
    /// 90 分钟 ≈ 一个睡眠周期，短于它的清醒仍属同一夜（裁定 R-P7-I11，校准清单第 77 条）。
    public static let maximumGap: TimeInterval = 90 * 60
    /// 主睡眠的最短睡着时长。裁定值：与 Apple 腕温约 4 小时睡眠的门同量级，更短的夜夜间生理量本来就不稳（R-P7-I11）。
    public static let minimumMainSleep: TimeInterval = 3 * 3600
    /// 小睡的最短睡着时长：watchOS 11 起手表只记 ≥ 1 小时的非计划睡眠（2026-09-26 外部调研）。
    public static let minimumNap: TimeInterval = 3600
    /// 夜锚点：入睡时刻往前推 12 小时再取当地日（`FeatureRow.nightAnchorInstant` 同一约定）。
    public static let anchorShift: TimeInterval = 12 * 3600

    /// 样本 → 睡眠段，按开始时刻升序。零长或倒置的样本丢弃。
    public static func sessions(from samples: [SleepStageSample]) -> [SleepSession] {
        let asleep = samples
            .filter { $0.stage.isAsleep && $0.hasPositiveDuration }
            .sorted { ($0.start, $0.end, $0.stage.rawValue) < ($1.start, $1.end, $1.stage.rawValue) }
        let awake = samples.filter { $0.stage == .awake && $0.hasPositiveDuration }

        var blocks: [[SleepStageSample]] = []
        var blockEnd = Date.distantPast
        for sample in asleep {
            if let last = blocks.indices.last, sample.start.timeIntervalSince(blockEnd) <= maximumGap {
                blocks[last].append(sample)
                blockEnd = max(blockEnd, sample.end)
            } else {
                blocks.append([sample])
                blockEnd = sample.end
            }
        }
        return blocks.map { session(from: $0, awake: awake) }
    }

    /// 睡眠段 → 每个夜锚点日一条主睡眠（带小睡），按主睡眠开始时刻升序。
    public static func nights(from sessions: [SleepSession]) -> [NightSessions] {
        let candidates = sessions.filter { $0.asleepTime >= minimumMainSleep }
        let byAnchor = Dictionary(grouping: candidates, by: \.anchorDay)
        let mains = byAnchor.keys.sorted().compactMap { day in
            byAnchor[day]?.min { lhs, rhs in
                (-lhs.asleepTime, lhs.start) < (-rhs.asleepTime, rhs.start)
            }
        }.sorted { $0.start < $1.start }

        let mainStarts = Set(mains.map(\.start))
        let naps = sessions
            .filter { !mainStarts.contains($0.start) && $0.asleepTime >= minimumNap }
            .sorted { $0.start < $1.start }

        return mains.enumerated().map { index, main in
            let nextStart = index + 1 < mains.count ? mains[index + 1].start : Date.distantFuture
            let attached = naps.filter { $0.start > main.start && $0.start < nextStart }
            return NightSessions(anchorDay: main.anchorDay, main: main, naps: attached)
        }
    }

    /// 夜锚点日：`start − 12 h` 在 `offset` 下的当地日，`yyyy-MM-dd`。
    public static func anchorDay(start: Date, offset: TimeInterval) -> String {
        let calendar = Calendar.deterministic(offset: offset)
        let parts = calendar.dateComponents([.year, .month, .day], from: start.addingTimeInterval(-anchorShift))
        return padded(parts.year ?? 0, width: 4) + "-" + padded(parts.month ?? 0, width: 2) + "-" + padded(parts.day ?? 0, width: 2)
    }

    // MARK: - 内部

    private static func session(from block: [SleepStageSample], awake: [SleepStageSample]) -> SleepSession {
        // block 非空（sessions 只在 append 之后产生 block）。
        let start = block.map(\.start).min() ?? Date.distantPast
        let end = block.map(\.end).max() ?? start
        let offset = block.first?.timezoneOffset ?? 0
        let staged = block.contains { $0.stage.isStaged }
        let inside = awake.compactMap { sample -> DateInterval? in
            let clippedStart = max(sample.start, start)
            let clippedEnd = min(sample.end, end)
            return clippedEnd > clippedStart ? DateInterval(start: clippedStart, end: clippedEnd) : nil
        }
        return SleepSession(
            start: start, end: end, timezoneOffset: offset,
            asleepTime: unionLength(block.map { DateInterval(start: $0.start, end: $0.end) }),
            remTime: staged ? unionLength(intervals(block, .asleepREM)) : nil,
            deepTime: staged ? unionLength(intervals(block, .asleepDeep)) : nil,
            awakeTime: unionLength(inside),
            anchorDay: anchorDay(start: start, offset: offset)
        )
    }

    private static func intervals(_ samples: [SleepStageSample], _ stage: SleepStageSample.Stage) -> [DateInterval] {
        samples.filter { $0.stage == stage }.map { DateInterval(start: $0.start, end: $0.end) }
    }

    /// 区间并集的总长（秒）：按开始排序后合并重叠 / 相接的区间再求和。
    static func unionLength(_ intervals: [DateInterval]) -> TimeInterval {
        let sorted = intervals.sorted { ($0.start, $0.end) < ($1.start, $1.end) }
        var total: TimeInterval = 0
        var current: (start: Date, end: Date)?
        for interval in sorted {
            if let open = current, interval.start <= open.end {
                current = (open.start, max(open.end, interval.end))
            } else {
                if let open = current { total += open.end.timeIntervalSince(open.start) }
                current = (interval.start, interval.end)
            }
        }
        if let open = current { total += open.end.timeIntervalSince(open.start) }
        return total
    }

    private static func padded(_ value: Int, width: Int) -> String {
        let digits = String(value)
        return digits.count >= width ? digits : String(repeating: "0", count: width - digits.count) + digits
    }
}
