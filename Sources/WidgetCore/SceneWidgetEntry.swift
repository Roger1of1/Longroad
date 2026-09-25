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
    /// 非 nil = 画的是占位线稿。
    public let placeholder: SceneWidgetPlaceholder?
    /// 权益锁定（阶段 5 B 线 R-P5-B6）：画的是占位线稿（绝不显示上次的场景），UI 阶段据此画锁。
    public let isLocked: Bool

    public init(
        date: Date,
        parameters: SceneParameters,
        showsAgeLine: Bool,
        focusActive: Bool,
        focusTimer: SceneFocusTimer?,
        placeholder: SceneWidgetPlaceholder?,
        isLocked: Bool = false
    ) {
        self.date = date
        self.parameters = parameters
        self.showsAgeLine = showsAgeLine
        self.focusActive = focusActive
        self.focusTimer = focusTimer
        self.placeholder = placeholder
        self.isLocked = isLocked
    }

    /// 锁定条目：线稿 + 「打开 app」、没有专注按钮、不能点小人，`isLocked = true`。
    public static func locked(at date: Date) -> SceneWidgetEntry {
        SceneWidgetEntry(
            date: date, parameters: SceneWidgetPlaceholder.parameters, showsAgeLine: false, focusActive: false,
            focusTimer: nil, placeholder: .noScene, isLocked: true
        )
    }

    /// 一条占位条目：线稿 + 「打开 app」。只有快照过期时保留会话状态（按钮还在）。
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

    /// 组件库里的示意画（`TimelineProvider.placeholder(in:)` 与 `getSnapshot` 的预览）：缓坡、晴、持平体型、走在路上、前方一段虚线。
    /// 不是任何人的数据，只让用户在添加组件时看到它长什么样。
    public static func gallery(at date: Date) -> SceneWidgetEntry {
        SceneWidgetEntry(
            date: date,
            parameters: SceneParameters(
                slopeTier: .gentle,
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

    /// 是否画专注按钮：真场景总画；占位只在快照过期时画（`SceneWidgetPlaceholder.allowsFocusButton`）。
    public var showsFocusButton: Bool {
        placeholder?.allowsFocusButton ?? true
    }

    /// 点小人能否出年龄行：真场景且有文案（「校准中」也算文案，规格 10.2）。
    public var allowsAgeLineTap: Bool {
        placeholder == nil && !parameters.ageLine.isEmpty
    }

    /// 字幕位置的一行（规格 10.6「字幕行」）：年龄行 > 占位句 > 字幕；都没有为 nil。
    /// 字幕按家族与语言截断到 `maxSubtitleCharacters`（`SceneConstants.Scene.Subtitle.maxSmall(_:)` / `maxMedium(_:)`），
    /// 年龄行与占位句不截（它们短且必须完整）。年龄行与字幕是 app 进程渲染好的字；占位句按 `language` 渲染（阶段 5 copy-en）。
    public func caption(maxSubtitleCharacters: Int, language: CopyLanguage) -> SceneWidgetCaption? {
        if showsAgeLine, placeholder == nil {
            return .ageLine(parameters.ageLine)
        }
        if let placeholder {
            return .placeholder(placeholder.message(language: language))
        }
        let subtitle = SceneWidgetCaption.truncated(parameters.subtitle, to: maxSubtitleCharacters)
        return subtitle.isEmpty ? nil : .subtitle(subtitle)
    }
}
