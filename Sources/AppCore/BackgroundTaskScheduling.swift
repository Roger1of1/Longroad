import Foundation

/// BGTaskScheduler 的抽象（规格 11.4 触发 4、11.5）。生产实现是 app target 的 `BackgroundTaskAdapter`；AppCore 不 import BackgroundTasks。
/// 测试用假对象记录注册与提交的参数（承接清单第一节第 8 条：三个常量要能被测试钉住）。
public protocol BackgroundTaskScheduling: Sendable {
    /// 注册 `identifier` 的处理器。处理器返回是否成功（`BGTask.setTaskCompleted(success:)`）。
    /// 必须在 app 启动完成前调用（BGTaskScheduler 的要求），所以是同步的。
    func register(identifier: String, handler: @escaping @Sendable () async -> Bool)
    /// 提交一次刷新请求；同 identifier 的待处理请求被替换。提交失败（模拟器、被系统拒绝）抛错。
    func submit(identifier: String, earliestBeginDate: Date) throws
}
