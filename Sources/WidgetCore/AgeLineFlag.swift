import Foundation
import SceneEngine

/// 组件里「点小人出年龄行」的标志（规格 10.2：「组件里的点击走 `Button(intent:)`，intent 只翻转一个"显示年龄行"的标志
/// 并放两个 timeline 条目（现在显示、3 秒后收回）」）。
///
/// `ShowAgeLineIntent` 在 **widget 进程**执行、只写这一个 App Group 键；WidgetKit 在 intent 之后自动要一次时间线，
/// provider 读它、与快照的 `ageLineUntil` 合并后由展开器放出两条。不唤醒主 app、不写库、不经 `ReloadBudget`
///（规格 10.6「`Button(intent:)` 触发的 reload 不计预算」）。文案（「比实际 −3 岁 (35–39)」或「校准中」）已在快照的参数里。
public enum AgeLineFlag {

    /// 记下「从 `now` 起显示 `SceneConstants.Scene.ageLineDuration`（3 秒）」。设置里隐藏了年龄行（`AgeLinePreference`）时什么都不写。
    public static func show(at now: Date, in defaults: UserDefaults) {
        guard !AgeLinePreference.hidesAgeLine(in: defaults) else { return }
        let until = now.addingTimeInterval(SceneConstants.Scene.ageLineDuration)
        defaults.set(until.timeIntervalSince1970, forKey: WidgetCoreConstants.Defaults.ageLineUntilKey)
    }

    /// 标志里的「显示到何时」；从没写过为 nil（是否已过去由调用方按 now 判）。
    public static func until(in defaults: UserDefaults) -> Date? {
        guard defaults.object(forKey: WidgetCoreConstants.Defaults.ageLineUntilKey) != nil else { return nil }
        return Date(timeIntervalSince1970: defaults.double(forKey: WidgetCoreConstants.Defaults.ageLineUntilKey))
    }
}
