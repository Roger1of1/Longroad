import AppCore
import WidgetKit

/// `WidgetReloading` 的生产实现：全组件 reload（规格 10.6「显式 reloadTimelines」）。预算在 `ReloadBudget` 里，这里只做动作。
///
/// No `WidgetCenter.currentConfigurations()` check (WG-1, 1 November 2026): the bundle has two timeline widget kinds, the Lock
/// Screen's (`SceneWidget.kind`) and the Home Screen's (`DrawnFigureWidget.kind`; the public build has it too since 28 December
/// 2026), and both draw the same snapshot, so one reload is both's and there is no unplaced kind worth skipping (the Live Activity is
/// not a timeline). With no widget placed WidgetKit has no instance whose budget a reload could spend, and a Smart Stack suggestion
/// can show the widget unplaced. Skipping would only spare the app's own counters, at the price of trusting a placement list Apple
/// documents little and a frozen widget whenever it is wrong. With a kind that draws something else, reload per kind
/// (`reloadTimelines(ofKind:)`) and consult the placed configurations before the budget's `permit`.
struct WidgetCenterReloader: WidgetReloading {
    func reloadAll() async {
        WidgetCenter.shared.reloadAllTimelines()
    }
}
