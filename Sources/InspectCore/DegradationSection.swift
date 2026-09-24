import Foundation
import ModelEngine
import VitalsCore

/// 第 7 节「降级事件直方图」：按 key 计数，两份并列——库里事件表的 `degraded`（手机上真实落下的，含编排器与 HealthKit 读取层的）
/// 与本次全量重放的 `DailyEngineOutput.degradations`（引擎自己的，逐日一份）。前者是「发生过什么」，后者是「用现在的引擎在全部历史上会报什么」。
enum DegradationSection {

    /// 直方图条的最大宽度（字符）。
    static let barWidth = 30

    /// key → 次数，按次数降序、同次数按 key 升序。
    static func histogram(_ keys: [String]) -> [(key: String, count: Int)] {
        var counts: [String: Int] = [:]
        for key in keys { counts[key, default: 0] += 1 }
        return counts.map { (key: $0.key, count: $0.value) }
            .sorted { ($1.count, $0.key) < ($0.count, $1.key) }
    }

    static func render(_ analysis: InspectAnalysis) -> String {
        var lines = ["## 7. 降级事件直方图", ""]
        let dataset = analysis.dataset
        lines.append("### 库里的 degraded 事件（\(dataset.degradedEvents.count) 条）")
        lines.append("")
        if dataset.undecodableDegradedEvents > 0 {
            lines.append("另有 \(dataset.undecodableDegradedEvents) 条 `detail` 解不开（旧布局或写坏），未计入。")
            lines.append("")
        }
        let offset = CoverageSection.displayOffset(dataset)
        lines.append(contentsOf: block(
            histogram(dataset.degradedEvents.map(\.key)),
            detail: { key in
                let matching = dataset.degradedEvents.filter { $0.key == key }
                guard let first = matching.first, let last = matching.last else { return "" }
                return "\(InspectFormat.date(first.recordedAt, offset: offset)) – \(InspectFormat.date(last.recordedAt, offset: offset))"
            },
            detailHeader: "首末记录日"
        ))
        lines.append("")
        guard let outputs = analysis.outputs else {
            lines.append("### 本次重放的引擎降级")
            lines.append("")
            lines.append("跳过：\(analysis.profileNote)。")
            return lines.joined(separator: "\n")
        }
        let keys = outputs.flatMap { $0.degradations.map(\.key) }
        lines.append("### 本次重放的引擎降级（\(keys.count) 条，\(outputs.count) 天）")
        lines.append("")
        lines.append(contentsOf: block(
            histogram(keys),
            detail: { key in
                let days = outputs.filter { $0.degradations.contains { $0.key == key } }.count
                return "\(days) 天（\(InspectFormat.percent(Double(days) / Double(max(outputs.count, 1))))）"
            },
            detailHeader: "涉及天数"
        ))
        return lines.joined(separator: "\n")
    }

    static func block(
        _ histogram: [(key: String, count: Int)], detail: (String) -> String, detailHeader: String
    ) -> [String] {
        guard let maximum = histogram.first?.count, maximum > 0 else { return ["没有。"] }
        var table = MarkdownTable(["key", "次数", "", detailHeader])
        for entry in histogram {
            let width = max(1, Int((Double(entry.count) / Double(maximum) * Double(barWidth)).rounded()))
            table.append([
                "`\(entry.key)`", String(entry.count), String(repeating: "█", count: width), detail(entry.key),
            ])
        }
        return [table.render()]
    }
}
