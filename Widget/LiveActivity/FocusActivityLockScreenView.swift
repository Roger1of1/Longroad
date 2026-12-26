import SwiftUI
import WidgetCore

/// 锁屏上的专注 Live Activity：笔记本的一条（D-UI-9；样稿 focus-and-feeling p9 `.la`）。纸与 15 pt 方格（底色由
/// `activityBackgroundTint` 给）、页边栏里此刻姿势的小人与双页边线；正文列从上到下：小型大写的标签与下一次天色转变一行，
/// 此刻该做什么的一句（收尾是结束句），再下面是一条系统进度条（走动段另有分段自评的脸）或收尾的五张评分的脸。
///
/// 收尾不出「10:02 – 11:47 AM」那样的时间戳：内容状态里没有会话的起止（`current` 收尾时是 nil），不为它改内容契约。
///
/// 字号封顶 xLarge（`FocusActivityMetrics.dynamicTypeLimit`，字号守门 `DynamicTypeSourceGuardTests` 的例外）：高度由系统封顶 160 pt，
/// 超出从底下截掉，而底下是固定高的评分的脸行。
struct FocusActivityLockScreenView: View {
    let presentation: FocusActivityPresentation
    /// `context.attributes.sessionID`：分段自评的脸带上它（`RateSegmentIntent`）。
    let sessionID: UUID

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            FocusPoseMark(presentation: presentation)
                .frame(width: FocusActivityMetrics.figureWidth, height: FocusActivityMetrics.figureHeight)
                .padding(.top, FocusActivityMetrics.figureTop)
                .frame(width: FocusActivityMetrics.marginColumn)
            FocusActivityText(presentation: presentation, sessionID: sessionID)
                .padding(.leading, FocusActivityMetrics.textGap)
        }
        .padding(.top, FocusActivityMetrics.topInset)
        .padding(.trailing, FocusActivityMetrics.trailingInset)
        .padding(.bottom, FocusActivityMetrics.bottomInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            FocusActivityPaper()
        }
        .dynamicTypeSize(...FocusActivityMetrics.dynamicTypeLimit)
    }
}

/// 正文列（样稿 `.la-tx`）：标签与天色一行、那一句、进度条或评分的脸。
private struct FocusActivityText: View {
    let presentation: FocusActivityPresentation
    let sessionID: UUID

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FocusActivityTopLine(presentation: presentation)
            if let say = presentation.say(language: WidgetLanguage.current) {
                Text(say)
                    .notebookFont(sayFont)
                    .foregroundStyle(NotebookColor.ink.color)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .padding(.top, 6)
                    // 结束句未到、等自评时这一句就是评分的脸那一组的组名（`RatingButtonsView`）：读屏只在组上读一次。
                    .accessibilityHidden(presentation.sayRepeatsRatingQuestion)
                    // Not `privacySensitive`: no sentence here is health data any more (`FocusActivityPresentation.say`).
            }
            FocusActivityDetail(presentation: presentation, sessionID: sessionID)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 进行中 19（`.la-say`）；收尾的结束句小一号（`.la-say.cost`）。
    private var sayFont: Font {
        presentation.ending == nil ? NotebookFont.liveActivityLine : NotebookFont.liveActivityCost
    }
}

/// 标签与天色一行（样稿 `.la-top`）：左边小型大写的标签，右边下一次天色转变（收尾不放）。
private struct FocusActivityTopLine: View {
    let presentation: FocusActivityPresentation

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            // The app's labels went one step larger on 23 October 2026; this one keeps the mock's size (the view is capped at 160 pt).
            Text(presentation.label(language: WidgetLanguage.current))
                .notebookText(.liveActivityCaption)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let weather = presentation.upcomingWeather, presentation.ending == nil {
                UpcomingWeatherLabel(weather: weather, arrangement: .inline)
            }
        }
    }
}
