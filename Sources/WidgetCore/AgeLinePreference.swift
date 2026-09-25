import Foundation

/// 主 app 的「隐藏年龄行」设置在组件进程里的读法（规格 10.2「设置里可隐藏」；阶段 3 计划 Task 15 设置页）。
///
/// 偏好由主 app 的 `AppCore.AppPreferences` 整份 JSON 存在 App Group 的 `WidgetCoreConstants.Defaults.appPreferencesKey`；
/// 组件不链接 AppCore，这里只解其中两个键（`hidesAgeLine`；阶段 7 Task 7 起还有 `bodyAgeOptOut`——关闭身体年龄隐含隐藏年龄行），
/// 其余字段不看。没存过、解不开、缺这个键都按「不隐藏」——
/// 与 `AppPreferences.load` 同一取舍（解不开不是用户能修的错）。两边是同一份 JSON 由 `WidgetCoreTests` 用真 `AppPreferences` 核对。
///
/// 开着时：`ShowAgeLineIntent` 不写标志（`AgeLineFlag.show`），时间线展开忽略标志与快照里的 `ageLineUntil`、小人上不叠点击区
///（`SceneWidgetPlanner.timeline(hidesAgeLine:)`）。
public enum AgeLinePreference {

    private struct Stored: Decodable {
        let hidesAgeLine: Bool?
        let bodyAgeOptOut: Bool?
    }

    public static func hidesAgeLine(in defaults: UserDefaults) -> Bool {
        guard let data = defaults.data(forKey: WidgetCoreConstants.Defaults.appPreferencesKey),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else {
            return false
        }
        return (stored.hidesAgeLine ?? false) || (stored.bodyAgeOptOut ?? false)
    }
}
