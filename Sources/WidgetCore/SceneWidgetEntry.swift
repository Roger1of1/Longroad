import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

/// 组件时间线的一条（阶段 3 计划 Task 14 `SceneEntry` 的内容；widget target 只把它包成 `TimelineEntry`）。
///
/// 画面全在 `parameters` 里（UI 只读，规格 10.6）；其余字段只决定叠在场景外的东西：年龄行、专注按钮、计时细线、占位句。
/// 计划原签名是 `session: FocusSessionState?` 与 `placeholderReason: String?`：组件读不到 `FocusSessionState`
///（行 → 状态的映射在 AppCore，widget 不链接），按钮也只需要「此刻会话在不在」，故收窄为 `focusActive`；占位原因改为枚举。
public struct SceneWidgetEntry: Sendable, Equatable {
    public let date: Date
    public let parameters: SceneParameters
    /// 点小人后的 3 秒窗内为真，且年龄行文案非空（规格 10.2）。
    public let showsAgeLine: Bool
    /// 此刻有进行中的会话：按钮显示「结束专注」。
    public let focusActive: Bool
    /// 读段倒计时 / 走动段计时（`SceneFocusTimer.current(in:at:)`）；不在读 / 走段里为 nil。
    public let focusTimer: SceneFocusTimer?
    /// What that session has the person do (`SceneWidgetFocus.session(at:timer:)`, 25 December 2026, D-UI-25): the widget says it in the
    /// day's sentence's place. nil: none runs, or a placeholder.
    public let session: WidgetFacts.Session?
    /// 非 nil = 画的是占位线稿。
    public let placeholder: SceneWidgetPlaceholder?
    /// The words in the Home Screen widget's sky and what a touch on him does (`SceneWidgetTimeline.withWords`, 25 December 2026);
    /// nil: this widget says nothing there (the Lock Screen, the public Release build's widget, placeholders), and its caption, its
    /// focus button and its age line are what they were.
    public let line: WidgetLine?

    public init(
        date: Date,
        parameters: SceneParameters,
        showsAgeLine: Bool,
        focusActive: Bool,
        focusTimer: SceneFocusTimer?,
        session: WidgetFacts.Session? = nil,
        placeholder: SceneWidgetPlaceholder?,
        line: WidgetLine? = nil
    ) {
        self.date = date
        self.parameters = parameters
        self.showsAgeLine = showsAgeLine
        self.focusActive = focusActive
        self.focusTimer = focusTimer
        self.session = session
        self.placeholder = placeholder
        self.line = line
    }

    /// 权益锁定（阶段 5 B 线 R-P5-B6；阶段 6 Task 11）：画的是占位线稿（绝不显示上次的场景）+ 锁定句，由占位原因 `.locked` 表达。
    public var isLocked: Bool {
        placeholder == .locked
    }

    /// 锁定条目：线稿 + 锁定句（「Unlock in Longroad」）、没有专注按钮、不能点小人（阶段 6 Task 11，第 3.6 节）。
    public static func locked(at date: Date) -> SceneWidgetEntry {
        .placeholder(.locked, at: date)
    }

    /// 一条占位条目：线稿 + 「打开 app」（锁定是锁定句）。只有快照过期时保留会话状态（按钮还在）。
    public static func placeholder(_ reason: SceneWidgetPlaceholder, at date: Date, focusActive: Bool = false) -> SceneWidgetEntry {
        SceneWidgetEntry(
            date: date,
            parameters: SceneWidgetPlaceholder.parameters,
            showsAgeLine: false,
            focusActive: reason.allowsFocusButton && focusActive,
            focusTimer: nil,
            placeholder: reason
        )
    }

    /// 组件库里的示意画（`TimelineProvider.placeholder(in:)` 与 `getSnapshot` 的预览）：Steady 的平地（a gentle slope until SceneEngine
    /// 3.14.0）、晴、持平体型、走在路上、前方一段虚线。
    /// 不是任何人的数据，只让用户在添加组件时看到它长什么样。
    public static func gallery(at date: Date) -> SceneWidgetEntry {
        SceneWidgetEntry(
            date: date,
            parameters: SceneParameters(
                slopeTier: .steady,
                position: 0.4,
                projectedPosition: 0.7,
                weather: .clear,
                body: .level,
                spirit: SceneConstants.Scene.SpiritByTier.steady,
                posture: .walking,
                keyframePhase: 0,
                sketch: [],
                figureOpacity: 1,
                subtitle: "",
                ageLine: "",
                sceneVersion: SceneEngine.version
            ),
            showsAgeLine: false,
            focusActive: false,
            focusTimer: nil,
            placeholder: nil
        )
    }

    /// The sample above as the drawn widget draws a day (25 December 2026, D-UI-25: he walks by day, and nothing marks where he should
    /// be by bedtime), without a word: what WidgetKit shows on the Home Screen until the first timeline is there, where a sentence
    /// would be read as the person's own.
    public static func gallerySamplePicture(at date: Date) -> SceneWidgetEntry {
        gallery(at: date).pictured
    }

    /// The same picture with the line it stands for in its sky, for the add-widget gallery (plan 3.8.4).
    public static func gallerySample(at date: Date, language: CopyLanguage) -> SceneWidgetEntry {
        gallerySamplePicture(at: date).saying(WidgetLine(words: WidgetFacts.Words(line: WidgetFacts.sample(language))))
    }

    /// 是否画专注按钮：真场景总画；占位只在快照过期时画（`SceneWidgetPlaceholder.allowsFocusButton`），锁定不画。A widget with words in its sky
    /// (`line`) has none: there a touch answers or opens the app, nothing else (25 December 2026, D-UI-25).
    public var showsFocusButton: Bool {
        line == nil && (placeholder?.allowsFocusButton ?? true)
    }

    /// 点小人能否出年龄行：真场景且有文案（「校准中」也算文案，规格 10.2）。占位（含锁定）一律不叠点击区。Not on a widget with words in its
    /// sky, whose own control stands over him.
    public var allowsAgeLineTap: Bool {
        line == nil && placeholder == nil && !parameters.ageLine.isEmpty
    }

    /// 字幕位置的一行（规格 10.6「字幕行」）：年龄行 > 占位句（锁定时是锁定句）> the focus session's line > 字幕；都没有为 nil。
    /// 字幕按家族与语言截断到 `maxSubtitleCharacters`（`SceneConstants.Scene.Subtitle.maxSmall(_:)` / `maxMedium(_:)`），
    /// 年龄行与占位句不截（它们短且必须完整）。年龄行与字幕是 app 进程渲染好的字；占位句按 `language` 渲染（阶段 5 copy-en）。None on a widget
    /// with words in its sky (`line`): they are its one line.
    public func caption(
        maxSubtitleCharacters: Int, calendar: Calendar = .autoupdatingCurrent, language: CopyLanguage
    ) -> SceneWidgetCaption? {
        guard line == nil else { return nil }
        if showsAgeLine, placeholder == nil {
            return .ageLine(parameters.ageLine)
        }
        if let placeholder {
            return .placeholder(placeholder.message(language: language))
        }
        let day: String = session.map { WidgetFacts.line($0, calendar: calendar, language: language) } ?? parameters.subtitle
        let subtitle = SceneWidgetCaption.truncated(day, to: maxSubtitleCharacters)
        return subtitle.isEmpty ? nil : .subtitle(subtitle)
    }
}
