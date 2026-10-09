import Foundation

/// 场景屏叠层第 3 档的临时提示（阶段 6 第 3.3 节）：一句，3 秒后自己消失（`SceneScreenModel.noticeDuration`）。
/// 模型不出字，视图把它 `switch` 成目录键（`scene.notice.*`）。
public enum SceneNotice: Sendable, Equatable {
    /// 没能开始专注（会话服务抛错，或此刻不放行新会话）。
    case startFailed
    /// 没能结束专注。
    case endFailed
    /// 结束时的自评没记上。
    case ratingNotSaved
}
