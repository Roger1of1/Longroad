import Foundation
import Ingestion
import ModelEngine
import Storage
import VitalsCore

/// 第 1 节「数据覆盖」：各类记录的条数与时间范围，外加逐日缺失图。
///
/// 「一天」= 一个 WHOOP 周期，日期取它的夜锚点（`cycle.start − 12 h` 的当地日，`FeatureRow.nightAnchorDate`，与引擎同一约定：
/// 23:00 与次日 00:30 入睡都记在同一个夜）。缺失图每格五个字母，缺的那一项是 `·`：
/// - `C` 周期在库里；
/// - `S` 配到了主睡眠（`MainSleepIndex`，与引擎同一套配对）；
/// - `R` recovery 已打分（`r` = 有 recovery 但未打分）；
/// - `A` 这个周期白天的 Apple 日聚合有步数（`a` = 有聚合行但步数缺，或窗长 > 18 h 的旧口径多日窗——建行按缺失）；
///   进行中周期的白天还没结束，恒为 `·`；
/// - `J` 有结算（`j` = 临时结算）。
enum CoverageSection {

    static func render(_ analysis: InspectAnalysis) -> String {
        let dataset = analysis.dataset
        var lines: [String] = ["## 1. 数据覆盖", ""]
        if !dataset.source.hasWAL {
            lines.append("> ⚠ 拷下来的目录里没有 `default.store-wal`：SQLite 只读到主文件，最后一次 checkpoint 之后的写入（通常是最近几小时到几天）不在下面的统计里。")
            lines.append("")
        }
        lines.append(summaryTable(dataset).render())
        lines.append("")
        lines.append(contentsOf: missingMap(analysis))
        return lines.joined(separator: "\n")
    }

    // MARK: - 条数与范围

    static func summaryTable(_ dataset: InspectDataset) -> MarkdownTable {
        let offset = displayOffset(dataset)
        var table = MarkdownTable(["数据", "条数", "最早", "最晚", "说明"])

        let cycles = dataset.cycles
        let openCount = cycles.filter(\.isOpen).count
        let scoredCycles = cycles.filter { $0.scoreState.hasScore }.count
        table.append([
            "WHOOP 周期", String(cycles.count),
            cycles.first.map { InspectFormat.timestamp($0.start, offset: $0.timezoneOffset) } ?? "—",
            cycles.last.map { InspectFormat.timestamp($0.start, offset: $0.timezoneOffset) } ?? "—",
            "进行中 \(openCount)，已打分 \(scoredCycles)；原始行 \(dataset.rawCounts[ObservationKind.cycle.rawValue] ?? 0)",
        ])

        let sleeps = dataset.sleeps
        let naps = sleeps.filter(\.isNap).count
        let scoredSleeps = sleeps.filter { $0.scoreState.hasScore }.count
        table.append([
            "睡眠", String(sleeps.count),
            sleeps.first.map { InspectFormat.timestamp($0.start, offset: $0.timezoneOffset) } ?? "—",
            sleeps.last.map { InspectFormat.timestamp($0.start, offset: $0.timezoneOffset) } ?? "—",
            "非小睡 \(sleeps.count - naps)，小睡 \(naps)，已打分 \(scoredSleeps)",
        ])

        let recoveries = dataset.recoveries.values
        let scoredRecoveries = recoveries.filter { $0.scoreState.hasScore }.count
        let calibrating = recoveries.filter { $0.scoreState.hasScore && $0.userCalibrating }.count
        let recoveryStarts = cycles.filter { dataset.recoveries[$0.cycleID] != nil }
        table.append([
            "recovery", String(recoveries.count),
            recoveryStarts.first.map { InspectFormat.timestamp($0.start, offset: $0.timezoneOffset) } ?? "—",
            recoveryStarts.last.map { InspectFormat.timestamp($0.start, offset: $0.timezoneOffset) } ?? "—",
            "SCORED \(scoredRecoveries)（其中 user_calibrating \(calibrating)）"
                + orphanNote(raw: dataset.rawCounts[ObservationKind.recovery.rawValue] ?? 0, attached: recoveries.count)
                + "；时间取所属周期的开始",
        ])

        let dailies = dataset.appleDailies
        let multiDay = dailies.filter { !$0.coversSingleWakingDay }.count
        table.append([
            "Apple 日聚合", String(dailies.count),
            dailies.first.map { InspectFormat.timestamp($0.windowStart, offset: offset) } ?? "—",
            dailies.last.map { InspectFormat.timestamp($0.windowStart, offset: offset) } ?? "—",
            "有步数 \(dailies.filter { $0.steps != nil }.count)、步速 \(dailies.filter { $0.walkingSpeed != nil }.count)、"
                + "VO2 max \(dailies.filter { $0.vo2Max != nil }.count)、站立 \(dailies.filter { $0.standHours != nil }.count)、"
                + heartNote(dailies) + "；" + supplementNote(dailies) + "；时间取窗口起点（睡醒）"
                + multiDayNote(multiDay),
        ])

        let settlements = dataset.settlements
        let provisional = settlements.filter(\.isProvisional).count
        let qualities = DataQuality.allCases.map { quality in
            "\(quality.rawValue) \(settlements.filter { $0.dataQuality == quality }.count)"
        }.joined(separator: "、")
        table.append([
            "结算", String(settlements.count),
            settlements.first.map { InspectFormat.timestamp($0.settledAt, offset: offset) } ?? "—",
            settlements.last.map { InspectFormat.timestamp($0.settledAt, offset: offset) } ?? "—",
            "临时结算 \(provisional)；数据质量 \(qualities)",
        ])

        table.append([
            "WHOOP 锻炼（原始行）", String(dataset.rawCounts[ObservationKind.whoopWorkout.rawValue] ?? 0), "—", "—",
            "日常结算与首次回填落库（阶段 4 收口）；精神预报的 E 项在 app 里用 Apple 锻炼（HealthKit），本报告不读，恒为 0",
        ])
        table.append([
            "事件", String(dataset.eventCount), "—", "—",
            "其中 degraded \(dataset.degradedEvents.count + dataset.undecodableDegradedEvents)"
                + (dataset.undecodableDegradedEvents > 0 ? "（\(dataset.undecodableDegradedEvents) 条解不开）" : ""),
        ])
        return table
    }

    /// 窗长超过一个清醒日（> 18 h，2026-09-24 之前的口径：没戴 WHOOP 的夜让周期延长、窗跨两三个白天）的日聚合条数。
    /// 引擎建行对它们按缺失处理步数与站立；回填服务的白天窗口径修订会按现行窗重拉。
    static func multiDayNote(_ count: Int) -> String {
        count > 0
            ? "；⚠ 窗长 > \(InspectFormat.number(DayBoundary.maximumDaytimeLength / 3_600, 0)) h 的旧口径多日窗 \(count) 条（建行按缺失步数与站立，等回填的口径修订重拉）"
            : ""
    }

    /// 心率桶与日间 RHR（实地核对 1）：「心率桶数」字段在读得到手表来源时恒有值，**0 也算有**——只数字段非空会把「整天一个桶都没有」
    /// 读成「每天都有心率」。这里分开写：字段有值的条数、桶数 > 0 的天数（手表那天记过心率）、≥ `DataQualityAssessor.minimumHeartBuckets`
    ///（约 10 h 佩戴）的天数，以及有日间 RHR 终值的天数（Apple 要有当天的心率才算得出它）。
    static func heartNote(_ dailies: [AppleDailyRecord]) -> String {
        let read = dailies.filter { $0.heartSampleCount != nil }.count
        let worn = dailies.filter { ($0.heartSampleCount ?? 0) > 0 }.count
        let fullDay = dailies.filter { ($0.heartSampleCount ?? 0) >= DataQualityAssessor.minimumHeartBuckets }.count
        let resting = dailies.filter { $0.restingHeartRate != nil }.count
        return "心率桶读到 \(read)（其中 > 0 的 \(worn) 天、≥ \(DataQualityAssessor.minimumHeartBuckets) 桶的 \(fullDay) 天）、日间 RHR \(resting)"
    }

    /// 阶段 7 Task 4 的补充字段（只落库、引擎不读）：各自有值的天数。零步心率另写「桶数读到」的天数——桶数有值而中位数为 nil
    /// 是零步桶不足 24 个（`ZeroStepHeartRate.minimumBuckets`），与「读不到」分开。只数天数，不列数值。
    static func supplementNote(_ dailies: [AppleDailyRecord]) -> String {
        let bucketsRead = dailies.filter { $0.zeroStepBucketCount != nil }.count
        let zeroStep = dailies.filter { $0.zeroStepHeartRate != nil }.count
        let walking = dailies.filter { $0.walkingHeartRateAverage != nil }.count
        let recovery = dailies.filter { $0.heartRateRecovery != nil }.count
        let pushes = dailies.filter { $0.pushCount != nil }.count
        return "补充字段（只落库）：零步心率 \(zeroStep)（零步桶读到 \(bucketsRead)）、步行心率 \(walking)、心率恢复 \(recovery)、推动 \(pushes)"
    }

    /// recovery 原始行比挂上周期的多时注明（孤儿行：库里没有对应周期）。
    static func orphanNote(raw: Int, attached: Int) -> String {
        raw > attached ? "；另有 \(raw - attached) 条原始行没有对应周期（孤儿行）" : ""
    }

    /// 没有自带偏移的时刻（Apple 日聚合、结算）按最新一个周期的时区显示；库里没有周期时按 UTC。
    static func displayOffset(_ dataset: InspectDataset) -> TimeInterval {
        dataset.cycles.last?.timezoneOffset ?? 0
    }

    // MARK: - 逐日缺失图

    /// 每个周期一格的五字母状态，按夜锚点日期键控。
    static func dayCells(_ analysis: InspectAnalysis) -> [String: String] {
        let dataset = analysis.dataset
        let dailies = InspectAnalysis.dailiesByCycle(dataset.appleDailies)
        var settlements: [String: DailySettlementSnapshot] = [:]
        for settlement in dataset.settlements {
            settlements[settlement.cycleID] = settlement
        }
        var cells: [String: String] = [:]
        for cycle in dataset.cycles {
            let recovery = dataset.recoveries[cycle.cycleID]
            let sleep = analysis.mainSleeps.mainSleep(for: cycle, recovery: recovery)
            let daily = dailies[cycle.cycleID]
            let settlement = settlements[cycle.cycleID.rawValue]
            var cell = "C"
            cell += sleep == nil ? "·" : "S"
            cell += recovery.map { $0.scoreState.hasScore ? "R" : "r" } ?? "·"
            cell += daily.map { $0.steps == nil || !$0.coversSingleWakingDay ? "a" : "A" } ?? "·"
            cell += settlement.map { $0.isProvisional ? "j" : "J" } ?? "·"
            cells[nightKey(cycle)] = cell
        }
        return cells
    }

    /// 周期的夜锚点日期（`yyyy-MM-dd`，周期自己的时区）。
    static func nightKey(_ cycle: CycleRecord) -> String {
        InspectFormat.date(cycle.start.addingTimeInterval(-12 * 3_600), offset: cycle.timezoneOffset)
    }

    static func missingMap(_ analysis: InspectAnalysis) -> [String] {
        let cycles = analysis.dataset.cycles
        guard let first = cycles.first, let last = cycles.last else {
            return ["### 逐日缺失图", "", "库里没有周期，画不出缺失图。"]
        }
        let cells = dayCells(analysis)
        let offset = displayOffset(analysis.dataset)
        let calendar = Calendar.deterministic(offset: offset)
        let firstDay = calendar.startOfDay(for: first.start.addingTimeInterval(-12 * 3_600))
        let lastDay = calendar.startOfDay(for: last.start.addingTimeInterval(-12 * 3_600))
        // 从首日所在周的周一画起（`Calendar.deterministic` 周一起）。
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: firstDay)?.start ?? firstDay

        var lines = [
            "### 逐日缺失图",
            "",
            "每格 = 一个夜（周期的夜锚点日）：`C` 周期、`S` 主睡眠、`R` recovery 已打分（`r` 未打分）、`A` 白天 Apple 步数（`a` 有行无步数，或窗长 > 18 h 的旧口径多日窗）、"
                + "`J` 结算（`j` 临时）；缺的那一项是 `·`，整夜没有周期是 `·····`。",
            "",
            "```",
            "周一日期     一    二    三    四    五    六    日",
        ]
        var totalDays = 0
        var coveredDays = 0
        var cursor = weekStart
        while cursor <= lastDay {
            var row = InspectFormat.date(cursor, offset: offset) + "  "
            for weekday in 0..<7 {
                guard let day = calendar.date(byAdding: .day, value: weekday, to: cursor) else { continue }
                let key = InspectFormat.date(day, offset: offset)
                if day < firstDay || day > lastDay {
                    row += "      "
                    continue
                }
                totalDays += 1
                if let cell = cells[key] {
                    coveredDays += 1
                    row += " " + cell
                } else {
                    row += " ·····"
                }
            }
            lines.append(row)
            guard let next = calendar.date(byAdding: .day, value: 7, to: cursor) else { break }
            cursor = next
        }
        lines.append("```")
        lines.append("")
        lines.append("范围内 \(totalDays) 夜，有周期 \(coveredDays) 夜，整夜缺失 \(totalDays - coveredDays) 夜。")
        return lines
    }
}
