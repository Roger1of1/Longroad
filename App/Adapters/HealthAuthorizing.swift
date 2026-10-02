import Foundation
import ModelEngine
import VitalsCore

/// HealthKit 读权限的申请与「请求过没有」（HealthKit 不告诉 app 读权限是否被拒）：生产是 `HealthKitAuthorizer`，DEBUG 的 UI 测试组合
/// 注入桩（不弹系统授权页；阶段 6 Task 3，裁定 R-P6-17）。「每个进程只申请一次」的合并在组合根（`requestHealthAuthorizationOnce`）。
/// `nightSource`（阶段 7 车道 I Task 32）：Apple Watch 来源多申请 Apple 夜间读项，WHOOP 来源的授权页不变。
/// `sex`（阶段 7 Task 34，裁定 R-P7-I4）：首启时性别未知（nil，只申请对所有人的读项）；读到女性档案后组合根以 `.female` 再申请一次，
/// 多出来的是生殖健康三类（`HealthReadItem.additions(for:)`），HealthKit 只为还没决定过的类型弹页。
protocol HealthAuthorizing: Sendable {
    /// 一张授权页申请档案性别为 `sex` 时的全部读权限；失败只记日志。设备不支持健康数据时什么也不做。
    func requestAuthorization(sex: Sex?, nightSource: NightSource) async
    /// 首启那张授权页（性别未知）的读权限是否已经请求过；nil = 设备不支持健康数据（或查询失败）。
    func authorizationRequested(nightSource: NightSource) async -> Bool?
    /// 知道性别之后多出来的读项（`HealthReadItem.additions(for:)`，女性档案是生殖健康三类）是否都已经请求过；没有多出来的为 true。
    /// nil = 设备不支持健康数据（或查询失败）。
    func additionsRequested(sex: Sex) async -> Bool?
}
