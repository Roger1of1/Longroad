import Foundation

/// 主 app 的「自评」开关在组件进程里的读法（规格 10.5「默认开、可在设置关」；阶段 6 Task 10）：Live Activity 据它决定收尾放不放
/// 五个自评按钮、走动段给不给分段自评（`FocusActivityPresentation(selfRatingEnabled:)`）。与 app 内的结束弹层只有「好」、走动提醒
/// 不带自评动作（阶段 7 裁定 R-P7-B2）同一个开关。
///
/// 与 `AgeLinePreference` 同一做法：偏好由主 app 的 `AppCore.AppPreferences` 整份 JSON 存在 App Group 的
/// `WidgetCoreConstants.Defaults.appPreferencesKey`；组件不链接 AppCore，这里只解 `selfRatingEnabled` 一个键。没存过、解不开、缺这个键
/// 都按「开」——与 `AppPreferences` 的缺省、`AppPreferences.load` 的取舍相同（两边是同一份 JSON，`WidgetCoreTests` 用真 `AppPreferences` 核对）。
public enum SelfRatingPreference {

    private struct Stored: Decodable {
        let selfRatingEnabled: Bool?
    }

    public static func isEnabled(in defaults: UserDefaults) -> Bool {
        guard let data = defaults.data(forKey: WidgetCoreConstants.Defaults.appPreferencesKey),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else {
            return true
        }
        return stored.selfRatingEnabled ?? true
    }
}
