import Foundation
import VitalsCore

/// 某一时刻字幕行上动作引擎负责的两行（`ActionSubtitle.lines`）：给场景快照与 20:00 的 timeline 条目用。
/// Each line comes with what it asks for (`DayAdvice`), for a surface that says more about it than its words (the Home Screen widget):
/// there is an advice only where there is a line, and none where only an old library's stored words can be shown.
public struct ActionLines: Sendable, Equatable {
    /// 此刻应显示的动作行；nil = 无（A 投放完成、时窗外、E 空行）。
    public let now: String?
    /// 今天 20:00 起的行：nil = 没有决定（沿用基准字幕）；"" = 清空；其余 = 替换为这句（B、C 的晚窗）。
    public let fromEvening: String?
    /// What `now` asks for.
    public let nowAdvice: DayAdvice?
    /// What `fromEvening` asks for; nil when it clears the line or keeps the base's.
    public let eveningAdvice: DayAdvice?

    public init(now: String?, fromEvening: String?, nowAdvice: DayAdvice? = nil, eveningAdvice: DayAdvice? = nil) {
        self.now = now
        self.fromEvening = fromEvening
        self.nowAdvice = now == nil ? nil : nowAdvice
        self.eveningAdvice = fromEvening?.isEmpty == false ? eveningAdvice : nil
    }
}
