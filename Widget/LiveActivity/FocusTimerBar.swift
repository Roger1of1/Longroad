import SceneRendering
import SwiftUI
import WidgetCore

/// 会话进度：系统计时进度条（读段倒计时、走动段正计时），**不显示数字**——标签与当前值都置空（规格 10.5、10.6「进度一律用形状」）。
/// `compact`：灵动岛紧凑态的圆环。
struct FocusTimerBar: View {
    let timer: SceneFocusTimer
    var compact = false

    var body: some View {
        let progress = ProgressView(timerInterval: timer.interval, countsDown: timer.countsDown) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .labelsHidden()
        .accessibilityLabel((timer.kind == .reading ? WidgetCopy.readingProgress : WidgetCopy.walkProgress).text(WidgetLanguage.current))
        if compact {
            progress.progressViewStyle(.circular)
        } else {
            progress.progressViewStyle(.linear)
        }
    }
}
