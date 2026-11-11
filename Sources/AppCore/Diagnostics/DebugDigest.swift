import Foundation
import Ingestion
import SceneEngine
import Storage
import VitalsCore

/// 调试页（仅 DEBUG 构建）的内容：最新结算、最新场景快照的六个参数、最近事件的摘要。纯函数：只做格式化，不读库、不读时钟。
///
/// 数值一律 `FormatStyle`（`en_US_POSIX`、不分组），时刻一律 ISO 8601 带偏移（按传入时区）——调试页的读数要能原样抄进
/// `docs/field-validation.md`，不随设备语言变。
public enum DebugDigest {

    /// 事件摘要的最大字符数（`engineRun` 的 detail 是约 10 KB 的 JSON，调试页只看开头）。
    public static let summaryLimit = 160

    // MARK: - 最新结算

    public static func settlementRows(_ settlement: DailySettlementSnapshot, timeZone: TimeZone) -> [DebugRow] {
        [
            DebugRow(label: "周期", value: settlement.cycleID),
            DebugRow(label: "主睡眠", value: settlement.sleepID),
            DebugRow(label: "结算时刻", value: timestamp(settlement.settledAt, timeZone: timeZone)),
            DebugRow(label: "来源版本戳", value: timestamp(settlement.sourceUpdatedAt, timeZone: timeZone)),
            DebugRow(label: "状态档", value: tierName(settlement.statusTier)),
            DebugRow(label: "临时结算", value: yesNo(settlement.isProvisional)),
            DebugRow(label: "数据质量", value: settlement.dataQuality.rawValue),
            DebugRow(label: "上下文标签", value: settlement.contextLabels.isEmpty ? "—" : settlement.contextLabels.joined(separator: ", ")),
            DebugRow(
                label: "微生命",
                value: "\(number(settlement.microlives, 2)) [\(number(settlement.microlivesLower, 2)), \(number(settlement.microlivesUpper, 2))]"
            ),
            DebugRow(
                label: "微生命分项（睡眠 / 步数）",
                value: "\(number(settlement.microlivesSleepComponent, 2)) / \(number(settlement.microlivesStepsComponent, 2))"
            ),
            DebugRow(label: "年龄 Δ（后验 / 显示）", value: "\(number(settlement.ageDelta, 2)) / \(settlement.ageDisplayDelta.map(String.init) ?? "—")"),
            DebugRow(
                label: "年龄区间（相对实际）",
                value: "[\(number(settlement.baselineAgeLower, 2)), \(number(settlement.baselineAgeUpper, 2))]"
            ),
            DebugRow(label: "年龄行", value: settlement.ageLine),
            DebugRow(label: "校准中", value: yesNo(settlement.ageIsCalibrating)),
            DebugRow(label: "有睡眠记录", value: yesNo(settlement.hasSleepRecord)),
            DebugRow(label: "昨日戴表", value: yesNo(settlement.watchWornYesterday)),
            DebugRow(label: "年龄引擎版本", value: settlement.ageEngineVersion.isEmpty ? "—" : settlement.ageEngineVersion),
        ]
    }

    // MARK: - 最新场景快照（六个参数 + 线稿态）

    public static func sceneRows(_ snapshot: SceneSnapshot, timeZone: TimeZone) -> [DebugRow] {
        let base = snapshot.base
        return [
            DebugRow(label: "生成时刻", value: timestamp(snapshot.generatedAt, timeZone: timeZone)),
            DebugRow(label: "坡度", value: "\(base.slopeTier.rawValue)（\(number(base.slopeDegrees, 0))°）"),
            DebugRow(
                label: "位置 u / 投影 û",
                value: "\(number(base.position, 3)) / \(base.projectedPosition.map { number($0, 3) } ?? "—")"
            ),
            DebugRow(label: "天气", value: base.weather?.rawValue ?? "空白"),
            DebugRow(
                label: "体型 κ / σ / ρ / 拄杖",
                value: "\(number(base.body.spineCurvature, 3)) / \(number(base.body.strideScale, 3)) / "
                    + "\(number(base.body.backpackWeight, 3)) / \(yesNo(base.body.usesCane))"
            ),
            DebugRow(
                label: "精神头 ε / 仰角 / 抬脚 / 步频",
                value: "\(number(base.spirit.eyeBrightness, 2)) / \(number(base.spirit.headPitchDegrees, 0))° / "
                    + "\(number(base.spirit.footLift, 2)) / \(number(base.spirit.cadenceScale, 2))"
            ),
            DebugRow(label: "精神头读数", value: spiritSummary(base.spiritReading, timeZone: timeZone)),
            DebugRow(label: "姿态", value: base.posture.rawValue),
            DebugRow(label: "线稿态", value: sketchNames(base.sketch)),
            DebugRow(label: "不透明度", value: number(base.figureOpacity, 2)),
            DebugRow(label: "字幕", value: base.subtitle.isEmpty ? "—" : base.subtitle),
            DebugRow(label: "天气转换", value: snapshot.weatherTimeline.isEmpty ? "—" : snapshot.weatherTimeline
                .map { "\(clock($0.at, timeZone: timeZone)) \($0.weather.rawValue)" }
                .joined(separator: "，")),
            DebugRow(label: "会话姿态段", value: snapshot.postureTimeline.isEmpty ? "—" : "\(snapshot.postureTimeline.count) 段"),
            DebugRow(label: "场景引擎版本", value: base.sceneVersion),
        ]
    }

    // MARK: - 首次启动回填（规格 11.3）

    /// 调试页的一行回填状态：未开始 / 不需要 / 进行中 x/90（WHOOP 按当前资源的天数，HealthKit 按已落的日聚合数）/ 停下的原因 /
    /// 已完成的摘要。有停下的原因标红（`verdict == false`），完成与不需要标绿，进行中不标。
    public static func backfillRow(_ progress: BackfillProgress?, timeZone: TimeZone) -> DebugRow {
        let label = "首次回填"
        guard let progress else { return DebugRow(label: label, value: "未开始") }
        let days = BackfillPlanner.windowDays
        let requests = "请求 \(progress.requestsUsed)/\(BackfillPlanner.requestAllotment)"
        switch progress.phase {
        case .notNeeded:
            return DebugRow(label: label, value: "不需要（库里已有覆盖近 \(days) 天的历史）", verdict: true)
        case .completed:
            var parts = [
                "已完成",
                "周期 \(progress.cycles.records)",
                "睡眠 \(progress.sleeps.records)（小睡 \(progress.sleeps.naps)）",
                "recovery \(progress.recoveries.records)",
                "锻炼 \(progress[.workouts].records)\(progress.workoutsPending ? "（补拉中）" : "")",
                dailySummary(progress),
                requests,
            ]
            let truncated = BackfillResource.allCases.filter { progress[$0].isTruncated }.map(\.displayName)
            if !truncated.isEmpty { parts.append("截断：\(truncated.joined(separator: "、"))") }
            let elapsed = progress.completedAt.map { $0.timeIntervalSince(progress.startedAt) } ?? 0
            parts.append("用时 \(duration(progress.activeSeconds))（历时 \(duration(elapsed))）")
            return DebugRow(label: label, value: parts.joined(separator: " · "), verdict: true)
        case .whoop, .health, .replay:
            var parts = ["进行中"]
            switch progress.phase {
            case .whoop:
                let resource = progress.currentResource ?? .cycles
                let covered = progress[resource].daysCovered(windowEnd: progress.windowEnd, windowDays: days)
                parts.append("WHOOP \(resource.displayName) \(covered)/\(days) 天")
            case .health:
                parts.append("Apple 日聚合 \(progress.dailiesIngested)/\(days)")
            default:
                parts.append("等待引擎全量重放")
            }
            parts.append(requests)
            if let issue = progress.issue {
                parts.append(issueText(issue, progress: progress, timeZone: timeZone))
            }
            return DebugRow(label: label, value: parts.joined(separator: " · "), verdict: progress.issue == nil ? nil : false)
        }
    }

    private static func dailySummary(_ progress: BackfillProgress) -> String {
        var text = "日聚合 \(progress.dailiesIngested)"
        var notes: [String] = []
        if progress.dailiesUnavailable > 0 { notes.append("不可用 \(progress.dailiesUnavailable)") }
        if progress.dailiesFailed > 0 { notes.append("失败 \(progress.dailiesFailed)") }
        if let skipped = progress.dailiesBeforeAuthorizedHistory, skipped > 0 { notes.append("早于授权起点 \(skipped)") }
        if !notes.isEmpty { text += "（\(notes.joined(separator: "，"))）" }
        return text
    }

    private static func issueText(_ issue: BackfillIssue, progress: BackfillProgress, timeZone: TimeZone) -> String {
        let detail = progress.issueDetail.map { "（\($0)）" } ?? ""
        return switch issue {
        case .whoopRateLimited:
            "暂停：WHOOP 限流" + (progress.pausedUntil.map { "，至 \(clock($0, timeZone: timeZone))" } ?? "")
        case .whoopNotConnected: "暂停：等 WHOOP 连接"
        case .whoopNeedsReauthorization: "暂停：WHOOP 需要重新授权"
        case .whoopTransient: "暂停：WHOOP 请求没得到答复（离线、超时或 5xx），下次触发重试"
        case .whoopRejected: "暂停：WHOOP 拒绝了请求（连续 \(progress.failureStreak) 次），下次触发重试"
        case .healthLocked: "暂停：锁屏读不到 HealthKit，解锁后继续"
        case .healthNotReady: "暂停：HealthKit 来源缓存未就绪"
        case .engineUnavailable: "暂停：档案未就绪，还没有引擎"
        case .replayFailed: "失败：引擎重放失败\(detail)"
        case .storeFailed: "失败：读写库失败\(detail)"
        }
    }

    /// 秒数的粗读法：两分钟内按秒，两小时内按分钟，再长按小时（一位小数）。
    static func duration(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "—" }
        if seconds < 120 { return "\(Int(seconds.rounded())) s" }
        if seconds < 7_200 { return "\(Int((seconds / 60).rounded())) min" }
        return "\(number(seconds / 3_600, 1)) h"
    }

    // MARK: - 事件

    /// `events` 按任意顺序传入；输出最新在前。
    public static func eventRows(_ events: [EventLogSnapshot]) -> [DebugEventRow] {
        events
            .sorted { $0.recordedAt > $1.recordedAt }
            .enumerated()
            .map { index, event in
                DebugEventRow(
                    index: index, recordedAt: event.recordedAt, kind: event.kind, cycleID: event.cycleID,
                    summary: summary(of: event), isDegraded: event.kind == EventLogEntry.degradedKind
                )
            }
    }

    /// 已知种类解码成一句话；其余取 detail 的 UTF-8 开头。
    static func summary(of event: EventLogSnapshot) -> String {
        let decoder = JSONDecoder()
        switch event.kind {
        case EventLogEntry.degradedKind:
            if let detail = try? decoder.decode(DegradationDetail.self, from: event.detail) {
                return truncated("\(detail.key)：\(detail.reason)")
            }
        case SettlementCoordinator.settlementEventKind:
            if let detail = try? decoder.decode(SettlementEvent.self, from: event.detail) {
                return "\(detail.trigger) → \(detail.outcome)"
            }
        case BackfillService.eventKind:
            if let detail = try? decoder.decode(BackfillEvent.self, from: event.detail) {
                // 锻炼（阶段 4 收口）：加锻炼之前落的事件没有这一项，不写。
                let workouts = detail.workouts.map { " · 锻炼 \($0)" } ?? ""
                return "周期 \(detail.cycles) · 睡眠 \(detail.sleeps) · recovery \(detail.recoveries)\(workouts) · 日聚合 \(detail.appleDailies)"
                    + " · 请求 \(detail.requestsUsed)/\(detail.requestAllotment) · 重放到 \(detail.replayedUpTo ?? "—")"
            }
        default:
            break
        }
        return truncated(String(decoding: event.detail, as: UTF8.self))
    }

    // MARK: - 格式化

    static func number(_ value: Double, _ fractionDigits: Int) -> String {
        guard value.isFinite else { return String(describing: value) }
        return value.formatted(
            .number.precision(.fractionLength(fractionDigits)).grouping(.never).locale(Locale(identifier: "en_US_POSIX"))
        )
    }

    static func timestamp(_ date: Date, timeZone: TimeZone) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZoneSeparator: .colon, timeZone: timeZone))
    }

    static func clock(_ date: Date, timeZone: TimeZone) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: timeZone).time(includingFractionalSeconds: false))
    }

    static func yesNo(_ value: Bool) -> String {
        value ? "是" : "否"
    }

    static func tierName(_ raw: Int) -> String {
        guard let tier = StatusTier(rawValue: raw) else { return "未知（\(raw)）" }
        return switch tier {
        case .go: "go"
        case .steady: "steady"
        case .care: "care"
        case .recover: "recover"
        }
    }

    static func sketchNames(_ sketch: SketchFlags) -> String {
        var names: [String] = []
        if sketch.contains(.dashedGround) { names.append("坡面虚线") }
        if sketch.contains(.emptySky) { names.append("天空空白") }
        if sketch.contains(.figureSketch) { names.append("小人线稿") }
        if sketch.contains(.lockedBody) { names.append("体型锁持平") }
        return names.isEmpty ? "无" : names.joined(separator: "、")
    }

    static func truncated(_ text: String) -> String {
        text.count > summaryLimit ? String(text.prefix(summaryLimit)) + "…" : text
    }
}
