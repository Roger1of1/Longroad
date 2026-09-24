import Foundation

/// 某一时刻字幕行上动作引擎负责的两行（`ActionSubtitle.lines`）：给场景快照与 20:00 的 timeline 条目用。
public struct ActionLines: Sendable, Equatable {
    /// 此刻应显示的动作行；nil = 无（A 投放完成、时窗外、E 空行）。
    public let now: String?
    /// 今天 20:00 起的行：nil = 没有决定（沿用基准字幕）；"" = 清空；其余 = 替换为这句（B、C 的晚窗）。
    public let fromEvening: String?

    public init(now: String?, fromEvening: String?) {
        self.now = now
        self.fromEvening = fromEvening
    }
}
