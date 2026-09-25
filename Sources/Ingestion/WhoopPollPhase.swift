import Foundation
import VitalsCore

/// 日常结算此刻处在哪一段（`WhoopPollPolicy` 的输入，由 `SettlementCoordinator` 从库里判：最新的周期、它的结算、主睡眠）。
public enum WhoopPollPhase: Sendable, Equatable {
    /// 库里一条结算都没有（首次连接、回填之后的第一天）。
    case bootstrap
    /// 库里最新的周期还没有结算（等打分、主睡眠还没同步到）。
    case awaitingSettlement(CycleID)
    /// 最新周期的结算是临时结算（过了 14:00 仍未打分）：还在等打分。
    case provisional(CycleID)
    /// 最新周期已正式结算。`mainSleepEnd`：它的主睡眠结束时刻（今晨起床）；库里找不到那条睡眠时 nil（按「可能有新周期」处理）。
    case settled(CycleID, mainSleepEnd: Date?)
}
