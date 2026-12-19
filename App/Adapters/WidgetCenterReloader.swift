import AppCore
import WidgetKit

/// `WidgetReloading` 的生产实现：全组件 reload（规格 10.6「显式 reloadTimelines」）。预算在 `ReloadBudget` 里，这里只做动作。
///
/// No `WidgetCenter.currentConfigurations()` check (WG-1, 1 November 2026): the bundle has one timeline widget kind
/// (`SceneWidget.kind`; the Live Activity is not a timeline), so this reload is that kind's and there is no unplaced kind to skip.
/// With no widget placed WidgetKit has no instance whose budget a reload could spend, and a Smart Stack suggestion can show the
/// widget unplaced. Skipping would only spare the app's own counters, at the price of trusting a placement list Apple documents
/// little and a frozen widget whenever it is wrong. With a second kind, reload per kind (`reloadTimelines(ofKind:)`) and consult
/// the placed configurations before the budget's `permit`. The Internal and Beta builds' drawn-figure prototype (17 November
/// 2026, D-UI-21) is a second kind on the same provider and snapshot, so this reload refreshes it with the Hillside Walker, as it
/// should; the public Release build has only the one kind.
struct WidgetCenterReloader: WidgetReloading {
    func reloadAll() async {
        WidgetCenter.shared.reloadAllTimelines()
    }
}
