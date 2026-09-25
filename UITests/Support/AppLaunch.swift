import XCTest

/// 启动 app 与按标识符找元素（阶段 6 第 8 节：只按 `AccessibilityID` 定位，不按文字——双语与伪语言都能跑）。
@MainActor
enum AppLaunch {
    /// 等一个元素出现的上限：冷启动建组合根、判定权益、写夹具都在这之内。
    static let timeout: TimeInterval = 30

    static func launch(_ scenario: LaunchScenario) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = scenario.arguments
        app.launch()
        return app
    }

    /// 任意类型、带这个标识符的第一个元素。
    static func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }
}
