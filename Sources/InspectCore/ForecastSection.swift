import Foundation
import SceneEngine
import VitalsCore

/// 第 6 节「精神预报与活动识别的校准材料」：真实睡眠上的逐日天气时刻表摘要、常量的敏感度扫描（`ForecastCalibration`）、
/// 记分卡与参数轨迹（阶段 7 Task 26），以及活动识别缺什么数据、怎么采。
enum ForecastSection {

    static func render(_ analysis: InspectAnalysis) -> String {
        var lines = ["## 6. 精神预报与活动识别的校准材料", "", "### 6a. 精神预报（两过程模型）", ""]
        let days = ForecastCalibration.dayInputs(rows: analysis.rows, sleeps: analysis.dataset.sleeps)
        if days.isEmpty {
            lines.append("没有带主睡眠起止的周期，算不出任何一天的时刻表。")
        } else {
            let outcomes = days.map { ForecastCalibration.outcome($0, parameters: .initial) }
            let metrics = ForecastCalibration.metrics(days: days, outcomes: outcomes)
            lines.append(
                "规格 10.3 初值（θ \(InspectFormat.number(ForecastParameters.initial.theta, 2))、h \(InspectFormat.number(ForecastParameters.initial.hysteresis, 2))、"
                    + "A₁₂ \(InspectFormat.number(ForecastParameters.initial.a12, 2))、W₀ \(InspectFormat.number(ForecastParameters.initial.w0, 2))、"
                    + "τ_r \(InspectFormat.number(ForecastParameters.initial.tauRiseHours, 1)) h、τ_d \(InspectFormat.number(ForecastParameters.initial.tauDecayHours, 1)) h、"
                    + "慢性睡眠债 κ \(InspectFormat.number(ForecastParameters.initial.sleepDebtKappa, 3))）"
                    + "下 \(days.count) 天：睡足日（在床 ≥ \(InspectFormat.number(ForecastCalibration.restedInBedHours, 1)) h）\(metrics.restedDays) 天、"
                    + "欠觉日（< \(InspectFormat.number(ForecastCalibration.deprivedInBedHours, 1)) h）\(metrics.deprivedDays) 天。"
                    + "库里没有锻炼记录，E 项恒为 0。Same-day naps (SceneEngine 3.8.0 `daytimeSleep`) are not modelled: on nap days these timelines show the no-nap forecast, which differs from what the app draws after the nap."
            )
            lines.append("")
            lines.append(metricsLine(metrics))
            let flags = metrics.flags
            lines.append(flags.isEmpty ? "- 初值下没有「雨过多 / 雨偏少 / 从不出现」的迹象。" : "- ⚠ " + flags.joined(separator: "；") + "。")
            lines.append("")
            if analysis.options.includesForecastSweep {
                lines.append(contentsOf: sweepLines(days: days))
                lines.append("")
            }
            lines.append("#### 逐日时刻表（初值）")
            lines.append("")
            lines.append(dayTable(days: days, outcomes: outcomes).render())
        }
        lines.append("")
        lines.append(contentsOf: scorecardLines(analysis))
        lines.append("")
        lines.append(contentsOf: IssuedForecastLines.lines(analysis.dataset, offset: analysis.rows.last?.timezoneOffset ?? 0))
        lines.append("")
        lines.append(contentsOf: EnergyRecordLines.lines(analysis.dataset))
        lines.append("")
        lines.append(contentsOf: SpiritFreshnessLines.lines(analysis.dataset, offset: analysis.rows.last?.timezoneOffset ?? 0))
        lines.append("")
        lines.append(contentsOf: SpiritShadowLines.lines(analysis.dataset))
        lines.append("")
        lines.append(contentsOf: activityRecognitionLines())
        return lines.joined(separator: "\n")
    }

    // MARK: - 记分卡（阶段 7 Task 26；实机第 32 项、校准清单第 73 条）

    /// Labels by outcome (LP2): only energy answers calibrate and score the forecast; the rest stay identifiable.
    static func outcomeLine(_ counts: [ForecastLabelOutcome: Int]) -> String {
        let parts = ForecastLabelOutcome.allCases.map { "\($0.rawValue) \(counts[$0, default: 0])" }
        return "Labels by outcome (only energy calibrates and is scored): " + parts.joined(separator: ", ") + "."
    }

    /// 6c：最新一张记分卡（命中率与两个基线、Wilson 区间、配对比较）、历次记分卡、当前参数与校准的参数轨迹。只列比例与参数，不列健康数值。
    static func scorecardLines(_ analysis: InspectAnalysis) -> [String] {
        scorecardLines(dataset: analysis.dataset, offset: analysis.rows.last?.timezoneOffset ?? 0)
    }

    /// The latest card is the latest energy-only one (`ForecastScorecard.scoresEnergyOnly`, the rule the app's `latestScorecard`
    /// uses), so the comparison table and both warnings never read a card scored before SceneEngine 3.7.0 on mixed targets.
    /// The history table lists every stored card with its SceneEngine version and marks the ones the app does not show.
    static func scorecardLines(dataset: InspectDataset, offset: TimeInterval) -> [String] {
        let cards = dataset.forecastScorecards
        let preLP2 = cards.filter { !$0.scoresEnergyOnly }.count
        var lines = [
            "### 6c. 记分卡：命中率与两个基线、当前参数",
            "",
            "Label events (raw counts): session kind \(dataset.forecastSessionLabelCount), check-in kind \(dataset.forecastCheckInLabelCount)"
                + " (since SceneEngine 3.7.0 a check-in writes up to two: energy and feeling). Only energy labels count toward the thresholds,"
                + " after keeping the latest check-in per local day and slot: calibration needs ≥ \(SceneConstants.Forecast.Calibration.minimumLabels),"
                + " the scorecard ≥ \(SceneConstants.Forecast.Scorecard.minimumLabels) scorable.",
            "",
            outcomeLine(dataset.forecastLabelOutcomeCounts),
            "",
        ]
        if let latest = cards.last(where: \.scoresEnergyOnly) {
            lines.append(contentsOf: latestCardLines(latest, offset: offset))
        } else {
            lines.append("No scorecard yet: fewer than \(SceneConstants.Forecast.Scorecard.minimumLabels) scorable energy labels, or the calibration job has not run.")
        }
        if preLP2 > 0 {
            lines.append(
                "- \(preLP2) card(s) scored before SceneEngine \(ForecastScorecard.energyOnlySinceVersion) on mixed targets (session ratings and"
                    + " energy ?? feel) are listed below as pre-LP2; the app does not show them, and they raise no warning."
            )
        }
        if cards.count > 1 || preLP2 > 0 {
            lines.append("")
            lines.append(historyTable(cards, offset: offset).render())
        }
        lines.append(contentsOf: trajectoryLines(dataset.forecastCalibrationRuns, offset: offset))
        return lines
    }

    /// The latest energy-only card: comparison table, current parameters and the two warnings.
    static func latestCardLines(_ latest: ForecastScorecard, offset: TimeInterval) -> [String] {
        var lines = [
            "最新一张（评分截止 \(InspectFormat.date(latest.evaluatedAt, offset: offset))，SceneEngine \(latest.sceneVersion) 重算，"
                + "n = \(latest.labels)；每条标签按当时生效的个人参数评——样本外）：",
            "",
        ]
        var table = MarkdownTable(["规则", "命中率", "95% 区间（Wilson）", "预报对它"])
        table.append(["预报（当时的参数）", InspectFormat.percent(latest.forecast.rate), interval(latest.forecast), "—"])
        table.append(["恒报多云", InspectFormat.percent(latest.alwaysCloudy.rate), interval(latest.alwaysCloudy), comparisonText(latest.versusAlwaysCloudy)])
        table.append(["照抄前一条标签", InspectFormat.percent(latest.persistence.rate), interval(latest.persistence), comparisonText(latest.versusPersistence)])
        lines.append(table.render())
        lines.append("")
        let p = latest.parameters
        lines.append(
            "- 当前参数：θ \(InspectFormat.number(p.theta, 2))、A₁₂ \(InspectFormat.number(p.a12, 2))、一般锻炼 E₀ \(InspectFormat.signed(p.e0General, 2))、"
                + "κ \(InspectFormat.number(p.sleepDebtKappa, 3))（长或高强度锻炼 E₀ 固定 \(InspectFormat.number(p.e0LongOrHard, 2))）。"
        )
        if latest.versusPersistence == .notBetter {
            lines.append("- ⚠ 命中率不高于「照抄前一条」：校准清单第 73 条——方法页如实写「预报目前不比简单规则好」，是否冻结校准交 Roger。")
        }
        if latest.versusAlwaysCloudy == .notBetter {
            lines.append("- ⚠ 命中率不高于「恒报多云」：实机第 32 项的门槛没过。")
        }
        return lines
    }

    /// Every stored card by cutoff, with the SceneEngine version that scored it; pre-3.7.0 cards are marked as not shown in the app.
    static func historyTable(_ cards: [ForecastScorecard], offset: TimeInterval) -> MarkdownTable {
        var history = MarkdownTable(["评分截止", "SceneEngine", "n", "预报", "恒报多云", "照抄前一条"])
        for card in cards {
            let version = card.scoresEnergyOnly ? card.sceneVersion : "\(card.sceneVersion) (pre-LP2, not shown in the app)"
            history.append([
                InspectFormat.date(card.evaluatedAt, offset: offset), version, "\(card.labels)",
                InspectFormat.percent(card.forecast.rate), InspectFormat.percent(card.alwaysCloudy.rate), InspectFormat.percent(card.persistence.rate),
            ])
        }
        return history
    }

    /// 校准的参数轨迹（每次运行一行；没动参数的也列）。
    static func trajectoryLines(_ runs: [ForecastCalibrationRun], offset: TimeInterval) -> [String] {
        guard !runs.isEmpty else {
            let reason = "fewer than \(SceneConstants.Forecast.Calibration.minimumLabels) usable energy labels, or under 4 weeks since the last run"
            return ["", "Calibration has not run (\(reason)): personal parameters are the spec's initial values."]
        }
        var table = MarkdownTable(["运行", "标签", "θ", "A₁₂", "一般锻炼 E₀", "κ", "ρ"])
        for run in runs {
            table.append([
                InspectFormat.date(run.ranAt, offset: offset), "\(run.labels)",
                move(run.from.theta, run.to.theta, 2), move(run.from.a12, run.to.a12, 2),
                move(run.from.e0General, run.to.e0General, 2), move(run.from.sleepDebtKappa, run.to.sleepDebtKappa, 3),
                "\(InspectFormat.optional(run.rhoFrom, 3)) → \(InspectFormat.optional(run.rhoTo, 3))",
            ])
        }
        return ["", "#### 校准的参数轨迹", "", table.render()]
    }

    static func move(_ from: Double, _ to: Double, _ digits: Int) -> String {
        from == to ? InspectFormat.number(to, digits) : "\(InspectFormat.number(from, digits)) → \(InspectFormat.number(to, digits))"
    }

    static func interval(_ rate: ForecastHitRate) -> String {
        "\(InspectFormat.percent(rate.interval95.lowerBound))–\(InspectFormat.percent(rate.interval95.upperBound))"
    }

    static func comparisonText(_ comparison: ForecastBaselineComparison) -> String {
        switch comparison {
        case .better: "预报更好（配对 p < 0.05）"
        case .indistinguishable: "预报略高、还分不开"
        case .notBetter: "预报不比它好"
        }
    }

    static func metricsLine(_ metrics: ForecastCalibration.Metrics) -> String {
        "- 睡足日白天（起床后 \(InspectFormat.number(ForecastCalibration.daytimeWindow / 3_600, 0)) h）入雨 \(rateText(metrics.restedDaytimeRainRate))、起床 30 分钟内即雨 \(rateText(metrics.restedWakeRainRate))；"
            + "欠觉日白天入雨 \(rateText(metrics.deprivedDaytimeRainRate))；全部日子白天入雨 \(rateText(metrics.daytimeRainRate))、"
            + "清醒期任何时候入雨 \(rateText(metrics.anyRainRate))。"
    }

    static func rateText(_ rate: Double?) -> String {
        rate.map(InspectFormat.percent) ?? "—"
    }

    // MARK: - 扫描

    static func sweepLines(days: [ForecastCalibration.DayInput]) -> [String] {
        var lines = [
            "#### 常量敏感度（一次只动一个，其余取初值；★ = 当前值）",
            "",
        ]
        var table = MarkdownTable(["常量", "取值", "睡足日白天入雨", "睡足日起床即雨", "欠觉日白天入雨", "任何时候入雨", "判定"])
        var conclusions: [String] = []
        for parameter in ForecastCalibration.sweepParameters {
            let results = ForecastCalibration.sweep(parameter, days: days)
            for result in results {
                let isCurrent = abs(result.value - parameter.current) < 1e-9
                let metrics = result.metrics
                table.append([
                    parameter.name,
                    InspectFormat.number(result.value, parameter.digits) + (isCurrent ? " ★" : ""),
                    rateText(metrics.restedDaytimeRainRate),
                    rateText(metrics.restedWakeRainRate),
                    rateText(metrics.deprivedDaytimeRainRate),
                    rateText(metrics.anyRainRate),
                    metrics.flags.isEmpty ? "" : metrics.flags.joined(separator: "；"),
                ])
            }
            conclusions.append(conclusion(parameter, results: results))
        }
        lines.append(table.render())
        lines.append("")
        lines.append("结论（在该用户的真实睡眠上）：")
        lines.append(contentsOf: conclusions)
        return lines
    }

    static func conclusion(
        _ parameter: ForecastCalibration.SweepParameter, results: [(value: Double, metrics: ForecastCalibration.Metrics)]
    ) -> String {
        let format = { (value: Double) in InspectFormat.number(value, parameter.digits) }
        let tooMuch = results.filter(\.metrics.tooMuchRain).map { format($0.value) }
        let never = results.filter(\.metrics.neverRains).map { format($0.value) }
        let tooLittle = results.filter(\.metrics.tooLittleRain).map { format($0.value) }
        let current = results.first { abs($0.value - parameter.current) < 1e-9 }
        var text = "- \(parameter.name)：当前 \(format(parameter.current))"
        if let current, !current.metrics.flags.isEmpty {
            text += "（⚠ " + current.metrics.flags.joined(separator: "；") + "）"
        }
        text += "；雨过多的取值 " + (tooMuch.isEmpty ? "无" : tooMuch.joined(separator: "、"))
        text += "；雨偏少的取值 " + (tooLittle.isEmpty ? "无" : tooLittle.joined(separator: "、"))
        text += "；从不出现的取值 " + (never.isEmpty ? "无" : never.joined(separator: "、")) + "。"
        return text
    }

    // MARK: - 逐日表

    static func dayTable(days: [ForecastCalibration.DayInput], outcomes: [ForecastCalibration.DayOutcome]) -> MarkdownTable {
        var table = MarkdownTable(["夜", "在床（h）", "TST（h）", "起床", "S₀", "首次入雨（起床后）", "白天雨（分钟）", "晴 / 多云 / 雨（分钟）", "时刻表"])
        for (day, outcome) in zip(days, outcomes) {
            let offset = day.row.timezoneOffset
            let wake = day.inputs.wakeTime
            table.append([
                EngineReplaySection.nightLabel(day.row),
                InspectFormat.hours(day.inBed),
                day.row.totalSleepTime.map(InspectFormat.hours) ?? "—",
                InspectFormat.clock(wake, offset: offset),
                InspectFormat.number(outcome.s0, 3),
                outcome.firstRain.map { "\(InspectFormat.clock($0, offset: offset))（+\(InspectFormat.duration($0.timeIntervalSince(wake)))）" } ?? "—",
                InspectFormat.number(outcome.daytimeRainMinutes, 0),
                "\(InspectFormat.number(outcome.clearMinutes, 0)) / \(InspectFormat.number(outcome.cloudyMinutes, 0)) / \(InspectFormat.number(outcome.rainMinutes, 0))",
                outcome.transitions.map { "\(InspectFormat.clock($0.at, offset: offset)) \(weatherName($0.weather))" }.joined(separator: " → "),
            ])
        }
        return table
    }

    static func weatherName(_ weather: Weather) -> String {
        switch weather {
        case .clear: "晴"
        case .cloudy: "多云"
        case .rain: "雨"
        }
    }

    // MARK: - 活动识别

    /// 库里没有日内桶：说明需要什么数据、怎么采。
    static func activityRecognitionLines() -> [String] {
        let baseline = SceneConstants.Activity.Baseline.self
        return [
            "### 6b. 活动识别（静坐 / 走路 / 运动）",
            "",
            "**库里没有可用的材料。** 活动识别（`SceneEngine.ActivityRecognizer`，规格 10.4）逐桶吃 5 分钟 `ActivityBucket`（Apple Watch 心率桶均值 + 步数桶求和），"
                + "这些桶在手机上由 `HealthKitSource.intradayBuckets` 现查现用、**不落库**；库里只有每个白天的 Apple 日聚合（整段步数与心率桶**个数**），"
                + "识别状态本身存在 App Group 的 UserDefaults 里。所以这一节在 Mac 上没法重放。",
            "",
            "校准需要的数据：",
            "- **日内桶**：≥ \(baseline.windowDays) 天、白天全时段的 5 分钟桶（起点、步数和、心率均值；无样本记为缺失而非 0）——"
                + "基线 = 近 \(baseline.windowDays) 天（不足退 \(baseline.fallbackWindowDays) 天）静止桶（步数 = 0 且有心率）的心率中位数，至少 \(baseline.windowMinimumBuckets) 个桶；",
            "- **真值标签**：同一时段的锻炼起止（HealthKit `HKWorkout`，含类型——间歇类运动的退出宽限不同）与几段人工记下的「静坐 / 散步」起止，"
                + "用来算三态的混淆矩阵与「运动结束」判定的时延；",
            "- **同步延迟**：`docs/field-validation.md` 第 12 项（心率 / 步数样本到手机的延迟）——延迟决定「最近 15 分钟无心率 → 未知」会不会误触发。",
            "",
            "怎么采（二选一）：",
            "1. **健康 app 导出**（不改代码）：iPhone「健康」→ 右上角头像 →「导出所有健康数据」，AirDrop 到这台 Mac 解压；`apple_health_export/export.xml` 里的 "
                + "`HKQuantityTypeIdentifierHeartRate`、`HKQuantityTypeIdentifierStepCount`（按 `sourceName` 只留 Apple Watch）与 `Workout` 记录就是全部原料，"
                + "按 5 分钟分桶即得 `ActivityBucket`。导出文件含全部健康数据，只在本机处理、用完即删。",
            "2. **调试构建里落一份桶**：在 DEBUG 构建的调试页加一个「导出近 14 天日内桶」按钮，把 `HealthKitSource.intradayBuckets` 的结果写成 JSON 放进 "
                + "App Group 容器（例如 `VitalsStore/intraday-buckets.json`），再用 `tools/pull-device-store.sh` 同一条 `devicectl` 命令拷下来。"
                + "这条路给的桶与手机上识别器吃的完全同口径（同一来源谓词、同一分桶），是校准的首选；需要先加这个按钮（本工具没有加）。",
        ]
    }
}
