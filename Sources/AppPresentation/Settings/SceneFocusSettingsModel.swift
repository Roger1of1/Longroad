import AppCore
import Foundation
import Observation

/// 设置 › Scene & Focus 的三个开关（阶段 6 Task 7；规格 10.2、10.5、9.2；裁定 R-P6-21、R-P7-33）：身体年龄、专注结束时自评、个人实验。
/// Body age has one switch over its two stored preferences since 25 December 2026 (D-UI-25, `showsBodyAge`); until then there were
/// two switches, "Body age" and "Hide body age on Home".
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

    /// Body age is shown: on while neither of the two stored preferences hides it.
    ///
    /// - **Off** writes `hidesAgeLine` alone: the number and its card go, on Home, in Details and in the widget. It leaves
    ///   `bodyAgeOptOut` as it is, because that one also draws the daily figure as a grown-up every day and takes body age out of
    ///   the reports and exports (R-P7-33): more than "don't show it to me" asks for.
    /// - **On** clears both, in one write, so whoever turned the older "Body age" switch off gets everything back here.
    ///
    /// No stored value is migrated: a person who hid it either way finds the switch off.
    public var showsBodyAge: Bool {
        get { !settings.preferences.hidesAgeLine && !settings.preferences.bodyAgeOptOut }
        set {
            guard newValue != showsBodyAge else { return }
            settings.updatePreferences { preferences in
                preferences.hidesAgeLine = !newValue
                if newValue {
                    preferences.bodyAgeOptOut = false
                }
            }
        }
    }

    /// Body age was turned off with the older switch (`bodyAgeOptOut`), which also keeps the daily figure a grown-up: a preview of
    /// the figure's ages would show nothing then. `showsBodyAge` turned on ends it.
    public var keepsFigureGrownUp: Bool {
        settings.preferences.bodyAgeOptOut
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
