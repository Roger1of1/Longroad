import Foundation

/// 会话开始 / 结束之后的组件 reload 走哪条路（规格 10.6「`Button(intent:)` 触发的 reload 不计预算」）。
public enum WidgetReloadRoute: Sendable, Equatable {
    /// app 屏、快捷指令、后台兜底：经 `ReloadBudget` 放行并计数（`SceneService.reload(_:cycleID:)`）。
    case budgeted
    /// 组件上的 `Button(intent:)`（`ToggleFocusIntent`）：WidgetKit 不把按钮 intent 带来的刷新计入它的预算，
    /// 所以不经 `ReloadBudget`、不计数（`SceneService.reloadForWidgetButton(_:cycleID:)`）。
    case widgetButton
}
