import Foundation
import SceneEngine
import VitalsCore

/// 第 6 节「精神预报与活动识别的校准材料」：真实睡眠上的逐日天气时刻表摘要、五类常量的敏感度扫描（`ForecastCalibration`），
/// 以及活动识别缺什么数据、怎么采。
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
                    + "τ_r \(InspectFormat.number(ForecastParameters.initial.tauRiseHours, 1)) h、τ_d \(InspectFormat.number(ForecastParameters.initial.tauDecayHours, 1)) h）"
                    + "下 \(days.count) 天：睡足日（在床 ≥ \(InspectFormat.number(ForecastCalibration.restedInBedHours, 1)) h）\(metrics.restedDays) 天、"
                    + "欠觉日（< \(InspectFormat.number(ForecastCalibration.deprivedInBedHours, 1)) h）\(metrics.deprivedDays) 天。"
                    + "库里没有锻炼记录，E 项恒为 0。"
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
        lines.append(contentsOf: activityRecognitionLines())
        return lines.joined(separator: "\n")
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
