/// 界面元素的无障碍标识符（XCUITest 只按它定位，不按文字——双语都能跑；阶段 6 第 8 节）。
///
/// 纯常量、只依赖标准库：UI 测试 target 也编这个文件（`project.yml`）。Task 1 先放根与跨车道视图桩的标识符，Task 2 补齐全部屏幕。
enum AccessibilityID {

    enum Root {
        static let launching = "root.launching"
        static let startupFailed = "root.startupFailed"
    }

    enum Paywall {
        static let sheet = "paywall.sheet"
        static let purchaseSection = "paywall.purchaseSection"
    }

    enum Locked {
        static let overlay = "locked.overlay"
    }

    enum Onboarding {
        static let whoopConnect = "onboarding.whoopConnect"
        static let healthAccess = "onboarding.healthAccess"
    }

    enum Settings {
        static let regionPicker = "settings.regionPicker"
        static let profileFacts = "settings.profileFacts"
        static let notificationPermission = "settings.notificationPermission"
    }

    enum Scene {
        static let landingCard = "scene.landingCard"
    }

    enum Focus {
        static let segmentRatingStrip = "focus.segmentRatingStrip"
    }

    enum Methods {
        static let experimentStatus = "methods.experimentStatus"
    }
}
