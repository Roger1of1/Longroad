import AppCore
import Foundation

/// 仅 DEBUG 构建的权益覆盖（阶段 5 B 线，裁定 R-P5-B14；Release 恒为 nil，只认 StoreKit）。
///
/// - 不带参数：按**已解锁**。Roger 的个人团队设备没有 App Store Connect 的商品，从主屏幕启动的开发版若按真实权益判，第一次启动就锁住，
///   真实数据核对随之停掉。
/// - `-DVEntitlement storekit`：走真实流程（Longroad scheme 的运行参数默认带着它，从 Xcode 运行即用本地 StoreKit 配置
///   `App/StoreKit/Longroad.storekit` 试开始试用、购买、退款）。
/// - `-DVEntitlement locked` / `unlocked`：直达锁定或解锁的画面（UI 阶段核对用）。
///
/// Ignored with `-DVFreeBuild` (`BuildVariant.forcesFreeBuild`): the purchase-free behaviour has no entitlement to override
/// (`EntitlementService.purchaseFree`).
enum DebugEntitlementOverride {
    static var current: EntitlementState? {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "DVEntitlement") {
        case "storekit": nil
        case "locked": .expired(endedAt: Date(timeIntervalSince1970: 0), wasTrial: true)
        default: .unlocked
        }
        #else
        nil
        #endif
    }
}
