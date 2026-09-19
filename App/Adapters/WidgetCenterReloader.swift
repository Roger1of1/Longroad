import AppCore
import WidgetKit

/// `WidgetReloading` 的生产实现：全组件 reload（规格 10.6「显式 reloadTimelines」）。预算在 `ReloadBudget` 里，这里只做动作。
struct WidgetCenterReloader: WidgetReloading {
    func reloadAll() async {
        WidgetCenter.shared.reloadAllTimelines()
    }
}
