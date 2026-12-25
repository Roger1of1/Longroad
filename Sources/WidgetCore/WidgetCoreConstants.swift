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

    /// The query name of the link below.
    public static let answerQueryName = "answer"

    /// The app, opened while the widget's answer stands (25 December 2026, D-UI-25): the same screen, and what the line at rest was
    /// about in the query, `longroad://scene?answer=recovery`, so that Home goes on from there (`AppLink`). nil, the plain link: the
    /// line at rest, and the day's sentence, which is Home's headline with its number behind it.
    public static func sceneURL(answering part: WidgetFacts.Part?) -> URL? {
        guard let part else { return sceneURL }
        return URL(string: sceneURLString + "?" + answerQueryName + "=" + part.rawValue)
    }

    /// App Group `UserDefaults` 里组件用到的键。
    public enum Defaults {
        /// 点小人后年龄行显示到何时（`timeIntervalSince1970`，秒）。`ShowAgeLineIntent` 在 widget 进程写，timeline provider 读；主 app 不读。
        public static let ageLineUntilKey = "widget.ageLineUntil"
        /// 主 app 写的设置页偏好（`AppCore.AppPreferences` 的 JSON，键即 `AppCoreConstants.Settings.preferencesDefaultsKey`）；
        /// 组件只读其中的「隐藏年龄行」（`AgeLinePreference`）与「自评」开关（`SelfRatingPreference`，Live Activity 用）。
        public static let appPreferencesKey = "app.preferences"
        /// The cycle whose picture the widget drew last and when it first drew it (`FreshPictureMark`, JSON). Written and read by the
        /// timeline provider in the widget process only; device-local (not in backups), cleared by Delete All Data with the App Group.
        public static let freshPictureKey = "widget.freshPicture"
        /// The last touch that was answered (`WidgetTap`, JSON). Written by `PictureWordsIntent` and read by the drawn widget's
        /// timeline provider, both in the widget process; device-local (not in backups), cleared by Delete All Data with the App Group.
        public static let tapKey = "widget.tap"
    }

    /// Smart Stack relevance of the timeline entries (`SceneWidgetRelevance`, WG-1, 1 November 2026). WidgetKit compares the
    /// scores of this widget's entries across its current and past timelines and only their relative difference counts, so the
    /// scale is fixed here.
    public enum Relevance {
        /// How long after the widget first draws a new cycle's picture (the morning settlement) that picture counts as new.
        /// Ruled value, not in the spec: about two hours, as research note 06 (Rec W-1) proposes; the morning picture is news while
        /// the day gets going, after that it is the ordinary one.
        public static let freshPictureWindow: TimeInterval = 2 * 3_600
        /// A scene entry inside that window. Ruled value, not in the spec: a hundred times `otherScore`.
        public static let freshPictureScore: Float = 100
        /// Every other entry, placeholders included. Ruled value, not in the spec: low but above zero; a score of zero or less tells
        /// WidgetKit never to consider rotating the widget up, which is more than "less relevant".
        public static let otherScore: Float = 1
    }
}
