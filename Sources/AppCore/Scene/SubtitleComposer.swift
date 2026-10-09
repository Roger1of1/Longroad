import Foundation
import VitalsCore

/// 字幕行（规格 10.6「字幕行」：≤ 12 字，多数日子为空；内容只能是第 8 节动作、9.2 中性观察句或系统状态句）。
/// 系统状态句优先：需要重新连接 WHOOP 优先于等待打分（连不上 WHOOP 时「等待打分」是误导），两者都优先于动作
///（阶段 4b Task 16 规则 D：结算不可信时不写动作，规格 10.6「绝不用旧值冒充今日值」）。
/// 等待打分按夜间来源选句（阶段 7 T28 规格同步时查到的缺口，规格 10.6）：只戴 Apple Watch 的夜（`aw-` 周期）说「等待昨晚的数据」，
/// 不点名 WHOOP——与报告 haze 句不点名设备（车道 I T35）同一口径。是否有系统状态句与来源无关（`hasSystemState` 不变）。
public enum SubtitleComposer {

    /// 没有动作行时的字幕（阶段 3 的两句系统状态句或空行）；= `subtitle(isProvisional:needsReauth:appleNight:action: nil, language:)`。
    public static func subtitle(isProvisional: Bool, needsReauth: Bool, appleNight: Bool = false, language: CopyLanguage) -> String {
        subtitle(isProvisional: isProvisional, needsReauth: needsReauth, appleNight: appleNight, action: nil, language: language)
    }

    /// 系统状态句优先，否则动作行（`ActionLines.now`，已按同一语言渲染），都没有为空行。
    /// `appleNight` = 结算的周期是只戴 Apple Watch 的夜（`AppleNightRecord.isAppleNight`），只换等待打分那一句。
    public static func subtitle(
        isProvisional: Bool, needsReauth: Bool, appleNight: Bool = false, action: String?, language: CopyLanguage
    ) -> String {
        systemState(isProvisional: isProvisional, needsReauth: needsReauth, appleNight: appleNight, language: language) ?? action ?? ""
    }

    /// 此刻要显示的系统状态句；没有为 nil。场景服务据它决定 20:00 的晚间条目沿用基准（有系统状态句）还是换成动作的晚间行。
    public static func systemState(
        isProvisional: Bool, needsReauth: Bool, appleNight: Bool = false, language: CopyLanguage
    ) -> String? {
        systemStateCopy(isProvisional: isProvisional, needsReauth: needsReauth, appleNight: appleNight)?.text(language)
    }

    /// 此刻是否有系统状态句占着字幕行（与语言无关；动作服务的「上不了屏」判定用它，裁定 R-A26）。
    public static func hasSystemState(isProvisional: Bool, needsReauth: Bool) -> Bool {
        systemStateCopy(isProvisional: isProvisional, needsReauth: needsReauth, appleNight: false) != nil
    }

    /// 三句系统状态句（目录测试核对两种语言齐全、长度按字幕小号）。
    public static let catalog: [CopyEntry] = [
        CopyEntry("subtitle.awaitingScore", AppCoreConstants.Subtitle.awaitingScore),
        CopyEntry("subtitle.awaitingNightData", AppCoreConstants.Subtitle.awaitingNightData),
        CopyEntry("subtitle.needsReauth", AppCoreConstants.Subtitle.needsReauth),
    ]

    private static func systemStateCopy(isProvisional: Bool, needsReauth: Bool, appleNight: Bool) -> LocalizedCopy? {
        if needsReauth { return AppCoreConstants.Subtitle.needsReauth }
        if isProvisional { return appleNight ? AppCoreConstants.Subtitle.awaitingNightData : AppCoreConstants.Subtitle.awaitingScore }
        return nil
    }
}
