import Foundation

/// 字幕行（规格 10.6「字幕行」：≤ 12 字，多数日子为空；内容只能是第 8 节动作、9.2 中性观察句或系统状态句）。
/// 系统状态句优先：需要重新连接 WHOOP 优先于等待打分（连不上 WHOOP 时「等待打分」是误导），两者都优先于动作
///（阶段 4b Task 16 规则 D：结算不可信时不写动作，规格 10.6「绝不用旧值冒充今日值」）。
public enum SubtitleComposer {

    /// 没有动作行时的字幕（阶段 3 的两句系统状态句或空行）；= `subtitle(isProvisional:needsReauth:action: nil)`。
    public static func subtitle(isProvisional: Bool, needsReauth: Bool) -> String {
        subtitle(isProvisional: isProvisional, needsReauth: needsReauth, action: nil)
    }

    /// 系统状态句优先，否则动作行（`ActionLines.now`），都没有为空行。
    public static func subtitle(isProvisional: Bool, needsReauth: Bool, action: String?) -> String {
        systemState(isProvisional: isProvisional, needsReauth: needsReauth) ?? action ?? ""
    }

    /// 此刻要显示的系统状态句；没有为 nil。场景服务据它决定 20:00 的晚间条目沿用基准（有系统状态句）还是换成动作的晚间行。
    public static func systemState(isProvisional: Bool, needsReauth: Bool) -> String? {
        if needsReauth { return AppCoreConstants.Subtitle.needsReauth }
        if isProvisional { return AppCoreConstants.Subtitle.awaitingScore }
        return nil
    }
}
