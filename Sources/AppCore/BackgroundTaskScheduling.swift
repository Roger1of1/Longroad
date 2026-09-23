import Foundation

/// BGTaskScheduler 的提交抽象（规格 11.4 触发 4、11.5）。生产实现是 app target 的 `BackgroundTaskAdapter`；AppCore 不 import BackgroundTasks。
/// 测试用假对象记录提交的参数（承接清单第一节第 8 条：三个常量要能被测试钉住）。
///
/// 处理器的注册不在协议里：它只发生在 app 启动完成前（`DualVitalsApp.init` 调 `BackgroundTaskAdapter.register`），
/// 绑到组合根而不是某个 runner 实例，AppCore 用不到。
public protocol BackgroundTaskScheduling: Sendable {
    /// 提交一次刷新请求；同 identifier 的待处理请求被替换。提交失败（模拟器、被系统拒绝）抛错。
    func submit(identifier: String, earliestBeginDate: Date) throws
}
