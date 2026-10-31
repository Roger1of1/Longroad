import FocusSession
import SwiftUI
import WidgetCore

/// 收尾的五个评分小人（A3；规格 10.5「自评」：一次点击，从拖着腿到精神十足）：与 app 的结束弹层、分段自评、打卡同一条
/// `RatingFigureStrip`，紧凑排法（样稿 `.la-rate`：只有小人 34×44、格高 56，词只给读屏）。每个小人是一个 `RateFocusIntent`（app 进程执行）。
/// 一次性控件：`end` 之后 Live Activity 的内容不能再变（Task 12 裁定），点过之后小人仍在、不画铅笔圈、也不出「已记下」
///（D-UI-10 第 16 条），以首击为准。读屏把五个小人当一组，组名是那一问（「How did this session feel?」）；成本句未到时标签下那一句
/// 也是这一问，那一句从读屏里藏掉（`FocusActivityPresentation.sayRepeatsRatingQuestion`），只读组名一次。
struct RatingButtonsView: View {
    /// The session this card belongs to (`context.attributes.sessionID`): the rating is written to that session only.
    let sessionID: UUID
    /// 锁屏 `.compact`；灵动岛展开态 `.island`（小一号）。
    var style: RatingFigureStripStyle = .compact

    var body: some View {
        RatingFigureStrip(style: style) { rating, figure in
            Button(intent: RateFocusIntent(sessionID: sessionID, rating: rating.rawValue)) {
                figure
            }
            .buttonStyle(RatingFigureButtonStyle())
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(WidgetCopy.rateSession.text(WidgetLanguage.current))
    }
}
