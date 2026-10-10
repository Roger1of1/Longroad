import SceneRendering
import SwiftUI

/// 会话进度：系统计时进度条，**不出数字**——标签与当前值都置空（A2；规格 10.5、10.6「进度一律用形状」）。只有系统自己的进度样式能
/// 不靠 app 醒来、按时钟动起来，所以这里是一条朴素的系统进度条（样稿 `.sysbar`），不是 app 里那一页横线。
///
/// - 读段、走动段一律**正计时**、随时间填满（`countsDown: false`，样稿「Every timer fills as time passes」），不看 `SceneFocusTimer.countsDown`。
/// - 填色是墨（`tint`）：锁屏上是石墨墨色，灵动岛按深色外观取、黑底上是粉笔色。`compact`：灵动岛紧凑态的圆环（样稿「the system’s timer style」）。
/// - 读屏读「Reading progress」/「Walk break progress」（`FocusActivityPresentation.progressLabel`）。
struct FocusTimerBar: View {
    let timer: SceneFocusTimer
    let label: String
    var compact = false

    var body: some View {
        let progress = ProgressView(timerInterval: timer.interval, countsDown: false) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .labelsHidden()
        .tint(NotebookColor.ink.color)
        .accessibilityLabel(label)
        if compact {
            progress.progressViewStyle(.circular)
        } else {
            progress.progressViewStyle(.linear)
        }
    }
}
