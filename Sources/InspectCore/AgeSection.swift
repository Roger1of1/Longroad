import AgeEngine
import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// 第 5 节「年龄」：在重放出的逐日输出上按周重算基准年龄（`AgeInputsBuilder` → `CalibrationGate` → `WeeklyAgeUpdater`，
/// 与 `AgeService` 的周更同一条链），列出每周的 Δ、区间、显示整数、校准门计数与四个指标的贡献。
///
/// As on the phone (`WeeklyAgeRhythm`), a week without a number is worked out again after every night until there is one; the list has
/// a row for each week and one more whenever the answer changed within it. The whole list is made with the formula in force; the last
/// week's inputs are also put through the one before it (`BodyAgeComparison`).
///
/// 与手机上的差别（报告里写明）：
/// - 周更时刻 = 每周第一个有主睡眠的周期的起床时刻 + `settlementDelayAfterWake`（手机上是那周第一次结算的时刻）；
/// - 设置页的自述与校准值（VO2 max 实验室值、RHR 参照）在 App Group 的 UserDefaults 里、不在库里：取拷下来的设置文件
///   （`InspectSettings`；没有时按默认值，即未校准，报告头里标明）；
/// - VO2 max 样本取 Apple 日聚合里每个白天窗起点那天的最新一条（手机上是 HealthKit 全量样本，这里是它的子集），
///   与步速周数一样只看周更时刻之前已经过完的白天（`windowEnd ≤ 周更时刻`）；
/// - 逐日输出取「周更时刻之前 `AgeService.outputEventLookbackDays` 天内开始的周期」的重放输出（手机上是同一窗口内的 engineRun 事件）。
///   全量重放里当周那一行的输出已含它自己白天的行为项（步数、步速），手机上结算那一刻还没有——只差一天的 DLM 更新。
enum AgeSection {

    /// 周更时刻相对起床的延迟。裁定值：1 小时——WHOOP 通常在起床后几十分钟内 SCORED，结算随即发生。
    static let settlementDelayAfterWake: TimeInterval = 3_600
    /// SRI 的睡眠回看（与 `AgeService` 同：35 日窗多留两天）。
    static let sleepLookbackDays = AgeInputsBuilder.sriWindowDays + 2

    /// 一次周更。
    struct Week: Sendable {
        let weekIndex: Int
        let settledAt: Date
        let offset: TimeInterval
        let estimate: BaselineAgeEstimate
        let gate: CalibrationGateInputs
        let gateIsCalibrating: Bool
        let inputs: AgeInputs
        /// The same readings as the formula before AgeEngine 3.8.0 took them.
        let formerInputs: AgeInputs
    }

    static func weeks(_ analysis: InspectAnalysis) -> [Week] {
        guard let profile = analysis.profile, let outputs = analysis.outputs else { return [] }
        let rows = analysis.rows
        let dataset = analysis.dataset
        var lag = DisplayLagState()
        var weeks: [Week] = []
        var scoredNights = 0
        var firstScored: Date?
        for (index, row) in rows.enumerated() {
            if row.isScored {
                scoredNights += 1
                firstScored = firstScored ?? row.cycleStart
            }
            guard let wake = row.sleepEnd else { continue }
            let now = wake.addingTimeInterval(settlementDelayAfterWake)
            let calendar = Calendar.deterministic(offset: row.timezoneOffset)
            let weekIndex = WeekIndex.index(of: now, calendar: calendar)
            if let latest = weeks.last?.estimate, WeeklyAgeRhythm.reuses(latest, weekIndex: weekIndex, hasOutput: true) { continue }

            let lookback = now.addingTimeInterval(-TimeInterval(AgeService.outputEventLookbackDays) * 86_400)
            let recentOutputs = zip(rows[...index], outputs[...index]).filter { $0.0.cycleStart >= lookback }.map(\.1)
            // 只取周更时刻之前已经过完的白天：某个周期白天的聚合要到下一个周期清晨结算才入库，今天这份此刻还不存在。
            let dailies = dataset.appleDailies.filter { $0.windowEnd <= now }
            let vo2 = dailies.compactMap { daily in daily.vo2Max.map { (date: daily.windowStart, value: $0) } }
            let sleepStart = now.addingTimeInterval(-TimeInterval(sleepLookbackDays) * 86_400)
            let sleeps = dataset.sleeps.filter { $0.start >= sleepStart && $0.start < now }
            let (inputs, gate) = AgeInputsBuilder.inputs(
                profile: profile, settings: analysis.settings, outputs: recentOutputs, nights: Array(rows[...index]),
                scoredNights: scoredNights, firstScoredCycleStart: firstScored,
                appleDailies: dailies, vo2MaxSamples: vo2, sleeps: sleeps, now: now, calendar: calendar
            )
            let gateIsCalibrating = CalibrationGate.isCalibrating(
                ageYears: profile.ageYears, vo2MaxSamples: gate.vo2MaxSamples, vo2MaxSamplesTotal: gate.vo2MaxSamplesTotal,
                scoredNights: gate.scoredNights, sriValidWeeks: gate.sriValidWeeks,
                walkingSpeedWeeks: gate.walkingSpeedWeeks, daysSinceFirstScored: gate.daysSinceFirstScored
            )
            let estimate = WeeklyAgeUpdater.update(
                &lag, inputs: inputs, scoredNights: gate.scoredNights, gateIsCalibrating: gateIsCalibrating, weekIndex: weekIndex
            )
            guard WeeklyAgeRhythm.isNews(estimate, after: weeks.last?.estimate) else { continue }
            weeks.append(Week(
                weekIndex: weekIndex, settledAt: now, offset: row.timezoneOffset,
                estimate: estimate, gate: gate, gateIsCalibrating: gateIsCalibrating, inputs: inputs,
                formerInputs: BodyAgeComparison.formerInputs(inputs, vo2MaxSamples: vo2, now: now)
            ))
        }
        return weeks
    }

    static func render(_ analysis: InspectAnalysis) -> String {
        var lines = ["## 5. 年龄（按周重算）", ""]
        guard let profile = analysis.profile else {
            lines.append("跳过：\(analysis.profileNote)。")
            return lines.joined(separator: "\n")
        }
        let weeks = weeks(analysis)
        lines.append(
            "档案：\(profile.sex == .female ? "女" : "男")，\(InspectFormat.number(profile.ageYears, 0)) 岁（\(analysis.profileNote)）；年龄引擎 \(AgeEngine.version)。"
                + "周更时刻 = 每周第一个有主睡眠的周期起床后 \(InspectFormat.number(settlementDelayAfterWake / 3_600, 0)) 小时；"
                + "设置页的 VO2 max 校准与 RHR 参照：\(calibrationText(analysis))；VO2 max 样本取 Apple 日聚合里的（HealthKit 全量样本的子集）。"
        )
        lines.append("")
        guard !weeks.isEmpty else {
            lines.append("没有带主睡眠的周期，算不出任何一周。")
            return lines.joined(separator: "\n")
        }
        if let latest = weeks.last {
            let estimate = latest.estimate
            lines.append(
                "最近一周（\(InspectFormat.date(latest.settledAt, offset: latest.offset))）：Δ = \(InspectFormat.signed(estimate.delta, 2)) 岁，"
                    + "区间 [\(InspectFormat.signed(estimate.interval.lower, 2)), \(InspectFormat.signed(estimate.interval.upper, 2))]，"
                    + "显示：\(shownText(estimate))。"
            )
            if let exit = weeks.first(where: { !$0.estimate.isCalibrating }) {
                lines.append("首次解除校准中：\(InspectFormat.date(exit.settledAt, offset: exit.offset))（第 \(exit.weekIndex) 周）。")
            } else {
                lines.append("至今仍在校准中（门：打分夜 ≥ 21、SRI 有效周 ≥ 4、VO2 max 窗内 ≥ 1 且累计 ≥ 3；50 岁起还要步速 ≥ 4 周，8 周后 0 样本豁免）。")
            }
            lines.append("")
            lines.append(contentsOf: BodyAgeComparison.lines(
                inputs: latest.inputs, formerInputs: latest.formerInputs, estimate: estimate, lastShown: lastShownByTheFormerFormula(analysis)
            ))
            lines.append("")
        }
        lines.append(contentsOf: activityAndVO2Lines(analysis, latest: weeks.last?.settledAt))
        lines.append("")
        var table = MarkdownTable(
            ["周", "结算时刻", "Δ（岁）", "区间", "显示", "校准中", "打分夜 / SRI 周 / 步速周 / VO2 窗·累计"]
                + AgeMetric.allCases.map { metricName($0) + "（年；偏离）" }
        )
        for week in weeks {
            let estimate = week.estimate
            let gate = week.gate
            var cells = [
                String(week.weekIndex),
                InspectFormat.timestamp(week.settledAt, offset: week.offset),
                InspectFormat.signed(estimate.delta, 2),
                "[\(InspectFormat.signed(estimate.interval.lower, 2)), \(InspectFormat.signed(estimate.interval.upper, 2))]",
                shownText(estimate),
                estimate.isCalibrating ? "是" : (week.gateIsCalibrating ? "否（已锁存）" : "否"),
                "\(gate.scoredNights) / \(gate.sriValidWeeks) / \(gate.walkingSpeedWeeks) / \(gate.vo2MaxSamples)·\(gate.vo2MaxSamplesTotal)",
            ]
            for metric in AgeMetric.allCases {
                guard let contribution = estimate.contributions.first(where: { $0.metric == metric }) else {
                    cells.append("—")
                    continue
                }
                cells.append(
                    contribution.isGreyed
                        ? "灰"
                        : "\(InspectFormat.signed(contribution.years, 2))；\(InspectFormat.signed(contribution.deviation, 2))"
                )
            }
            table.append(cells)
        }
        lines.append(table.render())
        lines.append("")
        lines.append(
            "贡献列：单项年数（未截断）；偏离 = 指标值 − 参照（指标单位）。「灰」= 缺失或过期，不进中心值。"
                + "Δ 是各项之和，截到 ±10；3.8.0 起不再乘 s(年龄)（`BaselineAgeCalculator.center`、`AgeIntervalPropagator`）。"
        )
        return lines.joined(separator: "\n")
    }

    /// The last number the phone showed with the formula before AgeEngine 3.8.0, from its own weekly events.
    static func lastShownByTheFormerFormula(_ analysis: InspectAnalysis) -> (delta: Int, version: String)? {
        for event in analysis.dataset.ageWeeklyEvents.reversed() where !AgeEngine.usesCurrentFormula(event.ageEngineVersion) {
            if let delta = event.estimate.displayedDelta { return (delta, event.ageEngineVersion) }
        }
        return nil
    }

    /// What the page shows for an estimate: the number, an early number, or what is missing for one.
    static func shownText(_ estimate: BaselineAgeEstimate) -> String {
        switch estimate.missing {
        case .cardioFitness: return "没有数字（缺心肺适能）"
        case .nights: return "没有数字（夜不够）"
        case nil: return estimate.displayedDelta.map { InspectFormat.signed(Double($0), 0) } ?? "初步"
        }
    }

    /// 阶段 7 Task 7（实机清单第 33 项只记比例）：VO2 max 个体单样本 SD、高温剔除占比、非步数当量天数占比。
    /// - 个体 SD 在库里的样本上现算（Apple 日聚合里的 VO2 max，`latest` 之前 180 天；`AgeInputsBuilder.vo2SampleSD`）。
    /// - 高温剔除要 Apple 锻炼的气温，锻炼不落库：只能读手机当时落的 `ageWeekly` 事件（`vo2` 留痕）。
    /// - 非步数当量读 `activityEquivalents` 事件（只在当量 > 0 或轮椅使用者时落）。
    static func activityAndVO2Lines(_ analysis: InspectAnalysis, latest: Date?) -> [String] {
        let dataset = analysis.dataset
        var parts: [String] = []
        let samples = dataset.appleDailies.compactMap { daily in daily.vo2Max.map { (date: daily.windowStart, value: $0) } }
        if let latest {
            let window = AgeInputsBuilder.sdWindowSamples(samples, now: latest)
            let sd = AgeInputsBuilder.vo2SampleSD(samples: window)
            let enough = window.count >= AgeInputsBuilder.vo2SampleSDMinimumSamples
            parts.append(
                "VO2 max 单样本 SD：\(InspectFormat.number(sd, 2))（近 \(AgeInputsBuilder.vo2SampleSDWindowDays) 天 \(window.count) 个样本"
                    + (enough ? "，按人估、夹 [1.2, 3.0]" : "，不足 \(AgeInputsBuilder.vo2SampleSDMinimumSamples) 个用缺省 1.2") + "）"
            )
        }
        let evidence = dataset.ageWeeklyEvents.compactMap(\.vo2)
        if let last = evidence.last {
            let share = last.consideredSamples > 0 ? Double(last.exclusions.count) / Double(last.consideredSamples) : 0
            parts.append("高温剔除（手机最近一次周更）：\(InspectFormat.percent(share))（\(last.exclusions.count) / \(last.consideredSamples)）")
        } else {
            parts.append("高温剔除：库里没有带 VO2 留痕的周更事件（AgeEngine 3.5.0 之前、或还没周更过）")
        }
        let days = Set(dataset.appleDailies.filter { $0.steps != nil }.map(\.cycleID))
        let credited = Set(dataset.activityEvents.filter { $0.equivalents.workoutEquivalents > 0 }.map(\.daytimeCycleID))
        if !days.isEmpty {
            parts.append(
                "非步数当量的天：\(InspectFormat.percent(Double(credited.intersection(days).count) / Double(days.count)))"
                    + "（有步数的 \(days.count) 天里）"
            )
        }
        if dataset.activityEvents.contains(where: { $0.equivalents.pushEquivalents != nil }) {
            parts.append("轮椅：推动次数代替步数（低置信）")
        }
        return ["活动与 VO2 max（阶段 7 Task 7，AgeEngine \(AgeEngine.version)）：" + parts.joined(separator: "；") + "。"]
    }

    /// 年龄一节用到的两项设置（取自设置文件；没有设置文件时是默认值「未设置」）。
    static func calibrationText(_ analysis: InspectAnalysis) -> String {
        let settings = analysis.settings
        let vo2 = settings.vo2MaxCalibration.map { "VO2 max 校准 \(InspectFormat.number($0, 1))" } ?? "VO2 max 未校准"
        let rhr = settings.sleepRHRReferenceOverride.map { "RHR 参照 \(InspectFormat.number($0, 1)) bpm" } ?? "RHR 参照用引擎基线"
        let source = analysis.dataset.settings.isFromDevice ? "取自设置文件" : "没有读到用户保存的设置，按默认"
        return "\(vo2)、\(rhr)（\(source)）"
    }

    static func metricName(_ metric: AgeMetric) -> String {
        switch metric {
        case .vo2Max: "VO2 max"
        case .sleepRHR: "睡眠 RHR"
        case .sleepRegularity: "SRI"
        case .walkingSpeed: "步速"
        }
    }
}
