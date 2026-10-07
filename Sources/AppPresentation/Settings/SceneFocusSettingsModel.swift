import AppCore
import Foundation
import Observation

/// 设置 › Scene & Focus 的四个开关（阶段 6 Task 7；规格 10.2、10.5、9.2；裁定 R-P6-21、R-P7-33）：身体年龄、隐藏年龄行、专注结束时自评、个人实验。
///
/// 每个开关只写 `AppPreferences` 里对应的那一项（`SettingsPort.updatePreferences`，值没变不写）：偏好立即生效、不碰引擎。
/// 个人实验（`experimentEnabled`）关掉后会话用节奏表 / 覆盖值，实验单元照样落库、记 `SkipReason.disabled`；数据不离开手机，
/// 是本人的 n = 1 自我实验工具，不按「人类受试者研究」处理（R-P6-21），透明度靠开关脚注与方法页的实验一节。
@Observable @MainActor
public final class SceneFocusSettingsModel {

    @ObservationIgnored private let settings: any SettingsPort

    public init(settings: any SettingsPort) {
        self.settings = settings
    }

    /// 隐藏点小人的年龄行（规格 10.2）。
    public var hidesAgeLine: Bool {
        get { settings.preferences.hidesAgeLine }
        set { write(\.hidesAgeLine, newValue) }
    }

    /// 身体年龄开着（阶段 7 Task 7，裁定 R-P7-33：关掉 = `bodyAgeOptOut`）。关掉时年龄行隐藏、体型持平、日报 / 周报 / 导出不含身体年龄；
    /// 年龄照常在后台算，再打开历史都在。开关显示「开着」，写的是取反后的偏好。
    public var showsBodyAge: Bool {
        get { !settings.preferences.bodyAgeOptOut }
        set { write(\.bodyAgeOptOut, !newValue) }
    }

    /// 专注结束时自评（规格 10.5，默认开）。
    public var selfRatingEnabled: Bool {
        get { settings.preferences.selfRatingEnabled }
        set { write(\.selfRatingEnabled, newValue) }
    }

    /// 个人实验（规格 9.2，默认开）。
    public var experimentEnabled: Bool {
        get { settings.preferences.experimentEnabled }
        set { write(\.experimentEnabled, newValue) }
    }

    /// 只写这一项；值没变不写（恰好一次 `updatePreferences`）。
    private func write(_ keyPath: WritableKeyPath<AppPreferences, Bool>, _ value: Bool) {
        guard settings.preferences[keyPath: keyPath] != value else { return }
        settings.updatePreferences { preferences in
            preferences[keyPath: keyPath] = value
        }
    }
}
