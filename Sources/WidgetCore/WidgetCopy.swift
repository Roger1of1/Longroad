import Foundation
import VitalsCore

/// 组件与 Live Activity 上的字（阶段 5 copy-en）：widget 视图只从这里取，语言由 widget 进程在边界上决定一次
///（`WidgetLanguage.current`），画什么的判定仍在各呈现类型里（`SceneWidgetPlaceholder`、`SceneWidgetInline`、
/// `FocusActivityPresentation`、`FocusActivityWeather`）。无度量数字（规格 10.6）。
public enum WidgetCopy {

    /// 组件库里的名字与说明（`configurationDisplayName` / `description`）。名字是组件的专名，照 Apple 的惯例保留标题式大写
    ///（D-UI-10 第 18 条「英文一律 sentence case」的例外，同 App Intents 的标题）；其余的字都是 sentence case。
    public static let displayName = LocalizedCopy(en: "Hillside Walker", zhHans: "山坡小人")
    public static let description = LocalizedCopy(
        en: "Today's slope, how far you've come, and your energy ahead.", zhHans: "今天的坡、走到了哪、接下来的精神。"
    )

    /// The drawn-figure prototype's name and description in the widget gallery (D-UI-21; registered only in the Internal and Beta
    /// builds, `DrawnFigureDrawing`). The name is the one Roger is given, written as the prototype's label rather than in title case.
    public static let drawnPrototypeName = LocalizedCopy(en: "Longroad — drawn figure (prototype)", zhHans: "Longroad 手绘小人（原型）")
    public static let drawnPrototypeDescription = LocalizedCopy(
        en: "The figure as a drawing: standing, sitting or catching its breath, as your day goes.",
        zhHans: "画出来的小人：随你的状态站着、坐着或歇口气。"
    )

    /// The motion test's name and description in the widget gallery (the night of 18 November 2026; registered only in the
    /// Internal and Beta builds beside the prototype, `MotionTestWidget`): the drawn walk always playing on a plain sky, so a look
    /// tells whether the Home Screen plays the loop at all.
    public static let motionTestName = LocalizedCopy(en: "Longroad — motion test (MVP)", zhHans: "Longroad 动画测试（MVP）")
    public static let motionTestDescription = LocalizedCopy(
        en: "A test: the drawn figure walks without stopping, to see whether the Home Screen plays it.",
        zhHans: "测试：手绘小人一直走，看主屏幕能不能播。"
    )

    /// 专注按钮（规格 10.5、10.6：组件上唯一的按钮）。
    public static let startFocus = LocalizedCopy(en: "Start focus", zhHans: "开始专注")
    public static let endFocus = LocalizedCopy(en: "End focus", zhHans: "结束专注")

    /// 小人上的透明按钮（点小人出年龄行，规格 10.2）的旁白。
    public static let figure = LocalizedCopy(en: "Figure", zhHans: "小人")
    public static let showAgeLineHint = LocalizedCopy(en: "Shows your age line for three seconds", zhHans: "显示三秒年龄行")

    /// 会话进度条的旁白（进度只用形状，规格 10.6）。
    public static let readingProgress = LocalizedCopy(en: "Reading progress", zhHans: "读段进度")
    public static let walkProgress = LocalizedCopy(en: "Walk break progress", zhHans: "走动段进度")

    /// Live Activity 与灵动岛的小型大写标签（`FocusActivityPresentation.label`）：收尾、读段、走动段、运动；姿态是站着或歇着
    ///（没有当前段、内容里也不是读走跑的姿态）时「Focusing」。
    /// 中文与 app 的会话条目同一套词（`SessionProgress.title`：在读书、起身走走、在运动）。
    public static let focusEnded = LocalizedCopy(en: "Focus ended", zhHans: "专注结束")
    public static let reading = LocalizedCopy(en: "Reading", zhHans: "在读书")
    public static let walkBreak = LocalizedCopy(en: "Walk break", zhHans: "起身走走")
    public static let exercising = LocalizedCopy(en: "Exercising", zhHans: "在运动")
    public static let focusing = LocalizedCopy(en: "Focusing", zhHans: "专注中")

    /// 标签下面那一句：此刻该做什么（样稿 focus-and-feeling p9、p10；`FocusActivityPresentation.say`，例外 E8）。
    /// 计时只用形状、不出数字（A2），这几句也不带数字。两种语言都与 app 首页会话条目的那一句同字（目录的 `focus.reading.title`、
    /// `focus.walk.title`、`focus.exercise.title`；组件不链接目录，由 `WidgetCopyTests` 逐字钉住）。
    public static let readingSay = LocalizedCopy(en: "Read till the page is full", zhHans: "读到这一页写满")
    public static let walkSay = LocalizedCopy(en: "Stand up and walk", zhHans: "站起来走一走")
    public static let exerciseSay = LocalizedCopy(en: "Ends on its own when you stop", zhHans: "你停下它就自己结束")

    /// 五个评分小人那一组的问题（A3）：读屏读它；收尾时成本句还没到、又在等自评，标签下那一句也是它。
    /// 与 app 的结束弹层（`focus.endSheet.question`）、走动段的分段自评（`focus.segmentRating.prompt`）同一句。
    public static let rateSession = LocalizedCopy(en: "How did this session feel?", zhHans: "这一场过得怎么样？")
    public static let rateSegment = LocalizedCopy(en: "How did that reading stretch feel?", zhHans: "刚才这段读得怎么样？")

    /// 占位时的那句「打开 app」（`SceneWidgetPlaceholder.message`）。
    public static let openToUpdate = LocalizedCopy(en: "Open Longroad to update", zhHans: "打开 Longroad 完成更新")
    public static let openApp = LocalizedCopy(en: "Open Longroad", zhHans: "打开 Longroad")
    /// 锁定时的那句（`SceneWidgetPlaceholder.locked`，阶段 6 Task 11）：解锁、试用都在 app 里（付费墙），组件只指过去。
    /// 不点名夜间来源（只戴 Apple Watch 的人也会看到，R-P6-36），产品名是 Longroad（R-P6-33）。
    public static let locked = LocalizedCopy(en: "Unlock in Longroad", zhHans: "在 Longroad 里解锁")

    /// Live Activity 上的未来天气转换（`FocusActivityWeather.word`）：英文词在钟点前（「Rain at 3:30 PM」），中文在钟点后
    ///（「15:30 转雨」）。天空是精神预报的比喻，不是真实天气（规格 10.3）。
    public static let turnsClear = LocalizedCopy(en: "Clearing at", zhHans: "转晴")
    public static let turnsCloudy = LocalizedCopy(en: "Clouds at", zhHans: "转多云")
    public static let turnsRainy = LocalizedCopy(en: "Rain at", zhHans: "转雨")

    /// 全部（目录测试逐条核对两种语言齐全、无数字、无禁用词）。
    public static let catalog: [CopyEntry] = [
        CopyEntry("widget.displayName", displayName),
        CopyEntry("widget.description", description),
        CopyEntry("widget.drawnPrototype.name", drawnPrototypeName),
        CopyEntry("widget.drawnPrototype.description", drawnPrototypeDescription),
        CopyEntry("widget.motionTest.name", motionTestName),
        CopyEntry("widget.motionTest.description", motionTestDescription),
        CopyEntry("widget.startFocus", startFocus),
        CopyEntry("widget.endFocus", endFocus),
        CopyEntry("widget.figure", figure),
        CopyEntry("widget.showAgeLineHint", showAgeLineHint),
        CopyEntry("widget.readingProgress", readingProgress),
        CopyEntry("widget.walkProgress", walkProgress),
        CopyEntry("widget.focusEnded", focusEnded),
        CopyEntry("widget.reading", reading),
        CopyEntry("widget.walkBreak", walkBreak),
        CopyEntry("widget.exercising", exercising),
        CopyEntry("widget.focusing", focusing),
        CopyEntry("widget.say.reading", readingSay),
        CopyEntry("widget.say.walk", walkSay),
        CopyEntry("widget.say.exercise", exerciseSay),
        CopyEntry("widget.rate.session", rateSession),
        CopyEntry("widget.rate.segment", rateSegment),
        CopyEntry("widget.openToUpdate", openToUpdate),
        CopyEntry("widget.openApp", openApp),
        CopyEntry("widget.locked", locked),
        CopyEntry("widget.weather.clear", turnsClear),
        CopyEntry("widget.weather.cloudy", turnsCloudy),
        CopyEntry("widget.weather.rain", turnsRainy),
    ]
}
