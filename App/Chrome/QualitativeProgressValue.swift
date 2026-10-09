import AppPresentation
import SwiftUI

/// 计时进度的旁白值（阶段 6 裁定 R-P6-4）：读三档定性词（`ProgressBucket`：刚开始 / 过半 / 快结束），不读 `ProgressView(timerInterval:)`
/// 自带的百分比——旁白与画面同一条无数字规则。会话面板把它拼进段名的旁白值（计时条本身对读屏隐藏，`SessionPanel`）。
enum QualitativeProgressValue {
    static func key(for bucket: ProgressBucket) -> LocalizedStringKey {
        switch bucket {
        case .justStarted: "focus.progress.justStarted"
        case .midway: "focus.progress.midway"
        case .almostDone: "focus.progress.almostDone"
        }
    }
}
