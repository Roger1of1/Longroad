import Foundation

/// 首跑「Getting your history」下面那条随回填填满的细线（A11，D-UI-10；调研地图 map-ports-coverage 第 8b 节）。纯函数：只读回填进度记录
/// 里已有的计数，不出数字（线的长短本身是形状；旁白读 `ProgressBucket` 的三档词）。
///
/// 回填三步各占一段（呈现常数，owner 可改）：
/// - 夜间历史（WHOOP 或 Apple 夜，逐页拉睡眠 / recovery / 周期 / 锻炼）→ [0, 0.7]：四类各自已覆盖的天数 / 窗长的平均；
/// - 白天聚合（HealthKit 逐日）→ [0.7, 0.95]：已处理的日子（落库、算不出、读失败都算处理过）/ 窗长，钳到 1；
/// - 全量重放 → 0.95（一次性的一步，没有中间进度）。
/// 三步首尾相接，整条线随回填单调不减。完成或不需要时调用方不画线（这里不收那两个阶段）。
public enum BackfillFill {

    /// 回填进行中的三步（Ingestion `BackfillProgress.Phase` 的 whoop / health / replay；调用方映射，`Readouts/` 不 import Ingestion）。
    public enum Stage: String, Sendable, Equatable, CaseIterable {
        case nightHistory
        case daytimeHistory
        case replay
    }

    /// 夜间历史一步的终点。
    public static let nightHistoryEnd: Double = 0.7
    /// 白天聚合一步的终点（= 重放时的填充）。
    public static let daytimeHistoryEnd: Double = 0.95

    /// `nightDaysCovered`：四类资源各自已覆盖的天数（`BackfillResourceProgress.daysCovered`）；`daytimeDaysProcessed`：白天聚合处理过的日子；
    /// `windowDays`：回填窗长（90）。返回 [0, 1]。
    public static func fraction(stage: Stage, nightDaysCovered: [Int], daytimeDaysProcessed: Int, windowDays: Int) -> Double {
        switch stage {
        case .nightHistory:
            guard !nightDaysCovered.isEmpty else { return 0 }
            let shares = nightDaysCovered.map { share($0, of: windowDays) }
            return nightHistoryEnd * shares.reduce(0, +) / Double(shares.count)
        case .daytimeHistory:
            return nightHistoryEnd + (daytimeHistoryEnd - nightHistoryEnd) * share(daytimeDaysProcessed, of: windowDays)
        case .replay:
            return daytimeHistoryEnd
        }
    }

    /// count / window，钳 [0, 1]；窗长不正按 0。
    static func share(_ count: Int, of window: Int) -> Double {
        guard window > 0 else { return 0 }
        return min(1, max(0, Double(count) / Double(window)))
    }
}
