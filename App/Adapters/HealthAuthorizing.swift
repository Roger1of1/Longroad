import Foundation

/// HealthKit 读权限的申请与「请求过没有」（HealthKit 不告诉 app 读权限是否被拒）：生产是 `HealthKitAuthorizer`，DEBUG 的 UI 测试组合
/// 注入桩（不弹系统授权页；阶段 6 Task 3，裁定 R-P6-17）。「每个进程只申请一次」的合并在组合根（`requestHealthAuthorizationOnce`）。
protocol HealthAuthorizing: Sendable {
    /// 一张授权页申请全部读权限；失败只记日志。设备不支持健康数据时什么也不做。
    func requestAuthorization() async
    /// 读权限是否已经请求过；nil = 设备不支持健康数据（或查询失败）。
    func authorizationRequested() async -> Bool?
}
