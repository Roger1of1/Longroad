import Foundation
import SceneEngine
import Storage
import VitalsCore

/// 把结算行、睡眠记录与 HealthKit 读数拼成 SceneEngine 的输入（规格 10.1 / 10.3 / 10.6）。纯函数，时刻由调用方传入。
public enum SceneInputsBuilder {

    // MARK: - 事实位

    /// 结算 → `SettlementFacts`。`isScored` = 非临时结算（结算行只在 SCORED 或过截止转临时时写入，Task 11）；
    /// `isTravel` = 标签含 TRAVEL；`ageHalfWidth` = Δ 区间半宽（`baselineAgeLower/Upper` 是 Δ 的区间，Task 11）。
    /// 非 `.current` 的新鲜度改写事实位：未 SCORED（→ 坡面虚线、Steady），必要时无睡眠记录（→ 天空空白、睡眠项按睡够）。
    public static func facts(settlement: DailySettlementSnapshot, freshness: SettlementFreshness) -> SettlementFacts {
        let isScored: Bool
        let isProvisional: Bool
        let hasSleepRecord: Bool
        switch freshness {
        case .current:
            isScored = !settlement.isProvisional
            isProvisional = settlement.isProvisional
            hasSleepRecord = settlement.hasSleepRecord
        case .pendingNewerCycle(let hasSleep):
            isScored = false
            isProvisional = true
            hasSleepRecord = hasSleep
        case .stale:
            isScored = false
            isProvisional = true
            hasSleepRecord = false
        }
        return SettlementFacts(
            statusTier: StatusTier(rawValue: settlement.statusTier),
            isProvisional: isProvisional,
            isScored: isScored,
            hasSleepRecord: hasSleepRecord,
            watchWornYesterday: settlement.watchWornYesterday,
            isAgeCalibrating: settlement.ageIsCalibrating,
            ageDisplayDelta: settlement.ageDisplayDelta,
            ageHalfWidth: max(0, (settlement.baselineAgeUpper - settlement.baselineAgeLower) / 2),
            ageLine: settlement.ageLine,
            isTravel: settlement.contextLabels.contains(ContextLabel.travel.rawValue)
        )
    }

    /// 新鲜度判定：`latestCycle` 是库里 `start` 最新的周期（nil = 库里没周期）；比结算的周期新 → 今晨待打分；
    /// 结算距 `now` 超过 36 h → 陈旧。两者都成立时陈旧优先（更保守）。
    public static func freshness(
        settlement: DailySettlementSnapshot, latestCycle: CycleRecord?, sleeps: [SleepRecord], now: Date
    ) -> SettlementFreshness {
        if now.timeIntervalSince(settlement.settledAt) > AppCoreConstants.Scene.settlementStaleAfter {
            return .stale
        }
        if let latestCycle, latestCycle.cycleID.rawValue != settlement.cycleID,
           latestCycle.start > (sleeps.first { $0.sleepID.rawValue == settlement.sleepID }?.start ?? .distantPast) {
            let hasSleep = sleeps.contains { !$0.isNap && $0.start >= latestCycle.start.addingTimeInterval(-DayBoundary.onsetTolerance) && $0.end <= now }
            return .pendingNewerCycle(hasSleepRecord: hasSleep)
        }
        return .current
    }

    /// 结算行里的阶梯 JSON（Task 11 用标准 `JSONEncoder()` 写入）。
    public static func ladder(settlement: DailySettlementSnapshot) throws -> MicrolifeLadder {
        do {
            return try JSONDecoder().decode(MicrolifeLadder.self, from: settlement.ladderPayload)
        } catch {
            throw AppCoreError.ladderUndecodable
        }
    }

    // MARK: - 预报输入

    /// `ForecastInputs`（规格 10.3）。`episodes` = 全部传入睡眠段（含小睡，引擎自己排序裁剪）；
    /// `wakeTime` = 主睡眠 end，缺失时用当天首个心率样本时刻并置 `usesSteadyStateStart`；两者都缺 → nil。
    public static func forecastInputs(
        sleeps: [SleepRecord], mainSleep: SleepRecord?, firstHeartRateAt: Date?,
        habitualWakeSecondsOfDay: TimeInterval, lastWorkoutEnd: Date?, timezoneOffset: TimeInterval
    ) -> ForecastInputs? {
        guard let wake = mainSleep?.end ?? firstHeartRateAt else { return nil }
        return ForecastInputs(
            episodes: sleeps.map { SleepEpisode(start: $0.start, end: $0.end) },
            wakeTime: wake,
            habitualWakeSecondsOfDay: habitualWakeSecondsOfDay,
            lastWorkoutEnd: lastWorkoutEnd,
            timezoneOffset: timezoneOffset,
            usesSteadyStateStart: mainSleep == nil
        )
    }

    // MARK: - 习惯起床 / 入睡（28 日中位）

    /// 习惯起床 = 近 `habitualMedianDays` 内非小睡睡眠 `end` 的当地钟点中位数（自当地 00:00 起的秒数）；没有记录 → nil。
    public static func habitualWakeSecondsOfDay(sleeps: [SleepRecord], now: Date, calendar: Calendar) -> TimeInterval? {
        let ends = recentMainSleeps(sleeps, now: now, calendar: calendar).map { secondsOfDay($0.end, calendar: calendar) }
        return median(ends)
    }

    /// 习惯入睡 = 近 28 日非小睡睡眠 `start` 的当地钟点中位数；12:00 之前的入睡按次日（+24 h）计再取中位、最后归回 [0, 24 h)
    ///（`AppCoreConstants.Scene.bedtimeWrapHour` 的圆周处理）。没有记录 → nil。
    public static func habitualBedtimeSecondsOfDay(sleeps: [SleepRecord], now: Date, calendar: Calendar) -> TimeInterval? {
        let wrap = TimeInterval(AppCoreConstants.Scene.bedtimeWrapHour) * 3_600
        let starts = recentMainSleeps(sleeps, now: now, calendar: calendar).map { sleep -> TimeInterval in
            let seconds = secondsOfDay(sleep.start, calendar: calendar)
            return seconds < wrap ? seconds + 86_400 : seconds
        }
        guard let value = median(starts) else { return nil }
        return value.truncatingRemainder(dividingBy: 86_400)
    }

    /// 今日（`now` 所在当地日）的习惯入睡时刻：钟点 < 12:00 视为次日凌晨。已过（now ≥ 它）也照给，调用方据此判「已过入睡前 30 分钟」。
    public static func habitualBedtime(secondsOfDay: TimeInterval, now: Date, calendar: Calendar) -> Date {
        let dayStart = calendar.startOfDay(for: now)
        let wrap = TimeInterval(AppCoreConstants.Scene.bedtimeWrapHour) * 3_600
        let offset = secondsOfDay < wrap ? secondsOfDay + 86_400 : secondsOfDay
        return dayStart.addingTimeInterval(offset)
    }

    /// 当地 20:00 晚间条目时刻（规格 10.6「20:00 晚间动作条目」）。
    public static func eveningEntry(on now: Date, calendar: Calendar) -> Date {
        calendar.startOfDay(for: now).addingTimeInterval(TimeInterval(SceneConstants.Scene.eveningEntryHour) * 3_600)
    }

    // MARK: - 日内桶的派生量

    /// stepsNow = Σ 桶步数；没有任何步数样本 → nil（HealthKit 读不到 / 无手表来源）。
    public static func stepsNow(buckets: [ActivityBucket]) -> Double? {
        let values = buckets.compactMap(\.steps)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +)
    }

    /// rate₁₂₀ = 最近 120 分钟（桶起点 ≥ now − 120 min）的步数 ÷ 120（步/分）；窗内没有步数样本 → nil。
    public static func stepRatePerMinute120(buckets: [ActivityBucket], now: Date) -> Double? {
        let windowStart = now.addingTimeInterval(-AppCoreConstants.Intraday.rateWindow)
        let values = buckets.filter { $0.start >= windowStart && $0.start < now }.compactMap(\.steps)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / (AppCoreConstants.Intraday.rateWindow / 60)
    }

    // MARK: - 私有

    private static func recentMainSleeps(_ sleeps: [SleepRecord], now: Date, calendar: Calendar) -> [SleepRecord] {
        let windowStart = calendar.date(byAdding: .day, value: -AppCoreConstants.Scene.habitualMedianDays, to: now) ?? now
        return sleeps.filter { !$0.isNap && $0.end >= windowStart && $0.end <= now }
    }

    static func secondsOfDay(_ date: Date, calendar: Calendar) -> TimeInterval {
        date.timeIntervalSince(calendar.startOfDay(for: date))
    }

    static func median(_ values: [TimeInterval]) -> TimeInterval? {
        guard !values.isEmpty else { return nil }
        let sorted = values.sorted()
        let mid = sorted.count / 2
        if sorted.count.isMultiple(of: 2) {
            return (sorted[mid - 1] + sorted[mid]) / 2
        }
        return sorted[mid]
    }
}
