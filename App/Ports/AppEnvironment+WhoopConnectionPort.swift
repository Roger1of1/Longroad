import AppCore
import AppPresentation
import Foundation

/// 阶段 6 第 7.1 节：组合根遵守 `WhoopConnectionPort`。只转发（状态、存凭据、连接、断开在 `AppEnvironment.swift`）。
extension AppEnvironment: WhoopConnectionPort {

    /// 连接步骤的画法（裁定 R-P6-7）；DEBUG 的 `-DVWhoopConnect oneTap` 预览将来的画法（Release 恒取常量）。
    var whoopConnectMethod: WhoopConnectMethod {
        DebugLaunchScreen.whoopConnectMethod ?? AppCoreConstants.Whoop.connectMethod
    }
}
