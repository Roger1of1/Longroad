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
