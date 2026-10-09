import AgeEngine
import Foundation
import VitalsCore

/// 一次结算里年龄引擎给出的全部东西（规格 6.4–6.6）：日更的微生命与阶梯、周更（或沿用上次）的基准年龄估计、
/// 当日状态项、排好版的年龄行。`SettlementCoordinator.writeSettlement` 把它展开进 `DailySettlement` 的 28 个字段。
public struct AgeSettlement: Sendable, Equatable {
    /// 昨日行为项折算的微生命（`DailyMicrolifeSettler.settle`）。
    public let daily: DailyMicrolives
    /// 画面版位置阶梯（`MicrolifeLadderBuilder.ladder`），结算以 JSON 落 `ladderPayload`。
    public let ladder: MicrolifeLadder
    /// 本周的基准年龄估计；同一周内每次结算都是同一份。
    public let weekly: BaselineAgeEstimate
    /// 今晨的状态项（年数只调区间、四档）；引擎失败或未打分时 `.unavailable`。
    public let status: StatusAdjustment
    /// `AgeLineFormatter.line(...)` 的结果；校准中为「校准中」。
    public let ageLine: String

    /// 持续档（阶段 7 Task 19：年龄引擎交出、不再直接决定 `DailySettlement.statusTier`——那一列写报告的显示档，裁定 R-P7-3）。
    /// T16 之前没有滞回，就是状态项的四档；报告核心没建成时结算退回它。
    public var sustainedTier: StatusTier? { status.tier }

    public init(daily: DailyMicrolives, ladder: MicrolifeLadder, weekly: BaselineAgeEstimate, status: StatusAdjustment, ageLine: String) {
        self.daily = daily
        self.ladder = ladder
        self.weekly = weekly
        self.status = status
        self.ageLine = ageLine
    }
}
