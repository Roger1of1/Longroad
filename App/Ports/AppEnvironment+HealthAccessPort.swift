import AppCore
import AppPresentation
import Foundation

/// 阶段 6 第 7.1 节：组合根遵守 `HealthAccessPort`。只转发。
extension AppEnvironment: HealthAccessPort {

    /// 引导的「Allow Access」与设置页的补做：一张授权页申请全部读权限，再补齐依赖 HealthKit 的一半。
    func requestHealthAccess() async {
        await requestHealthAuthorizationOnce()
        await ensureHealthReady()
    }
}
