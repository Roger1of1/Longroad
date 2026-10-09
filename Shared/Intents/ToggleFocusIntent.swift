import AppIntents
import Foundation

/// 组件上唯一的按钮：开始 / 结束专注（规格 10.5 开始表第一行、10.6 家族表）。
///
/// `LiveActivityIntent`：系统在**主 app 进程**执行 `perform()`（app 未运行时在后台拉起），因为开始会话要写 `FocusSession` 行、
/// 请求 Live Activity、预约通知、重写场景快照——这些只有 app 进程能做（widget 的容器是只读的）。同一份源文件编进 app 与 widget
///（`project.yml` 两边都列了 `Shared/`）：widget 要这个类型来建 `Button(intent:)`，app 要它来执行。
/// 真正的执行在 `App/Intents/FocusIntentHandler.swift`，只在 app target 编译（`LONGROAD_APP` 编译条件）；widget 里的副本
/// 永远不会被执行，`perform()` 在那里是空的。
///
/// `buttonShowsEnd`：按下那一刻按钮上的字。按它决定做什么，状态已变则只刷新（`AppCore.FocusToggle` 的决策表）。
struct ToggleFocusIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Start or End Focus"
    static let description = IntentDescription("The focus button on the Home Screen widget: starts a session when none is running, and ends it otherwise.")
    /// 只给组件按钮用；快捷指令里的「开始读书专注 / 开始运动专注 / 结束专注」是 `LongroadShortcuts` 的三条 App Shortcut。
    static let isDiscoverable = false

    @Parameter(title: "Button Shows End", default: false)
    var buttonShowsEnd: Bool

    init() {}

    init(buttonShowsEnd: Bool) {
        self.buttonShowsEnd = buttonShowsEnd
    }

    func perform() async throws -> some IntentResult {
        #if LONGROAD_APP
        await FocusIntentHandler.toggle(buttonShowsEnd: buttonShowsEnd)
        #endif
        return .result()
    }
}
