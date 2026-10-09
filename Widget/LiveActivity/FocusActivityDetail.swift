import SwiftUI
import WidgetCore

/// 说明行之下的那一块：进行中是进度条（运动会话没有），读书会话的走动段在进度条下另放五个分段自评按钮（`segmentRatingTarget`，
/// 阶段 6 裁定 R-P6-11），收尾且等自评时是五个自评按钮。锁屏与灵动岛展开态共用。会话号取 `context.attributes.sessionID`。
struct FocusActivityDetail: View {
    let presentation: FocusActivityPresentation
    let sessionID: UUID

    var body: some View {
        if let ending = presentation.ending {
            if ending.awaitingRating {
                RatingButtonsView()
            }
        } else if let timer = presentation.timer {
            VStack(alignment: .leading, spacing: 8) {
                FocusTimerBar(timer: timer)
                if let readingEnd = presentation.segmentRatingTarget {
                    SegmentRatingButtonsView(sessionID: sessionID, readingEnd: readingEnd)
                }
            }
        }
    }
}
