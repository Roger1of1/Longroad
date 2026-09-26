import Foundation
import Ingestion

/// W2 表的一行（阶段 7 Task 15，执行口径见计划 T15、裁定 R-P7-H8）：现行（三个标签都不打）、T15₀（只有 CLOCK_SHIFT 与 FEELING_UNWELL）、
/// 八格（两者 + ALTITUDE 按 `AltitudeSettings.grid`）。
public struct LabelVariant: Sendable, Hashable, Comparable {
    public let id: String
    public let settings: LabelSettings
    public let order: Int

    public init(id: String, settings: LabelSettings, order: Int) {
        self.id = id
        self.settings = settings
        self.order = order
    }

    public static func < (lhs: LabelVariant, rhs: LabelVariant) -> Bool { lhs.order < rhs.order }

    public static let control = LabelVariant(id: "L0", settings: .legacy, order: 0)
    public static let withoutAltitude = LabelVariant(id: "T15₀", settings: .withoutAltitude, order: 1)
    /// 八格，网格序同 `AltitudeSettings.grid`。
    public static let altitudeCells: [LabelVariant] = AltitudeSettings.grid.enumerated().map { index, settings in
        LabelVariant(id: "A\(index + 1)", settings: .full(altitude: settings), order: 10 + index)
    }
    public static let all: [LabelVariant] = [control, withoutAltitude] + altitudeCells

    public var title: String {
        if let altitude = settings.altitude { return "时钟拨动 + 身体不适 + 高原（\(altitude.label)）" }
        return settings.clockShift ? "时钟拨动 + 身体不适（T15₀）" : "现行（三个标签都不打）"
    }
}
