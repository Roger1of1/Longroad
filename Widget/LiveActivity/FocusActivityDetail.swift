import SwiftUI
import WidgetCore

/// 说明行之下的那一块：进行中是进度条（运动会话没有），收尾且等自评时是五个自评按钮。锁屏与灵动岛展开态共用。
struct FocusActivityDetail: View {
    let presentation: FocusActivityPresentation

    var body: some View {
        if let ending = presentation.ending {
            if ending.awaitingRating {
                RatingButtonsView()
            }
        } else if let timer = presentation.timer {
            FocusTimerBar(timer: timer)
        }
    }
}
