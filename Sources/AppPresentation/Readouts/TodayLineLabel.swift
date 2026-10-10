import Foundation

/// 「今天一行」页边的小标：`today`（当天的一句：动作行、空行）还是 `now`（此刻的状态：首跑、等数据、要处理的事、临时提示）；
/// 调研地图 map-mock-dark-states 第 7.1 节、批评 C19。纯函数。
///
/// 字幕行可以是动作行，也可以是后端的系统状态句（「Waiting on sleep data」「Awaiting WHOOP score」「Reconnect WHOOP」）：后者是此刻的
/// 状态，标 `now`。分辨靠调用方给的事实（`Line.subtitle(isSystemState:)`；场景屏模型按后端系统状态句的目录判，见
/// `SceneChromeState.todayLine`），不在这里猜字。锁定与权益未判定时没有这一行（nil）。
public enum TodayLineLabel {

    public enum Kind: String, Sendable, Equatable, CaseIterable {
        case today
        case now
    }

    /// 这一行此刻放的是什么（`SceneChromeState` 的各档，去掉与标签无关的细节）。
    public enum Line: Sendable, Equatable {
        /// 权益未判定、锁定：没有这一行。
        case hidden
        /// 待开始读书的取消窗、临时提示、要本人处理的事、试用将尽、首跑。
        case status
        /// 快照的字幕行；`isSystemState` = 后端的系统状态句。
        case subtitle(isSystemState: Bool)
        /// 空行。
        case empty
    }

    public static func kind(_ line: Line) -> Kind? {
        switch line {
        case .hidden: nil
        case .status: .now
        case .subtitle(let isSystemState): isSystemState ? .now : .today
        case .empty: .today
        }
    }
}
