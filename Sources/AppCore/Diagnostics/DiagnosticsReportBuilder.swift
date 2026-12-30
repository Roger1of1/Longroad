import Foundation
import HealthKitSource
import Ingestion

/// 用户主动分享的脱敏诊断报告（阶段 5 C 线，TestFlight / 客服用）：`DiagnosticsInputs` → Markdown 纯文本。纯函数，不读库、不读时钟、
/// 不联网——生成与分享只在用户显式操作时发生（设置数据页的「分享运行报告」，`DiagnosticsModel`），本 app 不上传任何东西。
///
/// **只取白名单字段**：版本号、机型与系统版本、计数、枚举的原始值、当地日。明确不出现的：任何健康数值（引擎输出、结算、原始观测一概
/// 不读）、细于「日」的时刻（闸的截止、上次轮询、回填窗口的时刻）、任何标识符（周期号、睡眠号、WHOOP 用户号、令牌、回填游标、
/// 回填停在哪个周期）、任何自由文本（降级的 reason、回填的问题详情、MetricKit 的终止原因与调用栈）。事件种类与降级 key 是代码里的
/// 标识，长得不像标识的归到 `(other)`。最后整篇过一遍 `DiagnosticsRedactor`，替换数写在末尾（正常为 0）。
/// Since research PR-3 the report also counts the notifications sent per local month (strain alerts and weekly summaries,
/// `NotificationMonthCounts`), so it says so wherever it is described (its header line, Settings, the privacy policy, the
/// support page; 1 November 2026): no health readings, but those counts.
///
/// Since 29 December 2026 it says what became of each moving widget's last timeline (`MovingWidgetReportRow`): counts, never what the figure
/// does.
///
/// Research BG-1 (1 November 2026) adds the background refresh's latest runs and the HealthKit observer deliveries. A run
/// shows its start as its local day only; its other times are durations (the delay after the requested earliest begin date,
/// the time used, the time until the system's expiration handler), never a time of day.
///
/// 报告用英文（给客服与开发者看，不是界面文案，不走本地化）。
public enum DiagnosticsReportBuilder {

    public static func markdown(_ inputs: DiagnosticsInputs) -> String {
        var lines: [String] = []
        let env = inputs.environment
        lines.append("# Longroad diagnostics (redacted)")
        lines.append("")
        lines.append("- Generated on: \(safe(inputs.generatedOn))")
        lines.append("- App: \(safe(env.appVersion)) (build \(safe(env.buildNumber)))")
        lines.append("- Device: \(safe(env.deviceModel)), \(safe(env.osVersion))")
        let versions = inputs.versions.keys.sorted().map { "\(identifier($0)) \(safe(inputs.versions[$0] ?? ""))" }
        lines.append("- Components: " + (versions + ["Schema \(safe(inputs.schemaVersion))"]).joined(separator: ", "))
        lines.append("- Contains no health readings, no identifiers and no times finer than a day. "
            + "It does count the strain alerts and weekly summaries sent each month.")

        lines += section("Events by kind", table(["kind", "count"], counted(inputs.eventCounts)))
        lines += section("Degradation keys", table(["key", "count"], counted(inputs.degradationKeys)))
        let settlements = inputs.settlementOutcomes.keys.sorted().map { key in
            [identifier(key.trigger), identifier(key.outcome), String(inputs.settlementOutcomes[key] ?? 0)]
        }
        lines += section("Settlements", table(["trigger", "outcome", "count"], settlements))
        // D10: failures are recorded at most once per error type and local day, so the count is days.
        lines += section("Settlement failures (days per error type)", table(["error", "days"], counted(inputs.settlementFailures)))
        if inputs.includesWhoop {
            lines += section("WHOOP requests", whoop(inputs))
        }
        lines += section("First-launch backfill", backfill(inputs.backfill))
        lines += section("Background refresh", backgroundRefresh(inputs.backgroundRefresh))
        lines += section(
            "HealthKit observer deliveries (last \(AppCoreConstants.Diagnostics.observerDeliveryDays) days)",
            observerDeliveries(inputs.observerDeliveries)
        )
        lines += section(
            "Notifications sent (latest \(AppCoreConstants.Diagnostics.notificationMonths) months with any)",
            notifications(inputs.notificationMonths)
        )
        lines += section("Moving widgets (the last timeline of each)", movingWidgets(inputs.movingWidgets))
        lines += section("Pipeline gate (since launch)", inputs.pipeline.map { gate in
            [
                "- Generations issued: \(gate.generationsIssued), handover waits: \(gate.handoverWaits), "
                    + "handover timeouts: \(gate.handoverTimeouts), superseded entries: \(gate.supersededEntries)",
            ]
        } ?? ["- Not available"])
        lines += section(
            "MetricKit (latest \(inputs.metricKit.count) of \(inputs.metricKitStored) stored)", metricKit(inputs.metricKit)
        )
        lines += section("HealthKit sources (days with samples, last 7)", healthSources(inputs.healthSources))

        let (text, redactions) = DiagnosticsRedactor.redact(lines.joined(separator: "\n"))
        return text + "\n\n---\nRedactions applied: \(redactions)\n"
    }

    // MARK: - 各节

    /// The lifetime counts, then over the kept runs (research BG-1): expirations, runs short of time, the time used and the delay
    /// after the request (median and longest), the steps that lacked time, and the latest runs one by one, newest first.
    private static func backgroundRefresh(_ stats: BackgroundRefreshStats) -> [String] {
        var lines = [
            "- Runs: \(stats.runs), succeeded: \(stats.succeeded), failed: \(stats.failed), "
                + "unfinished (expired or killed): \(stats.unfinished)",
            "- Expired (the system's expiration handler): \(stats.expired)",
            "- Last run on: \(stats.lastRunDay.map(safe) ?? "never")",
        ]
        let runs = stats.recent
        guard !runs.isEmpty else { return lines }
        let short = runs.filter { !$0.skipped.isEmpty || !$0.pastLimit.isEmpty }.count
        lines.append(
            "- Kept runs: \(runs.count) (at most \(AppCoreConstants.Diagnostics.backgroundRunsKept)), "
                + "expired: \(runs.filter(\.expired).count), short of time: \(short)"
        )
        let used = runs.compactMap(\.secondsUsed).sorted()
        let delays = runs.compactMap(\.afterRequest).sorted()
        lines.append(
            "- Time used: median \(duration(median(used))), longest \(duration(used.last)); "
                + "after the requested start: median \(duration(median(delays))), longest \(duration(delays.last))"
        )
        var skipped: [String: Int] = [:]
        var pastLimit: [String: Int] = [:]
        for run in runs {
            for step in run.skipped { skipped[identifier(step), default: 0] += 1 }
            for step in run.pastLimit { pastLimit[identifier(step), default: 0] += 1 }
        }
        let shortSteps = Set(skipped.keys).union(pastLimit.keys).sorted()
        if !shortSteps.isEmpty {
            lines += ["", "Steps short of time (kept runs):", ""]
            lines += table(["step", "skipped", "past limit"], shortSteps.map { step in
                [step, String(skipped[step] ?? 0), String(pastLimit[step] ?? 0)]
            })
        }
        let latest = runs.suffix(AppCoreConstants.Diagnostics.reportedBackgroundRuns).reversed()
        lines += ["", "Latest runs (newest first):", ""]
        lines += table(
            ["day", "after request", "used", "ending", "expired after", "skipped", "past limit"],
            latest.map { run in
                [
                    safe(run.day), duration(run.afterRequest), duration(run.secondsUsed), run.ending.map(identifier) ?? "unfinished",
                    duration(run.expiredAfter), steps(run.skipped), steps(run.pastLimit),
                ]
            }
        )
        return lines
    }

    /// Step names as identifiers, comma-separated; none is "-".
    private static func steps(_ names: [String]) -> String {
        names.isEmpty ? "-" : names.map(identifier).joined(separator: ", ")
    }

    /// The middle value of sorted `values` (the mean of the two middle ones for an even count); nil when empty.
    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let middle = values.count / 2
        return values.count.isMultiple(of: 2) ? (values[middle - 1] + values[middle]) / 2 : values[middle]
    }

    /// Per type over the kept days (research BG-1): days with deliveries, deliveries, the most in one day.
    private static func observerDeliveries(_ counts: ObserverDeliveryCounts) -> [String] {
        let summaries = counts.perType
        guard !summaries.isEmpty else { return ["- None recorded"] }
        var merged: [String: ObserverDeliveryCounts.TypeSummary] = [:]
        for summary in summaries {
            let type = identifier(summary.type)
            guard var known = merged[type] else {
                merged[type] = summary
                continue
            }
            // Two raw types that are not identifiers both show as (other): their numbers add up.
            known.days += summary.days
            known.deliveries += summary.deliveries
            known.mostInADay = max(known.mostInADay, summary.mostInADay)
            merged[type] = known
        }
        return table(["type", "days", "deliveries", "most in a day"], merged.keys.sorted().map { type in
            let summary = merged[type]
            return [type, String(summary?.days ?? 0), String(summary?.deliveries ?? 0), String(summary?.mostInADay ?? 0)]
        })
    }

    /// Research PR-3: per local month, the acute alerts (first pushes and escalations) and the weekly summaries, then the totals
    /// beside the replay's budget for a person with nothing going on (spec 7.1, R-P7-I20: red events ≤ 3.0 and pushes ≤ 6.0 a
    /// person-year). Real use includes true alerts, so the budget only flags a rate far above it.
    private static func notifications(_ counts: NotificationMonthCounts?) -> [String] {
        guard let counts else { return ["- Not available"] }
        guard !counts.months.isEmpty else { return ["- None sent"] }
        let rows: [[String]] = counts.months.keys.sorted().map { month in
            let kinds = counts.months[month] ?? [:]
            return [
                safe(month), String(kinds[.acuteInitial] ?? 0), String(kinds[.acuteEscalation] ?? 0), String(kinds[.weekly] ?? 0),
            ]
        }
        let acute = counts.total([.acuteInitial])
        let pushes = counts.total([.acuteInitial, .acuteEscalation, .weekly])
        return table(["month", "acute first", "acute escalation", "weekly"], rows) + [
            "",
            "- Over these \(counts.months.count) months: acute alerts \(acute), notifications in all \(pushes). Replay budget for a "
                + "person with nothing going on: red events at most 3.0 and pushes at most 6.0 a person-year.",
        ]
    }

    /// 29 December 2026: a phone that did not draw a timeline to its end goes on showing what was there before, and the widget cannot tell. With
    /// none listed, no moving widget has been asked for a timeline since this version was installed.
    private static func movingWidgets(_ rows: [MovingWidgetReportRow]) -> [String] {
        table(["widget", "build", "day", "given", "entries", "drawn", "to its end", "texts", "figure"], rows.map { row in
            [
                identifier(row.widget), safe(row.build), safe(row.day), safe(row.weight), String(row.entries), String(row.drawn),
                row.isDrawnWhole ? "yes" : "no", String(row.texts), row.still.map(safe) ?? "moves",
            ]
        })
    }

    /// 实地核对 1：每个量的每个来源——脱敏写法（`SourceAllowlist.redactedBundle`：没有设备 UUID、没有第三方 app 名）、分类、进不进白名单、
    /// 型号标识与 `HKDevice.model`、近 7 天有样本的天数。都过 `safe` / `identifier`。
    private static func healthSources(_ rows: [HealthSourceReportRow]?) -> [String] {
        guard let rows else { return ["- Not available"] }
        return table(
            ["quantity", "source", "category", "allowed", "productType", "model", "days"],
            rows.map { row in
                [
                    identifier(row.quantity.rawValue), sourceLabel(row.source), identifier(row.category.rawValue),
                    row.isAllowed ? "yes" : "no", row.productType.map(safe) ?? "-", row.deviceModel.map(safe) ?? "-",
                    row.daysWithSamples.map(String.init) ?? "-",
                ]
            }
        )
    }

    /// 来源写法只认 `SourceAllowlist.redactedBundle` 给得出的几种，别的一律 `(other)`。
    private static func sourceLabel(_ raw: String) -> String {
        let known = [
            SourceAllowlist.redactedBundle(SourceAllowlist.appleDevicePrefix), SourceAllowlist.healthAppBundle,
            SourceAllowlist.whoopBundle, SourceAllowlist.redactedBundle(""),
        ]
        guard known.contains(raw) || raw.hasPrefix(SourceAllowlist.whoopPrefix) else { return "(other)" }
        return raw.replacingOccurrences(of: "<", with: "(").replacingOccurrences(of: ">", with: ")")
    }

    private static func whoop(_ inputs: DiagnosticsInputs) -> [String] {
        var lines: [String] = []
        if let budget = inputs.requestBudget {
            lines.append(
                "- Today (\(safe(budget.dayKey))): \(budget.requests) of \(WhoopRequestBudget.dailyLimit) budgeted requests, "
                    + "recovery refetches \(budget.recoveryRefetches)"
            )
        } else {
            lines.append("- Today: no requests recorded")
        }
        guard let traffic = inputs.traffic else {
            lines.append("- Traffic control: not configured")
            return lines
        }
        let reason = traffic.gateReason.map { " (\($0.rawValue))" } ?? ""
        lines.append("- Backoff gate: \(inputs.gateClosed ? "closed" + reason : "open"), consecutive failures: \(traffic.consecutiveFailures)")
        lines.append(
            "- 429 responses: \(traffic.rateLimitedResponses) on \(traffic.rateLimitedDays.count) days"
                + (traffic.rateLimitedDays.last.map { " (last on \(safe($0)))" } ?? "")
                + ", 5xx responses: \(traffic.serverErrorResponses), inline retries: \(traffic.inlineRetries)"
        )
        lines.append(
            "- Proactive gates (quota exhausted): \(traffic.proactiveGates), triggers skipped while gated: \(traffic.skippedWhileGated), "
                + "skipped by poll policy: \(traffic.skippedByPollPolicy)"
        )
        lines.append(
            "- Last X-RateLimit-Remaining: \(traffic.lastRemaining.map(String.init) ?? "unknown"), "
                + "limit policy: \(traffic.limitPolicy.map(limitPolicy) ?? "unknown")"
        )
        return lines
    }

    private static func backfill(_ progress: BackfillProgress?) -> [String] {
        guard let progress else { return ["- Not started"] }
        let beforeAuthorized = progress.dailiesBeforeAuthorizedHistory.map { ", before authorized history \($0)" } ?? ""
        var lines = [
            "- Phase: \(progress.phase.rawValue), runs: \(progress.runs), requests used: \(progress.requestsUsed), "
                + "failure streak: \(progress.failureStreak), last issue: \(progress.issue?.rawValue ?? "none")",
            "- Daily aggregates: ingested \(progress.dailiesIngested), unavailable \(progress.dailiesUnavailable), "
                + "failed \(progress.dailiesFailed)" + beforeAuthorized,
        ]
        // 有限历史（iOS 27，裁定 R-P7-I17）：只到日，不到时刻。
        if let since = progress.authorizedHistorySince {
            lines.append("- Health history: limited, readable from \(since.formatted(.iso8601.year().month().day()))")
        }
        var resources: [(String, BackfillResourceProgress)] = [
            ("sleeps", progress.sleeps), ("recoveries", progress.recoveries), ("cycles", progress.cycles),
        ]
        if let workouts = progress.workouts { resources.append(("workouts", workouts)) }
        lines += table(["resource", "pages", "records", "done", "truncated"], resources.map { name, state in
            [name, String(state.pages), String(state.records), state.isDone ? "yes" : "no", state.isTruncated ? "yes" : "no"]
        })
        return lines
    }

    private static func metricKit(_ summaries: [MetricKitPayloadSummary]) -> [String] {
        guard !summaries.isEmpty else { return ["- No payloads stored"] }
        return payloadTable(summaries) + energy(summaries)
    }

    private static func payloadTable(_ summaries: [MetricKitPayloadSummary]) -> [String] {
        table(
            ["received on", "kind", "app", "crashes", "hangs", "cpu", "disk writes", "launch", "exits (fg / bg, abnormal)", "hang samples"],
            summaries.map { summary in
                [
                    safe(summary.receivedOn), summary.kind.rawValue,
                    [summary.appVersion, summary.appBuild].compactMap { $0 }.map(safe).joined(separator: " "),
                    crashes(summary), String(summary.hangs), String(summary.cpuExceptions), String(summary.diskWriteExceptions),
                    String(summary.launchDiagnostics),
                    "\(abnormalExits(summary.foregroundExits)) / \(abnormalExits(summary.backgroundExits))",
                    String(summary.hangHistogramCount),
                ]
            }
        )
    }

    /// 耗电：每份带 `MetricKitEnergy` 的指标载荷一行（CPU、GPU、前后台时长、峰值内存、写盘），再按名字合计本 app 的重活计时。
    private static func energy(_ summaries: [MetricKitPayloadSummary]) -> [String] {
        let days = summaries.compactMap { summary in summary.energy.map { (summary.receivedOn, $0) } }
        guard !days.isEmpty else { return [] }
        var lines = ["", "Energy (from metric payloads):", ""]
        lines += table(["received on", "cpu", "gpu", "foreground", "background", "peak memory", "disk writes"], days.map { day, energy in
            [
                safe(day), duration(energy.cpuSeconds), duration(energy.gpuSeconds), duration(energy.foregroundSeconds),
                duration(energy.backgroundSeconds), megabytes(energy.peakMemoryMegabytes), megabytes(energy.logicalWritesMegabytes),
            ]
        })
        var counts: [String: Int] = [:]
        var cpu: [String: Double] = [:]
        for (_, energy) in days {
            for signpost in energy.signposts {
                counts[signpost.name, default: 0] += signpost.count
                if let seconds = signpost.cpuSeconds { cpu[signpost.name, default: 0] += seconds }
            }
        }
        if !counts.isEmpty {
            lines += ["", "Work intervals (signposts, summed):", ""]
            lines += table(["work", "count", "cpu"], counts.keys.sorted().map { name in
                [identifier(name), String(counts[name] ?? 0), duration(cpu[name])]
            })
        }
        return lines
    }

    /// 时长：< 10 s 一位小数，< 2 min 整秒，< 2 h 一位小数的分钟，再长一位小数的小时；没有为「-」。
    static func duration(_ seconds: Double?) -> String {
        guard let seconds else { return "-" }
        switch seconds {
        case ..<10: return String(format: "%.1f s", seconds)
        case ..<120: return "\(Int(seconds.rounded())) s"
        case ..<7_200: return String(format: "%.1f min", seconds / 60)
        default: return String(format: "%.1f h", seconds / 3_600)
        }
    }

    /// 兆字节取整；没有为「-」。
    static func megabytes(_ value: Double?) -> String {
        guard let value else { return "-" }
        return "\(Int(value.rounded())) MB"
    }

    // MARK: - 小工具

    private static func section(_ title: String, _ body: [String]) -> [String] {
        ["", "## \(title)", ""] + (body.isEmpty ? ["- None"] : body)
    }

    private static func table(_ header: [String], _ rows: [[String]]) -> [String] {
        guard !rows.isEmpty else { return [] }
        let divider = "|" + Array(repeating: "---", count: header.count).joined(separator: "|") + "|"
        let body: [String] = rows.map { row in "| " + row.joined(separator: " | ") + " |" }
        return ["| " + header.joined(separator: " | ") + " |", divider] + body
    }

    /// 计数表：键按标识清洗（不像标识的并进 `(other)`），按键排序。
    private static func counted(_ counts: [String: Int]) -> [[String]] {
        var merged: [String: Int] = [:]
        for (key, count) in counts { merged[identifier(key), default: 0] += count }
        return merged.keys.sorted().map { [$0, String(merged[$0] ?? 0)] }
    }

    /// 代码里的标识（事件种类、降级 key、触发与结果）：字母开头、字母数字与点、`_`、`-`，≤ 64 个字符；否则 `(other)`。
    static func identifier(_ raw: String) -> String {
        guard let first = raw.first, first.isASCII, first.isLetter, raw.count <= AppCoreConstants.Diagnostics.identifierLength,
              raw.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "_" || $0 == "-") }) else {
            return "(other)"
        }
        return raw
    }

    /// 版本号、日、机型、系统版本这类短文本：只留 ASCII 字母数字与 ` .,()-_`，≤ 48 个字符（管道符、换行进不了表格）。
    private static func safe(_ raw: String) -> String {
        let kept = raw.filter { $0.isASCII && ($0.isLetter || $0.isNumber || " .,()-_".contains($0)) }
        return kept.isEmpty ? "unknown" : String(kept.prefix(48))
    }

    /// `X-RateLimit-Limit`：逗号分开的每一项只认 `<限额>` 或 `<限额>;window=<秒>`（数字 ≤ 6 位），别的项整个丢掉。
    private static func limitPolicy(_ raw: String) -> String {
        let items = raw.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { item in
            let parts = item.split(separator: ";", omittingEmptySubsequences: false)
            func digits(_ text: Substring) -> Bool { !text.isEmpty && text.count <= 6 && text.allSatisfy { $0.isASCII && $0.isNumber } }
            switch parts.count {
            case 1: return digits(parts[0])
            case 2: return digits(parts[0]) && parts[1].hasPrefix("window=") && digits(parts[1].dropFirst("window=".count))
            default: return false
            }
        }
        return items.isEmpty ? "unknown" : items.joined(separator: ", ")
    }

    private static func crashes(_ summary: MetricKitPayloadSummary) -> String {
        guard summary.crashes > 0 else { return "0" }
        let types = summary.crashExceptionTypes.map(String.init).joined(separator: ",")
        let signals = summary.crashSignals.map(String.init).joined(separator: ",")
        return "\(summary.crashes) (exc \(types.isEmpty ? "-" : types); sig \(signals.isEmpty ? "-" : signals))"
    }

    /// 非正常退出之和：MetricKit 退出计数里除 `cumulativeNormalAppExitCount` 之外的各项。
    private static func abnormalExits(_ exits: [String: Int]) -> Int {
        exits.filter { $0.key != "cumulativeNormalAppExitCount" }.values.reduce(0, +)
    }
}
