import SwiftUI
import WidgetCore

/// 那一句之下的一块（锁屏与灵动岛展开态共用；样稿 `.sysbar`、`.la-rate`）：读段、走动段是一条系统进度条（运动会话没有）；
/// 读书会话的走动段在进度条下另放五个分段自评小人（`segmentRatingTarget`，阶段 6 裁定 R-P6-11；D-UI-10 第 16 条）；
/// 收尾且等自评时是五个评分小人（A3）。会话号取 `context.attributes.sessionID`。
///
/// 锁屏那一条与灵动岛展开态的高度都由系统封顶 160 pt，超出的部分从底下截掉——正好是能点的小人。所以放小人时收紧：
/// 锁屏照样稿 `.la-rate` 的下边距 -6、进度条上方从 14 收到 8；灵动岛（`inIsland`）的小人小一号（`.island`），上方只空 6。
struct FocusActivityDetail: View {
    let presentation: FocusActivityPresentation
    let sessionID: UUID
    /// 灵动岛展开态的底区（`FocusLiveActivity` 的 `.bottom`）；锁屏为 false。
    var inIsland = false

    var body: some View {
        if let ending = presentation.ending {
            if ending.awaitingRating {
                RatingButtonsView(sessionID: sessionID, style: stripStyle)
                    .padding(.top, inIsland ? 6 : 8)
                    .padding(.horizontal, -4)
                    .padding(.bottom, stripBottom)
            }
        } else if let timer = presentation.timer, let label = presentation.progressLabel(language: WidgetLanguage.current) {
            VStack(alignment: .leading, spacing: 8) {
                FocusTimerBar(timer: timer, label: label)
                if let readingEnd = presentation.segmentRatingTarget {
                    SegmentRatingButtonsView(sessionID: sessionID, readingEnd: readingEnd, style: stripStyle)
                        .padding(.horizontal, -4)
                        .padding(.bottom, stripBottom)
                }
            }
            .padding(.top, barTop)
        }
    }

    /// 锁屏 `.compact`（34×44、格高 56）；灵动岛 `.island`（30×39、格高 44）。
    private var stripStyle: RatingFigureStripStyle {
        inIsland ? .island : .compact
    }

    /// 样稿 `.la-rate` 的 margin-bottom -6：小人格底下的空白伸进那一条的下内边距。灵动岛不伸（底区下面就是岛的圆角）。
    private var stripBottom: CGFloat {
        inIsland ? 0 : -6
    }

    /// 进度条上方：样稿 `.sysbar` 的 14；下面还有分段自评小人时锁屏收到 8、灵动岛收到 6。
    private var barTop: CGFloat {
        guard presentation.showsRatingFigures else { return 14 }
        return inIsland ? 6 : 8
    }
}
