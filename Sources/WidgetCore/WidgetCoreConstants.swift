import Foundation
import SceneEngine

/// widget 进程纯逻辑的常量（阶段 3 Task 14；核对日期 2026-09-23，规格版本 2026-09-12）。
///
/// 场景本身的数值（年龄行 3 秒、字幕上限、条目封顶）不在这里，逐字引用 `SceneConstants.Scene`；这里只放组件读快照、
/// 排时间线时才有的量。规格没给数值的加「裁定值，规格未给」。
public enum WidgetCoreConstants {

    /// 快照有效期终点的当地钟点：**生成时刻之后的第一个 04:00**（阶段 3 计划 Task 14「entries(until: 次日 04:00)」）。
    /// 裁定值，计划只写「次日 04:00」：白天生成的快照两种读法是同一时刻；午夜后才生成的快照（夜里还醒着），「次日」会把
    /// 昨天的画面一直挂到明天凌晨，而那时新周期早已从入睡开始——取「之后第一个 04:00」，当天 04:00 就交给线稿态占位
    ///（规格 10.6「绝不用旧值冒充今日值」）。与 `RestingHeartRateReader`「次日 04:00 之后才把前一天当终值」同一个钟点。
    /// LP4 (30 October 2026): an alias of `SceneConstants.Scene.horizonHour`, which the spirit reading's scene day also uses.
    public static let horizonHour = SceneConstants.Scene.horizonHour

    /// 库打不开（不是版本原因：文件锁、SwiftData 内部错误）时多久再要一次时间线。
    /// 裁定值，规格未给：30 分钟——比 WidgetKit 预算里最密的正常刷新（10 分钟一次的姿态 reload）宽松三倍，偶发故障一天最多多耗 48 次里的零头；
    /// 版本不符、没有快照、快照过期三种占位都不自己重试（`.never`），等主 app 写完快照显式 reload。
    public static let unavailableRetryInterval: TimeInterval = 30 * 60

    /// 全组件唯一的深链目标：app 屏（规格 10.6「全组件只放一个 `widgetURL`，目标是 app 屏」）。
    /// scheme 与 WHOOP 回调 `longroad://whoop/callback` 同一个，在 `App/Info.plist` 的 `CFBundleURLTypes` 注册。
    public static let sceneURLString = "longroad://scene"

    /// `sceneURLString` 的 URL；字面量固定，解析不会失败，失败时组件退回系统默认（打开 app）。
    public static var sceneURL: URL? { URL(string: sceneURLString) }

    /// App Group `UserDefaults` 里组件用到的键。
    public enum Defaults {
        /// 点小人后年龄行显示到何时（`timeIntervalSince1970`，秒）。`ShowAgeLineIntent` 在 widget 进程写，timeline provider 读；主 app 不读。
        public static let ageLineUntilKey = "widget.ageLineUntil"
        /// 主 app 写的设置页偏好（`AppCore.AppPreferences` 的 JSON，键即 `AppCoreConstants.Settings.preferencesDefaultsKey`）；
        /// 组件只读其中的「隐藏年龄行」（`AgeLinePreference`）与「自评」开关（`SelfRatingPreference`，Live Activity 用）。
        public static let appPreferencesKey = "app.preferences"
    }
}
