import Foundation
import Ingestion
import ModelEngine
import Storage

/// `finding` 事件 → 每个 (周期, 层, 指标) 只留最后记录的一版（阶段 5 收口，裁定 R-P5-C6）。
///
/// 为什么：引擎重跑前一天的行时，白天字段第一次补全，同一条发现可能被细化后再落一版（R-P5-C3 只跳过内容完全相同的重复，
/// 细化过的照写）。周报与周动作 W 要的是这条发现的最终版本：两版都当候选会让旧版的幅度、方向参与挑选，旧版也可能把已作废的
/// 判断带进本周。事件只追加、不删，所以「取最后一版」在读的一侧做，与动作决定「同周期多条时最后一条为准」同一口径。
///
/// - 「最后」按记录时刻；同一时刻按事件在输入数组里的先后（库按写入顺序返回），后者为准。
/// - 解不开的事件、层与载荷对不上的（长期层没有 `longTerm`、行为层没有 `behavior`）跳过——下游本来也不会用它们。
/// - 输出保持每组胜出事件在输入里的相对顺序，结果只取决于输入（确定性）。
public enum LatestFindings {
    /// 一条胜出的发现。
    public struct Entry: Sendable, Equatable {
        public let event: EngineFindingEvent
        public let recordedAt: Date
        public let cycleID: String
    }

    /// `decoder`：与写入端相同的日期策略（调用方的 `engineRunDecoder`）。
    public static func reduce(_ events: [EventLogSnapshot], decoder: JSONDecoder) -> [Entry] {
        var winners: [String: (entry: Entry, order: Int)] = [:]
        for (order, event) in events.enumerated() {
            guard let finding = try? decoder.decode(EngineFindingEvent.self, from: event.detail),
                  let key = featureKey(of: finding) else { continue }
            let group = "\(event.cycleID)|\(finding.layer.rawValue)|\(key.rawValue)"
            if let current = winners[group], (current.entry.recordedAt, current.order) > (event.recordedAt, order) { continue }
            winners[group] = (Entry(event: finding, recordedAt: event.recordedAt, cycleID: event.cycleID), order)
        }
        return winners.values.sorted { $0.order < $1.order }.map(\.entry)
    }

    /// 发现针对的指标；层与载荷对不上时 nil。
    static func featureKey(of finding: EngineFindingEvent) -> FeatureKey? {
        switch finding.layer {
        case .longTerm: finding.longTerm?.key
        case .behavior: finding.behavior?.key
        }
    }
}
