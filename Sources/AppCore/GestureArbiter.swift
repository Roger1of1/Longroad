import FocusSession
import Foundation

/// app 满屏的手势 → 动作（规格 10.5「开始」表、10.6 app 屏「手势」；阶段 3 计划 Task 15）。纯函数，不读时钟。
///
/// | 情形 | 单击小人 | 单击场景 | 双击 |
/// |---|---|---|---|
/// | 无会话、无待开始 | 年龄行 3 秒 | 待开始读书（1.5 秒后真开始） | 运动会话 |
/// | 待开始读书的 1.5 秒内 | 取消 | 取消 | 取消 |
/// | 会话中 | 年龄行 3 秒 | 结束 → 成本句 + 自评 | 无 |
///
/// - 取消窗 = `FocusConstants.sitDownCancelWindow`（1.5 s，规格 10.5「小人走向岩台坐下需 1.5 秒，其间再点一下即取消」）。
///   窗内任何一次点击（含双击）都只取消：用户此刻的意图是「不要开始」，不把第二下读成别的动作。
/// - 窗已过而调用方还没把待开始落成会话（`shouldCommitPendingStart` 为真）：这次点击按「无待开始」处理——
///   调用方先提交开始，会话随后生效；点击不会意外取消一个已该开始的会话。
/// - 会话中双击不开第二场（`FocusSessionService.start` 也会拒绝），给 `.none`，不打断正在读的人。
/// - 会话中单击小人仍出年龄行：年龄行与会话无关，结束会话只认「单击场景」（规格 10.6 原文）。
public enum GestureArbiter {

    public enum Action: String, Sendable, Equatable, CaseIterable {
        case none
        case showAgeLine
        case startReading
        case cancelStartReading
        case startExercise
        case endSession
    }

    public static func action(tap: TapKind, onFigure: Bool, sessionActive: Bool, pendingStartAt: Date?, now: Date) -> Action {
        if let pendingStartAt, isWithinCancelWindow(pendingStartAt: pendingStartAt, now: now) {
            return .cancelStartReading
        }
        if sessionActive {
            switch tap {
            case .single: return onFigure ? .showAgeLine : .endSession
            case .double: return .none
            }
        }
        switch tap {
        case .single: return onFigure ? .showAgeLine : .startReading
        case .double: return .startExercise
        }
    }

    /// 待开始的读书是否该落成会话了：取消窗（左闭右开 [开始点击, +1.5 s)）已过。
    public static func shouldCommitPendingStart(pendingStartAt: Date?, now: Date) -> Bool {
        guard let pendingStartAt else { return false }
        return !isWithinCancelWindow(pendingStartAt: pendingStartAt, now: now)
    }

    /// 窗内：`0 ≤ now − pendingStartAt < 1.5 s`。时钟回拨（now 早于点击）按窗内算，宁可多给一次取消的机会。
    static func isWithinCancelWindow(pendingStartAt: Date, now: Date) -> Bool {
        now.timeIntervalSince(pendingStartAt) < FocusConstants.sitDownCancelWindow
    }
}
