import XCTest

/// 启动 app 与按标识符找元素（阶段 6 第 8 节：只按 `AccessibilityID` 定位，不按文字——双语与伪语言都能跑）。
@MainActor
enum AppLaunch {
    /// 等一个元素出现的上限：冷启动建组合根、判定权益、写夹具都在这之内。
    static let timeout: TimeInterval = 30
    /// 屏外的行已在无障碍树里（exists），但不可点：最多往上滑这么多次，滑到可点为止。
    static let maxSwipes = 6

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

    /// 往上滑到元素出现且可点为止（最多 `maxSwipes` 次）。
    ///
    /// With `evidence`, the screen before the first swipe and after each one is attached to that test, kept only when it fails
    /// (`.deleteOnSuccess`): what each swipe did to the page, for a reveal that does not get there. Evidence only: the swipes are
    /// the same either way.
    @discardableResult
    static func reveal(_ identifier: String, in app: XCUIApplication, evidence test: XCTestCase? = nil) -> XCUIElement {
        let element = element(identifier, in: app)
        var swipes = 0
        while !(element.exists && element.isHittable), swipes < maxSwipes {
            if let test, swipes == 0 {
                keepScreen(of: app, named: "reveal \(identifier) before swiping", in: test)
            }
            app.swipeUp()
            swipes += 1
            if let test {
                keepScreen(of: app, named: "reveal \(identifier) after swipe \(swipes)", in: test)
            }
        }
        return element
    }

    /// The app's screen as an attachment of `test`, kept only when the test fails.
    private static func keepScreen(of app: XCUIApplication, named name: String, in test: XCTestCase) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .deleteOnSuccess
        test.add(shot)
    }

    /// 元素消失（等到超时为止）。
    static func waitForDisappearance(of element: XCUIElement) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    /// 等弹层、推页的动画走完（不判定任何东西，只是停一会儿）。
    static func settle(_ seconds: TimeInterval = 1) {
        let idle = XCTestExpectation(description: "settle")
        idle.isInverted = true
        _ = XCTWaiter().wait(for: [idle], timeout: seconds)
    }
}
