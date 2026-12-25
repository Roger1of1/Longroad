import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// 第 8 节「SRI 与漏戴」（阶段 7 Task 6，AgeEngine 3.4.0；实机清单第 25 项只记这里的比例）：漏戴夜占比、周 SRI 新旧口径之差的分布、
/// 身体年龄 SRI 项的年数变化。**只写比例、分与年数差**，不列任何一周的 SRI 本身。
///
/// 周更时刻与第 5 节同一钟（每周第一个有主睡眠的周期起床后 1 小时，`AgeSection.settlementDelayAfterWake`），五个周窗与 `AgeInputsBuilder`
/// 同一周界（最近一窗以昨天为末日、逐窗前推 7 天）。新口径 = `SleepRegularityIndex.weekly`（睡眠日、只比两日都覆盖的分钟、可比对 ≥ 4；
/// since AgeEngine 3.7.0 also without the minutes a sleep running past noon fills after an unrecorded night），
/// 旧口径 = 3.3.0 的 `legacyCalendarDayWeekly`（日历日、有效日 ≥ 5，没戴的夜算清醒）。年数 = r_mid · w · 剂量 / b（收缩之前）：
/// 新 = Windred 五分位曲线在新平滑值上，旧 = 3.3.0 的线性剂量在旧平滑值上。Both sides keep the factor these two rules were compared with,
/// 0.5 (`SleepRegularity.Legacy.weight`), so the row means what it always did; AgeEngine 3.8.0's own factor is 0.8.
enum SleepRegularitySection {

    static let title = "8. SRI 与漏戴"

    /// 一次周更的新旧两套 SRI。
    struct Week: Sendable, Equatable {
        let settledAt: Date
        let newWeekly: Double?
        let legacyWeekly: Double?
        let newSmoothed: Double?
        let legacySmoothed: Double?
        /// 最近一窗 8 个睡眠日里被覆盖的天数（新口径）。
        let coveredDays: Int
    }

    /// 一列差的分位（实机清单第 25 项要中位与 P90）。
    struct Spread: Sendable, Equatable {
        let count: Int
        let p10: Double
        let median: Double
        let p90: Double

        init?(_ values: [Double]) {
            let finite = values.filter(\.isFinite)
            guard let p10 = DeterministicStats.percentile(finite, 0.1), let median = DeterministicStats.percentile(finite, 0.5),
                  let p90 = DeterministicStats.percentile(finite, 0.9) else { return nil }
            count = finite.count
            self.p10 = p10
            self.median = median
            self.p90 = p90
        }
    }

    struct Summary: Sendable, Equatable {
        /// 数据跨度内（首个到最后一个主睡眠的夜锚点日）没有主睡眠的睡眠日占比。
        let unwornShare: Double?
        let spanDays: Int
        let weeks: Int
        /// 周值可评估的周占比（新、旧）。
        let newEvaluable: Double?
        let legacyEvaluable: Double?
        /// 新 − 旧的周值差（两边都有），分。
        let weeklyDifference: Spread?
        /// 最近一窗至少漏 1 夜的周，新 − 旧的周值差。
        let weeklyDifferenceWithMissed: Spread?
        /// 身体年龄 SRI 项的年数变化（新 − 旧，两边都有平滑值），岁。
        let itemYearsChange: Spread?
    }

    static func weeks(_ analysis: InspectAnalysis) -> [Week] {
        let sleeps = analysis.dataset.sleeps
        var lastWeek: Int?
        var result: [Week] = []
        for row in analysis.rows {
            guard let wake = row.sleepEnd else { continue }
            let now = wake.addingTimeInterval(AgeSection.settlementDelayAfterWake)
            let calendar = Calendar.deterministic(offset: row.timezoneOffset)
            let weekIndex = WeekIndex.index(of: now, calendar: calendar)
            if let lastWeek, weekIndex <= lastWeek { continue }
            lastWeek = weekIndex
            let window = sleeps.filter { $0.start >= now.addingTimeInterval(-TimeInterval(AgeSection.sleepLookbackDays) * 86_400) && $0.start < now }
            var newValues: [Double] = []
            var legacyValues: [Double] = []
            var latest: (new: Double?, legacy: Double?, covered: Int) = (nil, nil, 0)
            for week in stride(from: AgeInputsBuilder.sriWeekCount - 1, through: 0, by: -1) {
                guard let ending = calendar.date(byAdding: .day, value: -1 - 7 * week, to: now) else { continue }
                let new = SleepRegularityIndex.weekly(sleeps: window, weekEnding: ending, calendar: calendar)
                let legacy = SleepRegularityIndex.legacyCalendarDayWeekly(sleeps: window, weekEnding: ending, calendar: calendar)
                if let new { newValues.append(new) }
                if let legacy { legacyValues.append(legacy) }
                if week == 0 {
                    latest = (new, legacy, SleepRegularityIndex.coverage(sleeps: window, weekEnding: ending, calendar: calendar).coveredDays)
                }
            }
            result.append(Week(
                settledAt: now, newWeekly: latest.new, legacyWeekly: latest.legacy,
                newSmoothed: SleepRegularityIndex.smoothed(weekly: newValues),
                legacySmoothed: SleepRegularityIndex.smoothed(weekly: legacyValues),
                coveredDays: latest.covered
            ))
        }
        return result
    }

    /// 数据跨度内没有主睡眠的睡眠日占比：跨度 = 首个到最后一个非小睡记录的夜锚点日（按记录自己的偏移，`start − 12 h` 的当地日）。
    static func unworn(sleeps: [SleepRecord]) -> (share: Double?, span: Int) {
        let noonShift: TimeInterval = 12 * 3_600
        let secondsPerDay: TimeInterval = 86_400
        var anchors: Set<Int> = []
        for sleep in sleeps where !sleep.isNap {
            let localSeconds: TimeInterval = sleep.start.timeIntervalSince1970 + sleep.timezoneOffset - noonShift
            anchors.insert(Int((localSeconds / secondsPerDay).rounded(.down)))
        }
        guard let first = anchors.min(), let last = anchors.max() else { return (nil, 0) }
        let span: Int = last - first + 1
        return (Double(span - anchors.count) / Double(span), span)
    }

    static func summary(_ analysis: InspectAnalysis) -> Summary {
        let weeks = weeks(analysis)
        let unworn = unworn(sleeps: analysis.dataset.sleeps)
        func share(_ count: Int) -> Double? { weeks.isEmpty ? nil : Double(count) / Double(weeks.count) }
        let differences = weeks.compactMap { week in week.newWeekly.flatMap { new in week.legacyWeekly.map { new - $0 } } }
        let missed = weeks.filter { $0.coveredDays < AgeParameters.Microlife.SRI.windowDays + 1 }
            .compactMap { week in week.newWeekly.flatMap { new in week.legacyWeekly.map { new - $0 } } }
        typealias R = AgeParameters.Metric.SleepRegularity
        let b = AgeParameters.Gompertz.b
        let weight = R.Legacy.weight
        let years = weeks.compactMap { week -> Double? in
            guard let new = week.newSmoothed, let legacy = week.legacySmoothed else { return nil }
            let clamped = BaselineAgeCalculator.clampedValue(for: .sleepRegularity, new)
            return SleepRegularityDose.years(sri: clamped, retention: R.retention.mid, weight: weight, b: b)
                - SleepRegularityDose.legacyLinearYears(sri: legacy, retention: R.retention.mid, weight: weight, b: b)
        }
        return Summary(
            unwornShare: unworn.share, spanDays: unworn.span, weeks: weeks.count,
            newEvaluable: share(weeks.filter { $0.newWeekly != nil }.count),
            legacyEvaluable: share(weeks.filter { $0.legacyWeekly != nil }.count),
            weeklyDifference: Spread(differences),
            weeklyDifferenceWithMissed: Spread(missed),
            itemYearsChange: Spread(years)
        )
    }

    static func render(_ analysis: InspectAnalysis) -> String {
        var lines = ["## \(title)", ""]
        let summary = summary(analysis)
        guard summary.spanDays > 0 else {
            lines.append("没有主睡眠记录，算不出漏戴与 SRI。")
            return lines.joined(separator: "\n")
        }
        lines.append(
            "漏戴夜占比：\(summary.unwornShare.map(InspectFormat.percent) ?? "—")（首个到最后一个主睡眠之间 \(summary.spanDays) 个睡眠日里没有主睡眠的）。"
                + "年龄引擎 \(AgeEngine.version)：没戴的夜按缺失（睡眠日栅格、只比两日都覆盖的分钟，可比对 ≥ 4 才给周值；"
                + "3.7.0 起没记的夜之后，跑过正午的睡眠占的那几分钟两日都不比）；"
                + "3.3.0 把它在相邻两个日历日里算成清醒。"
        )
        lines.append("")
        guard summary.weeks > 0 else {
            lines.append("没有带主睡眠的周期，算不出任何一周。")
            return lines.joined(separator: "\n")
        }
        var table = MarkdownTable(["量", "周数", "P10", "中位", "P90"])
        func add(_ name: String, _ stats: Spread?, digits: Int) {
            guard let stats else {
                table.append([name, "0", "—", "—", "—"])
                return
            }
            table.append([
                name, String(stats.count), InspectFormat.signed(stats.p10, digits), InspectFormat.signed(stats.median, digits),
                InspectFormat.signed(stats.p90, digits),
            ])
        }
        add("周 SRI：新 − 旧（分）", summary.weeklyDifference, digits: 1)
        add("其中最近一窗漏过夜的周（分）", summary.weeklyDifferenceWithMissed, digits: 1)
        add("身体年龄 SRI 项：新 − 旧（岁，系数 0.5）", summary.itemYearsChange, digits: 2)
        lines.append(
            "周更 \(summary.weeks) 次；周值可评估：新 \(summary.newEvaluable.map(InspectFormat.percent) ?? "—")、"
                + "旧 \(summary.legacyEvaluable.map(InspectFormat.percent) ?? "—")。"
        )
        lines.append("")
        lines.append(table.render())
        lines.append("")
        lines.append(
            "只列差与比例（实机清单第 25 项）。年数变化 = 剂量曲线（Windred 2024 五分位、两端平坦、参照 81；3.3.0 线性、参照 80）与覆盖修正之和；"
                + "两边都用 3.7.1 及之前的系数 0.5；3.8.0 起身体年龄里这一项的系数是 0.8，年数乘 1.6（第 5 节）。"
        )
        return lines.joined(separator: "\n")
    }
}
