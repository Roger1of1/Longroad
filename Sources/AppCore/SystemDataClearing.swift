import Foundation

/// 系统里由 app 留下的东西（阶段 5 B 线）：通知、Live Activity、BG 刷新请求、组件时间线。生产实现是 app target 的
/// `SystemDataCleaner`（UserNotifications / ActivityKit / BackgroundTasks / WidgetKit）；AppCore 不 import 这些框架，测试注入记录调用的假对象。
///
/// 两处用：权益锁定时（撤未发出的通知、取消 BG、reload，R-P5-B5 / B6）与数据删除（`DataErasureService`，R-P5-B10 / B11）。
public protocol SystemDataClearing: Sendable {
    /// 撤掉全部**未发出**的本地通知。
    func removePendingNotifications() async
    /// 从通知中心撤掉全部**已送达**的本 app 通知（正文里可能有被删的数据）。
    func removeDeliveredNotifications() async
    /// 立即结束全部 Live Activity（不保留收尾画面）。
    func endAllLiveActivities() async
    /// 取消全部 BG 任务请求（本 app）。
    func cancelBackgroundTasks() async
    /// reload 全部组件时间线（不计预算：数据没了或锁定了，组件必须马上换掉旧画面）。
    func reloadWidgets() async
}
