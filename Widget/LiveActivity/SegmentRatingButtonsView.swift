import FocusSession
import SwiftUI
import WidgetCore

/// 走动段的五个分段自评小人（阶段 6 裁定 R-P6-11，Task 10；D-UI-10 第 16 条：走动段保留，画成五个评分小人）：对象是刚结束的读段，
/// 每个是一个 `RateSegmentIntent`（app 进程执行，由会话号与读段终点经 `SegmentRatingTarget` 解析读段序号）。锁屏不解锁也能点（实机清单第 19 项）。
/// 与收尾同一条 `RatingFigureStrip` 的紧凑排法。一次性控件：Live Activity 内容不因点过而变，小人仍在，以首击为准（实验单元服务的
/// `segmentRated`）。没有数字；读屏读自评词，组名是那一问（「How did that reading stretch feel?」）。
struct SegmentRatingButtonsView: View {
    let sessionID: UUID
    /// 刚结束读段的终点（`FocusActivityPresentation.segmentRatingTarget`）。
    let readingEnd: Date
    /// 锁屏 `.compact`；灵动岛展开态 `.island`（小一号）。
    var style: RatingFigureStripStyle = .compact

    var body: some View {
        RatingFigureStrip(style: style) { rating, figure in
            Button(intent: RateSegmentIntent(sessionID: sessionID, readingEnd: readingEnd, rating: rating.rawValue)) {
                figure
            }
            .buttonStyle(RatingFigureButtonStyle())
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(WidgetCopy.rateSegment.text(WidgetLanguage.current))
    }
}
