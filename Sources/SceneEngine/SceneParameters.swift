import Foundation
import VitalsCore

/// 一张画的全部参数（规格 10.2「骨架与实现」、11.1 SceneEngine 输出）。`SceneRendering`、widget、app 屏只读它画图，不做任何语义计算；
/// 同一 `SceneParameters` 在任何家族与任何进程画出同一张画（规格 13 确定性测试）。
public struct SceneParameters: Sendable, Equatable, Codable, Hashable {
    /// 坡度档（accessoryInline 的坡度词由它出）。
    public let slopeTier: SlopeTier
    /// 小人位置 u ∈ [0, 1]。
    public let position: Double
    /// 虚线投影 û；仅当 û − u > `SceneConstants.Scene.Projection.minimumGap` 时非 nil。
    public let projectedPosition: Double?
    /// 天气；nil = 天空空白（配 `SketchFlags.emptySky`）。
    public let weather: Weather?
    public let body: BodyShape
    public let spirit: Spirit
    public let posture: Posture
    /// 关键帧相位 ∈ [0, 1)；组件固定 0（只画一帧姿态快照），app 内由 `TimelineView(.animation)` 驱动。
    public let keyframePhase: Double
    /// 线稿态标志。
    public let sketch: SketchFlags
    /// 小人不透明度 ∈ [0.7, 1.0]，按年龄区间半宽；线稿态时仍算出但渲染忽略。
    public let figureOpacity: Double
    /// 字幕行（渲染按家族截断）。
    public let subtitle: String
    /// 点小人才出现的年龄行文案；显示与否由 `SceneTimelineEntry.showsAgeLine` 决定。
    public let ageLine: String
    /// `SceneEngine.version`。
    public let sceneVersion: String
    /// What the figure's spirit means (LP4 Step C, SceneEngine 3.11.0): the current-energy reading `spirit` draws — a valid answer, else
    /// the body's prediction (`.predicted`, "estimated" in text), else unknown — under the strain-day ceiling. nil = the legacy
    /// meaning: spirit is the morning tier's (`.morningTier` compositions, snapshots before 3.11.0, illustrations such as the widget
    /// gallery and `SceneSamples`); text surfaces then name the band nearest to `spirit`. Line-art frames carry
    /// `SpiritReading.notAssessed`. Optional and not encoded when nil, so older payloads decode as nil.
    public let spiritReading: SpiritReading?
    /// The figure's age today (SceneEngine 3.12.0, the daily age's phase 2): which age of the person's figure family the figure is
    /// drawn at (the app and the widgets resolve it to a painted body: `SceneRendering.SceneFigureBody.resolved(family:level:)`).
    /// From `SettlementFacts.figureAge`, the morning's recorded level, fixed for the day; a grown-up's day when body age is off;
    /// nil when there is no level (no record, a sketched figure, snapshots before 3.12.0, illustrations), which draws the reference
    /// figure as before. Independent of `spiritReading`. Optional and not encoded when nil, so older payloads decode as nil and a
    /// composition without a level encodes as before.
    public let figureAge: FigureAgeLevel?
    /// Whether the body is still recovering from a workout (SceneEngine 3.13.0, the action pruning,
    /// `docs/research/2026-11-14-action-pruning.md` section 10): true while the two-process forecast's recovery value E(t) after the
    /// last workout (`SceneInputs.exerciseRecovery`, its end from `ActivityRecognizer`'s `lastExerciseEnd` or a recorded workout) is
    /// above the threshold a seated figure rests by (`SceneConstants.Activity.PostureRule.restingRecoveryThreshold`, the rule
    /// `PostureMapper`'s resting reads), whatever the posture; false with no workout. A state, not a moment: the moving figure plays
    /// its recovering table while it holds (SceneRendering's pose source, FigureRig's `FigurePacks`), and the snapshot's expansion
    /// turns it off when E(t) falls to the threshold (`SceneSnapshot.recoveringUntil`). Not encoded when false, so older payloads
    /// decode as false and a composition without a recent workout encodes as before.
    public let recovering: Bool

    public init(
        slopeTier: SlopeTier,
        position: Double,
        projectedPosition: Double?,
        weather: Weather?,
        body: BodyShape,
        spirit: Spirit,
        posture: Posture,
        keyframePhase: Double,
        sketch: SketchFlags,
        figureOpacity: Double,
        subtitle: String,
        ageLine: String,
        sceneVersion: String,
        spiritReading: SpiritReading? = nil,
        figureAge: FigureAgeLevel? = nil,
        recovering: Bool = false
    ) {
        self.slopeTier = slopeTier
        self.position = position
        self.projectedPosition = projectedPosition
        self.weather = weather
        self.body = body
        self.spirit = spirit
        self.posture = posture
        self.keyframePhase = keyframePhase
        self.sketch = sketch
        self.figureOpacity = figureOpacity
        self.subtitle = subtitle
        self.ageLine = ageLine
        self.sceneVersion = sceneVersion
        self.spiritReading = spiritReading
        self.figureAge = figureAge
        self.recovering = recovering
    }

    /// 坡角（屏幕视角，度）：坡度档的派生量（`SlopeTier.degrees`，坡度表只在 `SceneConstants.Scene.Slope` 一处），不单独存储、不进编码。
    /// Negative descends to the right (Go's downhill since 3.14.0).
    public var slopeDegrees: Double { slopeTier.degrees }

    // MARK: - Coding

    /// The synthesized keys and coding, with `recovering` written only when true (3.13.0): every payload without it decodes as
    /// false, and every composition that is not recovering encodes to the bytes it had before.
    enum CodingKeys: String, CodingKey {
        case slopeTier, position, projectedPosition, weather, body, spirit, posture, keyframePhase, sketch, figureOpacity, subtitle
        case ageLine, sceneVersion, spiritReading, figureAge, recovering
    }

    public init(from decoder: any Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        slopeTier = try c.decode(SlopeTier.self, forKey: .slopeTier)
        position = try c.decode(Double.self, forKey: .position)
        projectedPosition = try c.decodeIfPresent(Double.self, forKey: .projectedPosition)
        weather = try c.decodeIfPresent(Weather.self, forKey: .weather)
        body = try c.decode(BodyShape.self, forKey: .body)
        spirit = try c.decode(Spirit.self, forKey: .spirit)
        posture = try c.decode(Posture.self, forKey: .posture)
        keyframePhase = try c.decode(Double.self, forKey: .keyframePhase)
        sketch = try c.decode(SketchFlags.self, forKey: .sketch)
        figureOpacity = try c.decode(Double.self, forKey: .figureOpacity)
        subtitle = try c.decode(String.self, forKey: .subtitle)
        ageLine = try c.decode(String.self, forKey: .ageLine)
        sceneVersion = try c.decode(String.self, forKey: .sceneVersion)
        spiritReading = try c.decodeIfPresent(SpiritReading.self, forKey: .spiritReading)
        figureAge = try c.decodeIfPresent(FigureAgeLevel.self, forKey: .figureAge)
        recovering = try c.decodeIfPresent(Bool.self, forKey: .recovering) ?? false
    }

    public func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(slopeTier, forKey: .slopeTier)
        try c.encode(position, forKey: .position)
        try c.encodeIfPresent(projectedPosition, forKey: .projectedPosition)
        try c.encodeIfPresent(weather, forKey: .weather)
        try c.encode(body, forKey: .body)
        try c.encode(spirit, forKey: .spirit)
        try c.encode(posture, forKey: .posture)
        try c.encode(keyframePhase, forKey: .keyframePhase)
        try c.encode(sketch, forKey: .sketch)
        try c.encode(figureOpacity, forKey: .figureOpacity)
        try c.encode(subtitle, forKey: .subtitle)
        try c.encode(ageLine, forKey: .ageLine)
        try c.encode(sceneVersion, forKey: .sceneVersion)
        try c.encodeIfPresent(spiritReading, forKey: .spiritReading)
        try c.encodeIfPresent(figureAge, forKey: .figureAge)
        if recovering { try c.encode(true, forKey: .recovering) }
    }
}
