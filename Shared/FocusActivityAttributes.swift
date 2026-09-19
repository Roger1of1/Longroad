import ActivityKit
import FocusSession
import Foundation

/// 专注会话 Live Activity 的属性（规格 10.5「Live Activity」）。**同一份源文件编进 app 与 widget 两个 target**
///（`project.yml` 两边都列了 `Shared/`）：ActivityKit 按类型名匹配活动，两个进程必须看到同一个定义。
/// 内容状态直接用 `FocusSession.LiveActivityContent`（Hashable + Codable，本包不 import ActivityKit，阶段 3 计划 Global Constraints）。
struct FocusActivityAttributes: ActivityAttributes {
    typealias ContentState = LiveActivityContent

    /// 会话号，与 `FocusSessionRecord.sessionID` 同一个 UUID。
    let sessionID: UUID
}
