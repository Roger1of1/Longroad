import Foundation
import SceneEngine
import VitalsCore

/// 字幕行（规格 10.6「字幕行」：≤ 12 字，多数日子为空；内容只能是第 8 节动作、9.2 中性观察句或系统状态句）。
/// 系统状态句优先：需要重新连接 WHOOP 优先于等待打分（连不上 WHOOP 时「等待打分」是误导），两者都优先于动作
///（阶段 4b Task 16 规则 D：结算不可信时不写动作，规格 10.6「绝不用旧值冒充今日值」）。
/// 等待打分按夜间来源选句（阶段 7 T28 规格同步时查到的缺口，规格 10.6）：只戴 Apple Watch 的夜（`aw-` 周期）说「等待昨晚的数据」，
/// 不点名 WHOOP——与报告 haze 句不点名设备（车道 I T35）同一口径。是否有系统状态句与来源无关（`hasSystemState` 不变）。
/// Since 25 December 2026 (D-UI-25) the first days have their own case (`AwaitedNight.beforeTheFirst`): their cycle has no night's name
/// yet and was taken for WHOOP's, so everybody without one read "Awaiting WHOOP score" on the widget.
public enum SubtitleComposer {

    /// Which night the sentence waits for while none of today's has settled (`isProvisional`).
    public enum AwaitedNight: Sendable, Equatable, CaseIterable {
        /// Last night, until WHOOP has scored it.
        case whoop
        /// Last night, from Apple Health; no device is named.
        case health
        /// Tonight: nothing is expected of last night any more.
        case tonight

        /// Before the first settled night, when no cycle's name tells whose nights these are: the night awaited at `now`, and from when
        /// on the same day it is tonight's instead (nil: no change to come).
        ///
        /// Somebody whose nights come from WHOOP (`fromWhoop`) waits for its score. Everybody else waits for last night's data until
        /// 14:00, the hour at which a settlement gives up too (`RetrySchedule.cutoffHour`), and longer only where this morning's sleep
        /// is on record (`hasThisMornings`) and has yet to settle: nobody who wore the watch is told to. The day is the scene's, which
        /// ends at 04:00, so that at one o'clock at night the words still ask for the night ahead.
        public static func beforeTheFirst(
            fromWhoop: Bool, hasThisMornings: Bool, at now: Date, calendar: Calendar
        ) -> (now: AwaitedNight, tonightFrom: Date?) {
            if fromWhoop { return (.whoop, nil) }
            if hasThisMornings { return (.health, nil) }
            let day: Date = SceneHorizon.dayStart(containing: now, calendar: calendar)
            guard let givenUp = calendar.date(bySettingHour: RetrySchedule.cutoffHour, minute: 0, second: 0, of: day), now < givenUp else {
                return (.tonight, nil)
            }
            return (.health, givenUp)
        }
    }

    /// 没有动作行时的字幕（系统状态句或空行）；= `subtitle(isProvisional:needsReauth:awaited:action: nil, language:)`。
    public static func subtitle(isProvisional: Bool, needsReauth: Bool, awaited: AwaitedNight = .whoop, language: CopyLanguage) -> String {
        subtitle(isProvisional: isProvisional, needsReauth: needsReauth, awaited: awaited, action: nil, language: language)
    }

    /// 系统状态句优先，否则动作行（`ActionLines.now`，已按同一语言渲染），都没有为空行。
    /// `awaited` 只换等待的那一句：结算的周期是只戴 Apple Watch 的夜（`AppleNightRecord.isAppleNight`）时为 `.health`。
    public static func subtitle(
        isProvisional: Bool, needsReauth: Bool, awaited: AwaitedNight = .whoop, action: String?, language: CopyLanguage
    ) -> String {
        systemState(isProvisional: isProvisional, needsReauth: needsReauth, awaited: awaited, language: language) ?? action ?? ""
    }

    /// 此刻要显示的系统状态句；没有为 nil。场景服务据它决定 20:00 的晚间条目沿用基准（有系统状态句）还是换成动作的晚间行。
    public static func systemState(
        isProvisional: Bool, needsReauth: Bool, awaited: AwaitedNight = .whoop, language: CopyLanguage
    ) -> String? {
        systemStateCopy(isProvisional: isProvisional, needsReauth: needsReauth, awaited: awaited)?.text(language)
    }

    /// 此刻是否有系统状态句占着字幕行（与语言无关；动作服务的「上不了屏」判定用它，裁定 R-A26）。
    public static func hasSystemState(isProvisional: Bool, needsReauth: Bool) -> Bool {
        systemStateCopy(isProvisional: isProvisional, needsReauth: needsReauth, awaited: .whoop) != nil
    }

    /// 四句系统状态句（目录测试核对两种语言齐全、长度按字幕小号）。
    public static let catalog: [CopyEntry] = [
        CopyEntry("subtitle.awaitingScore", AppCoreConstants.Subtitle.awaitingScore),
        CopyEntry("subtitle.awaitingNightData", AppCoreConstants.Subtitle.awaitingNightData),
        CopyEntry("subtitle.wearTonight", AppCoreConstants.Subtitle.wearTonight),
        CopyEntry("subtitle.needsReauth", AppCoreConstants.Subtitle.needsReauth),
    ]

    private static func systemStateCopy(isProvisional: Bool, needsReauth: Bool, awaited: AwaitedNight) -> LocalizedCopy? {
        if needsReauth { return AppCoreConstants.Subtitle.needsReauth }
        guard isProvisional else { return nil }
        switch awaited {
        case .whoop: return AppCoreConstants.Subtitle.awaitingScore
        case .health: return AppCoreConstants.Subtitle.awaitingNightData
        case .tonight: return AppCoreConstants.Subtitle.wearTonight
        }
    }
}
