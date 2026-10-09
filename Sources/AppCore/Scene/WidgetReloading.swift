import Foundation

/// 组件 reload 的抽象（规格 10.6「刷新」）。生产实现是 app target 的 `WidgetCenterReloader`（`WidgetCenter.shared.reloadAllTimelines()`）；
/// AppCore 不 import WidgetKit（阶段 3 计划 Global Constraints「依赖边界」），测试注入记录调用次数的假对象。
/// 是否放行由 `ReloadBudget` 决定，本协议只负责「真的去 reload」。
public protocol WidgetReloading: Sendable {
    func reloadAll() async
}
