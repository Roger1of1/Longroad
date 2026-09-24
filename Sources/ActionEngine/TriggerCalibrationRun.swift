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
    /// 窗内没有结算的行也算了（裁定 R-A25：首次装机的回填日、没开 app 的日子按引擎行计）：Task 16 的服务在校准路径给全行时标 `true`
    ///（`countingUnsettledRows()`）。nil = R-A25 之前的口径（只数有结算的日子）；nil 不编码，旧事件逐位不变。
    public let countsUnsettledRows: Bool?

    public init(
        firstScoredDayIndex: Int,
        window: ClosedRange<Int>,
        grid: [GridPoint],
        chosen: TriggerThresholds,
        outcomes: [TriggerSource: CalibrationOutcome],
        countsUnsettledRows: Bool? = nil
    ) {
        self.firstScoredDayIndex = firstScoredDayIndex
        self.window = window
        self.grid = grid
        self.chosen = chosen
        self.outcomes = outcomes
        self.countsUnsettledRows = countsUnsettledRows
    }

    /// 这次校准得出的状态（与 `TriggerCalibrator.calibrate` 同时给出的那份逐位相同，另带口径标记）：已落的事件就是状态的来源——
    /// 落了事件、没来得及存状态就被杀，下次照事件恢复，不重算（Task 16 规则 A「先落事件再存状态」）。
    public var state: TriggerCalibrationState {
        TriggerCalibrationState(
            firstScoredDayIndex: firstScoredDayIndex, thresholds: chosen, outcomes: outcomes, countsUnsettledRows: countsUnsettledRows
        )
    }

    /// 同一条，标上「窗内没有结算的行也算了」（裁定 R-A25）。
    public func countingUnsettledRows() -> TriggerCalibrationRun {
        TriggerCalibrationRun(
            firstScoredDayIndex: firstScoredDayIndex, window: window, grid: grid, chosen: chosen, outcomes: outcomes, countsUnsettledRows: true
        )
    }

    /// 这条校准作数（同一首个打分日不再校准）：R-A25 的口径，或旧口径里至少一个触发校准出了值。旧口径两个触发都「计数日 < 30」的
    /// 那一条多半是回填窗上的空跑（R-A25 修的正是它），不作数，按新口径重跑一次（`TriggerCalibrator.isDue`）。
    public var isBinding: Bool {
        state.isBinding
    }
}
