import Foundation
import Ingestion
import VitalsCore

/// 第 11 节「跨源偏移与白天心率」（阶段 7 计划第 2 节表；Task 5 建、Task 13 补白天零步心率）。
///
/// 跨源静息心率：库里全部行与 Apple 日聚合、设置里的换设备日期（建行时标 `hardwareChanged`）作重起点，跑与手机上 `EngineService`
/// 同一个纯函数 `CrossSourceRHRCheck.timeline`（裁定 R-P7-22），列学到的偏移、带宽、学习期是否结束、shifted 天数占比
///（校准清单第 58 条、实机第 29 项要读的量）。只列偏移与比例，不列逐日的心率。
enum CrossSourceSection {

    static let title = "## 11. 跨源偏移与白天心率"

    /// 一段历史的摘要（纯值，测试直接构造输入）。
    struct Summary: Equatable {
        let days: Int
        let firstDate: String?
        let lastDate: String?
        let appleDays: Int
        let whoopDays: Int
        let differenceDays: Int
        let restarts: [String]
        let latest: CrossSourceRHRStatus?
        /// 第一次学完的那天（学完即 `offset != nil` 的第一天）；还没学完 nil。
        let firstLearnedDate: String?
        let shiftedDays: Int
        let shiftedSegments: Int
        let relearnings: Int
    }

    static func summary(days: [CrossSourceRHRDay], restarts: [String]) -> Summary {
        let timeline = CrossSourceRHRCheck.timeline(days: days, restarts: restarts)
        let differences = CrossSourceRHRCheck.differences(days: days, restarts: restarts)
        let kinds = timeline.map(\.state.kind)
        let shifted = kinds.map { $0 == .shifted }
        return Summary(
            days: days.count,
            firstDate: days.first?.date,
            lastDate: days.last?.date,
            appleDays: days.filter { $0.apple != nil }.count,
            whoopDays: days.filter { $0.whoop != nil }.count,
            differenceDays: differences.compactMap { $0 }.count,
            restarts: restarts,
            latest: timeline.last,
            firstLearnedDate: timeline.first { $0.offset != nil }?.latestDate,
            shiftedDays: shifted.filter { $0 }.count,
            shiftedSegments: zip([false] + shifted, shifted).filter { !$0 && $1 }.count,
            relearnings: zip([CrossSourceRHRState.Kind.learning] + kinds, kinds).filter { $0 != .relearning && $1 == .relearning }.count
        )
    }

    static func render(_ analysis: InspectAnalysis) -> String {
        let days = CrossSourceRHRCheck.days(
            rows: analysis.rows, appleDailies: InspectAnalysis.dailiesByCycle(analysis.dataset.appleDailies)
        )
        let restarts = CrossSourceRHRCheck.restartDays(rows: analysis.rows)
        return ([title, ""] + lines(summary(days: days, restarts: restarts))).joined(separator: "\n")
    }

    static func lines(_ summary: Summary) -> [String] {
        var lines = ["### 跨源静息心率：个人偏移（`CrossSourceRHRCheck`，裁定 R-P7-22）", ""]
        guard summary.days > 0, let first = summary.firstDate, let last = summary.lastDate else {
            lines.append("没有行。")
            return lines
        }
        func share(_ count: Int) -> String {
            InspectFormat.percent(Double(count) / Double(max(summary.days, 1)))
        }
        lines.append(
            "- 日历日 \(summary.days) 天（\(first) – \(last)）：Apple 日间 RHR 有值 \(share(summary.appleDays))、"
                + "WHOOP 睡眠 RHR 有值 \(share(summary.whoopDays))、D_d（28 日窗两源各 ≥ \(CrossSourceRHRCheck.minimumPerSource) 个值）"
                + "有值 \(share(summary.differenceDays))。"
        )
        lines.append(
            "- 重起点（换设备）：" + (summary.restarts.isEmpty ? "无" : summary.restarts.joined(separator: "、")) + "。"
        )
        lines.append(
            "- 学习期：" + (summary.firstLearnedDate.map { "已结束（第一次学完于 \($0)）" }
                ?? "未结束（需重起点起满 \(CrossSourceRHRCheck.learningDays) 个日历日、窗内 ≥ \(CrossSourceRHRCheck.minimumLearningDifferences) 个 D_d）")
                + "。"
        )
        if let latest = summary.latest {
            lines.append("- 当前状态：" + stateText(latest.state) + "。")
            if let offset = latest.offset, let band = latest.band {
                let half = (band.upperBound - band.lowerBound) / 2
                let floor = CrossSourceRHRTuning.production.bandFloor
                lines.append(
                    "- 学到的偏移（Apple 日间 − WHOOP 睡眠）：\(InspectFormat.number(offset, 1)) bpm；带 "
                        + "[\(InspectFormat.number(band.lowerBound, 1)), \(InspectFormat.number(band.upperBound, 1))]，半宽 "
                        + "\(InspectFormat.number(half, 1))（\(abs(half - floor) < 1e-9 ? "取下限 \(InspectFormat.number(floor, 0))" : "3 × 1.4826 × MAD")）；"
                        + "异常偏移（[\(InspectFormat.number(CrossSourceRHRCheck.usualOffsetRange.lowerBound, 0)), "
                        + "\(InspectFormat.number(CrossSourceRHRCheck.usualOffsetRange.upperBound, 0))] 之外）："
                        + "\(InspectFormat.yesNo(latest.unusualOffset))。"
                )
            }
        }
        lines.append(
            "- 全部历史里 shifted（抑制 RHR 推送）的天：\(share(summary.shiftedDays))（\(summary.shiftedSegments) 段）；"
                + "重学 \(summary.relearnings) 次。校准清单第 58 条：shifted > 10% 的天且无设备更换 → 带宽改 max(6, 3.5s)。"
        )
        lines.append("")
        lines.append("### 白天零步心率")
        lines.append("")
        lines.append("引擎还不读（「只确认」通道由 Task 13 回放达标才采纳）；零步心率有值的天数见第 1 节「Apple 日聚合」一行。")
        return lines
    }

    static func stateText(_ state: CrossSourceRHRState) -> String {
        switch state {
        case .learning(let count):
            "学习中（学习窗里 \(count) 个 D_d）"
        case .consistent:
            "一致"
        case .shifted(let since, _, _, let recentMedian):
            "**偏移变了**（自 \(since)，最近 14 天 D_d 中位 \(InspectFormat.number(recentMedian, 1)) bpm；RHR 急性推送被抑制）"
        case .relearning(let since):
            "重学中（自 \(since)，不抑制）"
        }
    }
}
