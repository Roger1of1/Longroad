import Foundation
import VitalsCore

/// 日聚合重读的断点（`BackfillProgress.appleSourceCursor`、`appleFieldsCursor`）：已重读的目标里按（窗起点, 周期号）排最后的那一个。
/// 目标按同一顺序排（`BackfillPlanner.appleSourceTargets` / `appleFieldsTargets`），下一次只取严格排在它之后的——锁屏打断之后接着读，不从头再来。
public struct BackfillDailyCursor: Sendable, Equatable, Codable {
    public let windowStart: Date
    public let cycleID: String

    public init(windowStart: Date, cycleID: CycleID) {
        self.windowStart = windowStart
        self.cycleID = cycleID.rawValue
    }

    /// （窗起点, 周期号）严格排在断点之后。
    public func precedes(windowStart start: Date, cycleID other: CycleID) -> Bool {
        (windowStart, cycleID) < (start, other.rawValue)
    }
}
