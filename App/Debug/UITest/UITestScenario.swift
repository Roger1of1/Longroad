import Foundation

/// XCUITest 的启动场景（阶段 6 Task 3，裁定 R-P6-17）：启动参数 `-DVUITest <场景>` 让 DEBUG 构建建 `AppEnvironment.uiTest(_:)`
///（临时库目录、易失的 defaults 域、内存凭据、脚本化购买、桩 WHOOP / HealthKit / 通知授权），碰不到 App Group 真数据与真钥匙串。
///
/// 与 `DebugLaunchScreen` 同一写法：类型在 Release 里也在，`current` 的 Release 分支恒为 nil——读参数的字面量编不进发布构建
///（`tools/check-release-harness.sh` 在 Release 产物里找 `DVUITest`，找到即失败）。
enum UITestScenario: String {
    /// 引导未完成、`trialAvailable`、WHOOP 未连（桩授权成功即存假令牌）、健康档案桩（男、1990）。
    case fresh
    /// 引导已完成、已连、有夹具快照、试用已结束；恢复购买脚本返回一笔已验证的解锁交易。
    case lockedExpired
    /// 引导已完成、已连、已解锁。
    case unlocked
    /// 同 `unlocked`，另有一张夹具快照与一条已送出的周报（`notificationSent`）。
    case unlockedWithHistory

    /// 启动参数 `-DVUITest x` 由系统放进 `UserDefaults.standard` 的参数域。
    static var current: UITestScenario? {
        #if DEBUG
        UserDefaults.standard.string(forKey: "DVUITest").flatMap(UITestScenario.init(rawValue:))
        #else
        nil
        #endif
    }

    /// 首启引导已走完。
    var onboardingCompleted: Bool {
        self != .fresh
    }

    /// WHOOP 已连（内存里有 client ID 与未过期的假令牌）。
    var whoopConnected: Bool {
        self != .fresh
    }
}
