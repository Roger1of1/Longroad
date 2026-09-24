import FocusSession
import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

/// Live Activity / 灵动岛此刻画什么（规格 10.5「Live Activity」、10.6 家族表最后一行）。纯函数，视图只照着画。
///
/// - **不需要 app 醒来**：内容状态一次带上当前段与下一段，`staleDate` = 当前段结束。`isStale` 时改画下一段的姿态与进度
///   （读段过期 → 走动姿态 + 走动段进度；走动段过期 → 下一读段）。没有下一段（最后一段、运动会话）就停在当前段。
/// - **进度只用形状**：读段倒计时、走动段正计时，都交给系统 `ProgressView(timerInterval:countsDown:)`（`SceneFocusTimer`，
///   与组件计时细线同一口径）；运动会话不给进度（规格 10.5「位置不连续动」）。
/// - **收尾**：成本句到达后显示（ActivityKit `end` 之后内容不再变，句子就留在那里直到撤下）；`awaitingRating` 时放五个自评按钮——
///   一次性控件：`end` 之后不能再 `update`（Task 12 裁定），点过之后按钮仍在，状态机以首击为准、后续忽略。
/// - 锁屏与灵动岛显示同一姿态快照：小人经 `SceneView` 画（`figureParameters`），真美术替换渲染实现后这里自动跟上。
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
    /// 最近一条未来天气转换；没有为 nil。
    public let upcomingWeather: FocusActivityWeather?

    public init(content: LiveActivityContent, isStale: Bool) {
        upcomingWeather = content.upcomingWeather
            .sorted { $0.at < $1.at }
            .lazy
            .compactMap { item in Weather(rawValue: item.weather).map { FocusActivityWeather(at: item.at, weather: $0) } }
            .first

        if content.isEnded {
            posture = .standing
            timer = nil
            ending = Ending(sentence: content.costSentence, awaitingRating: content.awaitingRating)
            return
        }
        ending = nil
        let segment = isStale ? (content.next ?? content.current) : content.current
        guard let segment else {
            posture = Posture(rawValue: content.posture) ?? .standing
            timer = nil
            return
        }
        let interval = segment.start...segment.end
        switch segment.kind {
        case .reading:
            posture = .reading
            timer = SceneFocusTimer(kind: .reading, interval: interval, travel: nil)
        case .walking:
            posture = .walking
            timer = SceneFocusTimer(kind: .walking, interval: interval, travel: nil)
        case .exercising:
            posture = .running
            timer = nil
        }
    }

    /// 一行说明：收尾时是成本句（未到时「专注结束」），进行中按姿态。无度量数字（成本句是规格 10.6 的例外之一，app 进程已按同一
    /// 语言渲染好）。
    public func caption(language: CopyLanguage) -> String {
        if let ending {
            return ending.sentence ?? WidgetCopy.focusEnded.text(language)
        }
        switch posture {
        case .reading: return WidgetCopy.reading.text(language)
        case .walking: return WidgetCopy.walkBreak.text(language)
        case .running: return WidgetCopy.exercising.text(language)
        case .standing, .resting: return WidgetCopy.focusing.text(language)
        }
    }

    /// 自评的五个取值（`FocusConstants.ratingRange`，从拖着腿到精神抖擞）。
    public static let ratingValues: [Int] = Array(FocusConstants.ratingRange)

    /// 姿态快照用的参数：只有姿态来自会话，体型取持平、精神头取 Steady（Live Activity 内容不带这两轴）。
    public var figureParameters: SceneParameters {
        SceneParameters(
            slopeTier: .gentle,
            position: 0,
            projectedPosition: nil,
            weather: nil,
            body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady,
            posture: posture,
            keyframePhase: 0,
            sketch: [],
            figureOpacity: 1,
            subtitle: "",
            ageLine: "",
            sceneVersion: SceneEngine.version
        )
    }
}
