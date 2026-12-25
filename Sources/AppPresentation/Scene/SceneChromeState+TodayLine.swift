import AppCore
import Foundation
import VitalsCore

extension SceneChromeState {

    /// 今天一行此刻放的是什么（`TodayLineLabel` 的输入：页边标 `today` 还是 `now`；调研地图 map-mock-dark-states 第 7.1 节、批评 C19）。
    /// 字幕行是不是后端的系统状态句，按它们自己的目录认（`SubtitleComposer.catalog`，两种语言都认：快照里的句子按写快照时的语言渲染，
    /// 换了语言还没刷新的那一张也认得出）；动作行不会与这四句同字。
    public var todayLine: TodayLineLabel.Line {
        switch self {
        case .pendingEntitlement, .locked: .hidden
        case .notice, .setup, .trialEndingSoon, .firstRun: .status
        case .subtitle(let text): .subtitle(isSystemState: Self.isSystemStateSentence(text))
        case .empty: .empty
        }
    }

    /// `text` 是后端的系统状态句之一（「Awaiting WHOOP score」「Waiting on sleep data」「Wear your watch to bed」「Reconnect WHOOP」，任一种语言）。
    static func isSystemStateSentence(_ text: String) -> Bool {
        SubtitleComposer.catalog.contains { entry in
            CopyLanguage.allCases.contains { entry.copy.text($0) == text }
        }
    }
}
