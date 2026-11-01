import FocusSession
import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

/// Live Activity / 灵动岛此刻画什么（规格 10.5「Live Activity」、10.6 家族表最后一行）。纯函数，视图只照着画。
///
/// - **不需要 app 醒来**：内容状态一次带上当前段与下一段，`staleDate` = 当前段结束。`isStale` 时改画下一段的姿态与进度
///   （读段过期 → 走动姿态 + 走动段进度；走动段过期 → 下一读段）。没有下一段（最后一段、运动会话）就停在当前段，直到它的终点：
///   The last segment going stale at its end is the session's timeout (decision 14, Roger, 1 November 2026). Nothing redraws the
///   content after that until the app ends the activity, so it draws the end state without rating figures, not the last
///   segment. A content that went stale earlier (an exercise session at a weather change) cannot redraw at the timeout: one
///   stale date per content, so the app's reconciliation at its next launch stays the backstop (`FocusSessionService`).
/// - **进度只用形状**：读段、走动段的区间（`SceneFocusTimer`，与组件计时细线同一口径）交给系统 `ProgressView(timerInterval:)`；
///   Live Activity 与灵动岛一律正计时、随时间填满（样稿「Every timer fills as time passes」，A2），不看 `countsDown`。
///   运动会话不给进度（规格 10.5「位置不连续动」）。
/// - **收尾**：成本句到达后显示（ActivityKit `end` 之后内容不再变，句子就留在那里直到撤下）；`awaitingRating` 时放五个自评按钮——
///   一次性控件：`end` 之后不能再 `update`（Task 12 裁定），点过之后按钮仍在，状态机以首击为准、后续忽略。
/// - **走动段的分段自评**（阶段 6 裁定 R-P6-11，Task 10）：画的是读书会话的走动段时，`segmentRatingTarget` = 刚结束读段的终点
///  （= 走动段的起点：段表读走交替、首尾相接），视图放五个 `RateSegmentIntent` 按钮，app 进程经 `SegmentRatingTarget` 解析读段序号。
///   画的是哪一段就对哪一段：读段过期改画走动段（`isStale`）时给，走动段过期改画下一读段时不给。读段、运动、收尾都没有。
///   同样是一次性控件（内容不因点过而变），首击为准由实验单元服务保证。
/// - **自评开关**：设置里关掉自评（`selfRatingEnabled`，组件进程经 `SelfRatingPreference` 读 App Group 里的偏好）时，收尾不放自评按钮、
///   走动段不给分段自评——与 app 内的结束弹层只有「好」、走动通知不带自评动作（阶段 7 裁定 R-P7-B2）同一个开关。
/// - **画成笔记本的一条**（D-UI-9；样稿 focus-and-feeling p9、p10）：页边里一个姿势小人（`pose`，生成器出的记号，画师的人设出来后只换资产）、
///   小型大写的标签（`label`）、一句此刻该做什么（`say`）、下一次天色转变、一条系统进度条；收尾时五个评分小人（A3）。锁屏与灵动岛同一个姿势。
/// - **Only weather changes still ahead**: the content's `upcomingWeather` is built when the content is (session start, segment
///   boundaries, the app's clock checks), so by the time the system draws it some of its changes may have passed. The presentation
///   takes the moment it is drawn for (`now`, the widget process's clock when the system renders the activity) and drops every
///   change at or before it. The view is redrawn when the content changes or goes stale, so a passed change can stay up until
///   then; for an exercise session the service sets `staleDate` to the first change (`FocusSessionService`), so the system
///   redraws it right then.
/// - **A stale content names no change** (31 October 2026): going stale is a content's last redraw. Until the app sends a new
///   content nothing draws it again, so any later change it named would still read as upcoming after it had passed (an exercise
///   started at 14:00 with clouds at 14:40 and rain at 16:00, stale at 14:40: "Rain at 16:00" at 17:30). So the stale drawing
///   shows only what stays true; the app's next clock check sends a new content with the changes still ahead, and, for an
///   exercise session, `staleDate` at the next one.
public struct FocusActivityPresentation: Sendable, Equatable {

    /// 收尾内容。
    public struct Ending: Sendable, Equatable {
        /// 成本句；成本还没算出（心率桶未到）为 nil。
        public let sentence: String?
        public let awaitingRating: Bool

        public init(sentence: String?, awaitingRating: Bool) {
            self.sentence = sentence
            self.awaitingRating = awaitingRating
        }
    }

    public let posture: Posture
    /// 读段 / 走动段的计时；运动会话与收尾为 nil。
    public let timer: SceneFocusTimer?
    /// 非 nil = 会话已结束。
    public let ending: Ending?
    /// 最近一条未来天气转换；没有为 nil。Only a change after the moment this is drawn for counts as upcoming, and a stale content
    /// has none (see the type).
    public let upcomingWeather: FocusActivityWeather?
    /// 走动段的分段自评对象：刚结束读段的终点（= 画着的走动段的起点）；不是读书会话的走动段、或自评关着为 nil。
    public let segmentRatingTarget: Date?

    /// `now`: the moment this is drawn for (the caller's clock; no default, so a caller cannot forget it and show a passed change).
    /// `selfRatingEnabled`：设置里的自评开关（缺省开，与 `AppPreferences` 的缺省相同）。
    public init(content: LiveActivityContent, isStale: Bool, now: Date, selfRatingEnabled: Bool = true) {
        // Stale: the last drawing of this content, so no change it named could be taken back once it had passed.
        upcomingWeather = isStale ? nil : Self.firstChange(in: content.upcomingWeather, after: now)

        if content.isEnded {
            posture = .standing
            timer = nil
            ending = Ending(sentence: content.costSentence, awaitingRating: content.awaitingRating && selfRatingEnabled)
            segmentRatingTarget = nil
            return
        }
        if isStale, content.next == nil, let last = content.current, now >= last.end {
            // The session's timeout (type doc): the end state, with no rating to ask for and no cost sentence yet.
            posture = .standing
            timer = nil
            ending = Ending(sentence: nil, awaitingRating: false)
            segmentRatingTarget = nil
            return
        }
        ending = nil
        let segment = isStale ? (content.next ?? content.current) : content.current
        guard let segment else {
            posture = Posture(rawValue: content.posture) ?? .standing
            timer = nil
            segmentRatingTarget = nil
            return
        }
        let interval = segment.start...segment.end
        switch segment.kind {
        case .reading:
            posture = .reading
            timer = SceneFocusTimer(kind: .reading, interval: interval, travel: nil)
            segmentRatingTarget = nil
        case .walking:
            posture = .walking
            timer = SceneFocusTimer(kind: .walking, interval: interval, travel: nil)
            // 走动段只在读书会话里有，紧跟它对着的那个读段：起点即那个读段的终点。
            segmentRatingTarget = selfRatingEnabled ? segment.start : nil
        case .exercising:
            posture = .running
            timer = nil
            segmentRatingTarget = nil
        }
    }

    /// The earliest change after `date` whose weather this build knows.
    private static func firstChange(in upcoming: [UpcomingWeather], after date: Date) -> FocusActivityWeather? {
        let ahead: [UpcomingWeather] = upcoming.filter { $0.at > date }.sorted { $0.at < $1.at }
        for item in ahead {
            if let weather = Weather(rawValue: item.weather) {
                return FocusActivityWeather(at: item.at, weather: weather)
            }
        }
        return nil
    }

    /// 页边里的姿势小人：收尾站着等你评分；进行中按这一段（读段坐在石头上读书、走动段走、运动戴头巾跑）；没有当前段时按内容里的姿态
    ///（读、走、跑同上，站着、歇着与认不出的姿态画站着）。
    public var pose: FocusActivityPose {
        switch posture {
        case .reading: .reading
        case .walking: .walking
        case .running: .running
        case .standing, .resting: .standing
        }
    }

    /// 小型大写的标签：收尾「专注结束」，进行中按姿态（没有当前段时也按内容里的姿态；站着、歇着为「专注中」）。
    public func label(language: CopyLanguage) -> String {
        if ending != nil {
            return WidgetCopy.focusEnded.text(language)
        }
        switch posture {
        case .reading: return WidgetCopy.reading.text(language)
        case .walking: return WidgetCopy.walkBreak.text(language)
        case .running: return WidgetCopy.exercising.text(language)
        case .standing, .resting: return WidgetCopy.focusing.text(language)
        }
    }

    /// 标签下面那一句。进行中是此刻该做什么（无数字）；收尾是 app 进程按同一语言渲染好的成本句（规格 10.6 的例外之一），
    /// 成本还没算出时：等自评就问「这一场过得怎么样」，否则没有这一句（nil）。没有当前段的进行中按内容里的姿态，站着、歇着没有这一句（nil）。
    /// 收尾后不显示「已记下」：ActivityKit `end` 之后内容不再变（D-UI-10 第 16 条）。
    public func say(language: CopyLanguage) -> String? {
        if let ending {
            if let sentence = ending.sentence {
                return sentence
            }
            return ending.awaitingRating ? WidgetCopy.rateSession.text(language) : nil
        }
        switch posture {
        case .reading: return WidgetCopy.readingSay.text(language)
        case .walking: return WidgetCopy.walkSay.text(language)
        case .running: return WidgetCopy.exerciseSay.text(language)
        case .standing, .resting: return nil
        }
    }

    /// `say` is the session's cost sentence, which is read from the person's heart rate: the views mark it `privacySensitive`, as
    /// the app's session-end sheet is, so a locked phone shows it redacted (Roger, 29 October 2026).
    public var sayIsHealthData: Bool {
        ending?.sentence != nil
    }

    /// 那一句就是评分小人那一组的组名（收尾、成本句未到、等自评：`say` 给的是 `WidgetCopy.rateSession`）。读屏在评分组上念一次就够，
    /// 视图把这一句从读屏里藏掉（字照样画着）；成本句、进行中的那一句照常读。
    public var sayRepeatsRatingQuestion: Bool {
        guard let ending else { return false }
        return ending.sentence == nil && ending.awaitingRating
    }

    /// 那一句之下放不放五个评分小人：收尾等自评，或读书会话的走动段（分段自评）。锁屏那一条与灵动岛展开态的高度由系统封顶 160 pt，
    /// 视图据此收紧版面（灵动岛放小人时不写标签那一行）。
    public var showsRatingFigures: Bool {
        if let ending {
            return ending.awaitingRating
        }
        return segmentRatingTarget != nil
    }

    /// 进度条的旁白：读段「Reading progress」、走动段「Walk break progress」；没有进度条（运动、收尾）为 nil。
    public func progressLabel(language: CopyLanguage) -> String? {
        switch timer?.kind {
        case .reading: WidgetCopy.readingProgress.text(language)
        case .walking: WidgetCopy.walkProgress.text(language)
        case nil: nil
        }
    }

}

/// Live Activity 与灵动岛页边里那个小人的姿势（样稿的四个 pose 记号：读书、走动、运动、站着）。视图把它换成 `figure-pose-*` 记号。
public enum FocusActivityPose: String, Sendable, Equatable, CaseIterable {
    /// 坐在石头上、手里一本书。
    case reading
    /// 与评分「还行」同一个轻松的走姿。
    case walking
    /// 帽子换成头巾，带子向后飘成一条线。
    case running
    /// 站着，等你评分。
    case standing
}
