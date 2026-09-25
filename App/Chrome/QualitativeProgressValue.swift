import AppPresentation
import SwiftUI

/// 计时进度的旁白值（阶段 6 裁定 R-P6-4）：读三档定性词（`ProgressBucket`：刚开始 / 过半 / 快结束），覆盖
/// `ProgressView(timerInterval:)` 自带的百分比读法——旁白与画面同一条无数字规则。
struct QualitativeProgressValue: ViewModifier {
    let bucket: ProgressBucket

    func body(content: Content) -> some View {
        content.accessibilityValue(Text(key))
    }

    private var key: LocalizedStringKey {
        switch bucket {
        case .justStarted: "focus.progress.justStarted"
        case .midway: "focus.progress.midway"
        case .almostDone: "focus.progress.almostDone"
        }
    }
}

extension View {
    /// 计时进度的旁白读三档定性词（见 `QualitativeProgressValue`）。
    func qualitativeProgressValue(_ bucket: ProgressBucket) -> some View {
        modifier(QualitativeProgressValue(bucket: bucket))
    }
}
