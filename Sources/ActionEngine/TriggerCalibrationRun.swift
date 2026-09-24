import Foundation

/// 一次派生触发校准的完整记录（Task 16 落 `actionTriggerCalibration` 事件，`detail` 为 CanonicalJSON）：
/// 用哪 60 天、网格上每个点的上升沿与计数日、选中的阈值、两个触发各自的结果。
public struct TriggerCalibrationRun: Sendable, Equatable, Codable {
    /// 校准所依据的首个打分日（引擎行下标）。
    public let firstScoredDayIndex: Int
    /// 用到的下标 [first, first + 59]（编码为 `[首, 末]`）。
    public let window: ClosedRange<Int>
    /// θ₂ 网格各点（升序）在前、m₃ 网格各点（升序）在后。
    public let grid: [GridPoint]
    /// 选中的阈值（= 这次得出的 `TriggerCalibrationState.thresholds`）。
    public let chosen: TriggerThresholds
    /// `behaviorAge`、`microlifeDip` 各一条；编码为以 `rawValue` 为键的对象（`TriggerSource: CodingKeyRepresentable`）。
    public let outcomes: [TriggerSource: CalibrationOutcome]

    public init(
        firstScoredDayIndex: Int,
        window: ClosedRange<Int>,
        grid: [GridPoint],
        chosen: TriggerThresholds,
        outcomes: [TriggerSource: CalibrationOutcome]
    ) {
        self.firstScoredDayIndex = firstScoredDayIndex
        self.window = window
        self.grid = grid
        self.chosen = chosen
        self.outcomes = outcomes
    }
}
