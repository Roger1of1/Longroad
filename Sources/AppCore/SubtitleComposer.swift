import Foundation

/// 字幕行（规格 10.6「字幕行」：≤ 12 字，多数日子为空；内容只能是第 8 节动作、9.2 中性观察句或系统状态句）。
/// 阶段 3 只有两句系统状态句：需要重新连接 WHOOP 优先于等待打分（连不上 WHOOP 时「等待打分」是误导）。
public enum SubtitleComposer {
    public static func subtitle(isProvisional: Bool, needsReauth: Bool) -> String {
        if needsReauth { return AppCoreConstants.Subtitle.needsReauth }
        if isProvisional { return AppCoreConstants.Subtitle.awaitingScore }
        return ""
    }
}
