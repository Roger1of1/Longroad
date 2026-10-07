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
/// - **走动段的分段自评**（阶段 6 裁定 R-P6-11，Task 10）：画的是读书会话的走动段时，`segmentRatingTarget` = 刚结束读段的终点
///  （= 走动段的起点：段表读走交替、首尾相接），视图放五个 `RateSegmentIntent` 按钮，app 进程经 `SegmentRatingTarget` 解析读段序号。
///   画的是哪一段就对哪一段：读段过期改画走动段（`isStale`）时给，走动段过期改画下一读段时不给。读段、运动、收尾都没有。
///   同样是一次性控件（内容不因点过而变），首击为准由实验单元服务保证。
/// - **自评开关**：设置里关掉自评（`selfRatingEnabled`，组件进程经 `SelfRatingPreference` 读 App Group 里的偏好）时，收尾不放自评按钮、
///   走动段不给分段自评——与 app 内的结束弹层只有「好」、走动通知不带自评动作（阶段 7 裁定 R-P7-B2）同一个开关。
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
    /// 走动段的分段自评对象：刚结束读段的终点（= 画着的走动段的起点）；不是读书会话的走动段、或自评关着为 nil。
    public let segmentRatingTarget: Date?

    /// `selfRatingEnabled`：设置里的自评开关（缺省开，与 `AppPreferences` 的缺省相同）。
    public init(content: LiveActivityContent, isStale: Bool, selfRatingEnabled: Bool = true) {
        upcomingWeather = content.upcomingWeather
            .sorted { $0.at < $1.at }
            .lazy
            .compactMap { item in Weather(rawValue: item.weather).map { FocusActivityWeather(at: item.at, weather: $0) } }
            .first

        if content.isEnded {
            posture = .standing
            timer = nil
            ending = Ending(sentence: content.costSentence, awaitingRating: content.awaitingRating && selfRatingEnabled)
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
