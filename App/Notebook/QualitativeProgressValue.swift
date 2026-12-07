import AppPresentation
import SwiftUI

/// 计时进度的三档词（阶段 6 裁定 R-P6-4；A2）：刚开始 / 过半 / 快结束（`ProgressBucket`）。Field Notebook 起它印在会话条目的计时形状
/// 下面；since 28 November 2026 (Roger, the UI text audit's L13) it is the shape's VoiceOver value instead (`SessionEntry`), not
/// printed: the filling page is the progress. 首跑回填细线的读屏值也读它（`TodayLine`、首跑详情页）。不出百分比。
enum QualitativeProgressValue {
    static func key(for bucket: ProgressBucket) -> LocalizedStringKey {
        switch bucket {
        case .justStarted: "focus.progress.justStarted"
        case .midway: "focus.progress.midway"
        case .almostDone: "focus.progress.almostDone"
        }
    }
}
