import SwiftUI
import WidgetCore

/// 那一句之下的一块（锁屏与灵动岛展开态共用；样稿 `.sysbar`、`.la-rate`）：读段、走动段是一条系统进度条（运动会话没有）；
/// 读书会话的走动段在进度条下另放五个分段自评小人（`segmentRatingTarget`，阶段 6 裁定 R-P6-11；D-UI-10 第 16 条）；
/// 收尾且等自评时是五个评分小人（A3）。会话号取 `context.attributes.sessionID`。
struct FocusActivityDetail: View {
    let presentation: FocusActivityPresentation
    let sessionID: UUID

    var body: some View {
        if let ending = presentation.ending {
            if ending.awaitingRating {
                RatingButtonsView()
                    .padding(.top, 8)
                    .padding(.horizontal, -4)
            }
        } else if let timer = presentation.timer, let label = presentation.progressLabel(language: WidgetLanguage.current) {
            VStack(alignment: .leading, spacing: 8) {
                FocusTimerBar(timer: timer, label: label)
                if let readingEnd = presentation.segmentRatingTarget {
                    SegmentRatingButtonsView(sessionID: sessionID, readingEnd: readingEnd)
                        .padding(.horizontal, -4)
                }
            }
            .padding(.top, 14)
        }
    }
}
