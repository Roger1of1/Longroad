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
    /// The figure's opacity. Always 1 since SceneEngine 3.15.0 (D-UI-25: a person is never drawn pale because a number is unsure);
    /// until then 0.7 to 1 by the width of the body-age range. Kept in the encoding, which only grows; a sketch's own faintness is
    /// the renderer's.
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
    /// Why the figure has that age today (SceneEngine 3.15.0, D-UI-25): the reason of the same morning record `figureAge` comes
    /// from (`SettlementFacts.figureAgeCause`), so the widget can answer a tap with it and the reason can never be another day's.
    /// nil whenever `figureAge` is, when body age is off (a grown-up's day then, whatever the record says), and in snapshots before
    /// 3.15.0. Nothing is drawn from it. Optional and not encoded when nil.
    public let figureAgeCause: FigureAgeCause?
    /// Who he was last (SceneEngine 3.16.0, D-UI-35), while today's age is not known: past the twenty hours of a night
    /// (`AppCore.LastNight`), before the watch has synced in the morning, on a day without the watch, on the no-data sketch. The person
    /// is then drawn as he was (`drawnFigureAge`), and nothing is said of his age. Until 3.15.0 he became the reference figure, a child,
    /// from one moment to the next. nil whenever `figureAge` is known, where no morning ever had a level, and in snapshots before
    /// 3.16.0. Optional and not encoded when nil.
    public let lastFigureAge: FigureAgeLevel?
    /// Whether the body is still recovering from a workout (SceneEngine 3.13.0, the action pruning,
    /// `docs/research/2026-11-14-action-pruning.md` section 10): true while the two-process forecast's recovery value E(t) after the
    /// last workout (`SceneInputs.exerciseRecovery`, its end from `ActivityRecognizer`'s `lastExerciseEnd` or a recorded workout) is
    /// above the threshold a seated figure rests by (`SceneConstants.Activity.PostureRule.restingRecoveryThreshold`, the rule
    /// `PostureMapper`'s resting reads), whatever the posture; false with no workout. A state, not a moment: the moving figure plays
    /// its recovering table while it holds (SceneRendering's pose source, FigureRig's `FigurePacks`), and the snapshot's expansion
    /// turns it off when E(t) falls to the threshold (`SceneSnapshot.recoveringUntil`). Not encoded when false, so older payloads
    /// decode as false and a composition without a recent workout encodes as before.
    public let recovering: Bool
    /// What `subtitle` asks for (SceneEngine 3.15.0, D-UI-25), for the surface that says which number is behind it: the Home Screen
    /// widget (`WidgetFacts`). nil when the sentence is not the day's advice (a word about the connection, a night
    /// still awaited), when there is no sentence, and in snapshots before 3.15.0; the sentence itself is shown then. Optional and
    /// not encoded when nil.
    public let advice: DayAdvice?
    /// The day's numbers beside the person's usual ones (SceneEngine 3.15.0, D-UI-25; `VitalsCore.DayReadout`), for the surface that has
    /// no store to read them from: the Home Screen widget, whose line says them ("Slept 5h 50m, usually 7h 36m"). From the
    /// settlement's own report (`SceneInputs.readout`), so they are of the night the picture stands on and never of another one. nil
    /// where none is known and in snapshots before 3.15.0. Nothing is drawn from them. Optional and not encoded when nil.
    public let readout: DayReadout?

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
        figureAgeCause: FigureAgeCause? = nil,
        lastFigureAge: FigureAgeLevel? = nil,
        recovering: Bool = false,
        advice: DayAdvice? = nil,
        readout: DayReadout? = nil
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
        self.figureAgeCause = figureAgeCause
        self.lastFigureAge = figureAge == nil ? lastFigureAge : nil
        self.recovering = recovering
        self.advice = subtitle.isEmpty ? nil : advice
        self.readout = readout
    }

    /// 坡角（屏幕视角，度）：坡度档的派生量（`SlopeTier.degrees`，坡度表只在 `SceneConstants.Scene.Slope` 一处），不单独存储、不进编码。
    /// Negative descends to the right (Go's downhill since 3.14.0).
    public var slopeDegrees: Double { slopeTier.degrees }

    /// The age whoever draws the person draws him at: today's, or who he was last while today's is not known (3.16.0); nil only where
    /// nobody was ever known, which draws the reference figure. What is said of his age reads `figureAge`, never this.
    public var drawnFigureAge: FigureAgeLevel? { figureAge ?? lastFigureAge }

    // MARK: - Coding

    /// The synthesized keys and coding, with `recovering` written only when true (3.13.0): every payload without it decodes as
    /// false, and every composition that is not recovering encodes to the bytes it had before.
    enum CodingKeys: String, CodingKey {
        case slopeTier, position, projectedPosition, weather, body, spirit, posture, keyframePhase, sketch, figureOpacity, subtitle
        case ageLine, sceneVersion, spiritReading, figureAge, figureAgeCause, lastFigureAge, recovering, advice, readout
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
        figureAgeCause = try c.decodeIfPresent(FigureAgeCause.self, forKey: .figureAgeCause)
        lastFigureAge = try c.decodeIfPresent(FigureAgeLevel.self, forKey: .lastFigureAge)
        recovering = try c.decodeIfPresent(Bool.self, forKey: .recovering) ?? false
        advice = try c.decodeIfPresent(DayAdvice.self, forKey: .advice)
        readout = try c.decodeIfPresent(DayReadout.self, forKey: .readout)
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
        try c.encodeIfPresent(figureAgeCause, forKey: .figureAgeCause)
        try c.encodeIfPresent(lastFigureAge, forKey: .lastFigureAge)
        if recovering { try c.encode(true, forKey: .recovering) }
        try c.encodeIfPresent(advice, forKey: .advice)
        try c.encodeIfPresent(readout, forKey: .readout)
    }
}
