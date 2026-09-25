import AppCore
import AppPresentation
import Foundation

/// 阶段 6 第 7.1 节：组合根遵守 `DataRightsPort`。五个入口都在 `AppEnvironment+Data` / `+DataRights` / `+Diagnostics`，
/// 这里只声明遵守。
extension AppEnvironment: DataRightsPort {}
