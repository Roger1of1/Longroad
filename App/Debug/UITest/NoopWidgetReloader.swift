#if DEBUG
import AppCore
import Foundation

/// UI 测试的组件刷新（裁定 R-P6-17）：组件读的是 App Group 的真库，UI 测试不写它，也就不 reload。
struct NoopWidgetReloader: WidgetReloading {
    func reloadAll() async {}
}
#endif
