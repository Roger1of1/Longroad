## Task 8：SceneEngine——坡度、位置、体型平滑、精神头、线稿态 → `SceneParameters`；时间线展开

**目标**：把结算事实、阶梯、日内步数、识别状态、天气、会话状态与时刻合成一个 `SceneParameters`，并把当日时刻表展开成组件条目。

**Files**
- `Sources/SceneEngine/SlopeTier.swift`、`BodyShape.swift`、`BodyShapeState.swift`、`BodyShapeSmoother.swift`、`Spirit.swift`、`SpiritMapper.swift`、`SketchFlags.swift`、`SettlementFacts.swift`、`SceneInputs.swift`、`SceneParameters.swift`、`PositionMapper.swift`、`SceneComposer.swift`、`PostureInterval.swift`、`SceneSnapshot.swift`、`SceneTimelineEntry.swift`、`SceneTimelineBuilder.swift`、`SceneConstants+Scene.swift`
- `Tests/SceneEngineTests/SceneComposerTests.swift`、`BodyShapeTests.swift`、`TimelineTests.swift`

**Interfaces**

Consumes：`MicrolifeLadder`、`StatusTier`（VitalsCore）；Task 6 `Weather`、`WeatherTransition`；Task 7 `ActivityRecognizerState`、`Posture`、`PostureMapper`、`SessionOverride`。

Produces：
```swift
public enum SlopeTier: String, Sendable, Codable, CaseIterable { case flat, gentle, uphill, steep; public var degrees: Double { get }; public init(tier: StatusTier?) }
public struct BodyShape: Sendable, Equatable, Codable, Hashable {
    public let spineCurvature: Double     // κ ∈ [0, 1]
    public let strideScale: Double        // σ
    public let backpackWeight: Double     // ρ
    public let usesCane: Bool
    public static let level: BodyShape
}
public struct BodyShapeState: Sendable, Equatable, Codable {
    public var smoothedDelta: Double?; public var lastWeekIndex: Int?; public var caneOn: Bool
    public init()
}
public enum BodyShapeSmoother {
    public static func update(_ state: inout BodyShapeState, posteriorDelta: Double, weekIndex: Int)   // 同一 weekIndex 重复调用无副作用
    public static func shape(for state: BodyShapeState, isCalibrating: Bool) -> BodyShape
}
public struct Spirit: Sendable, Equatable, Codable, Hashable { public let eyeBrightness, headPitchDegrees, footLift, cadenceScale: Double }
public enum SpiritMapper { public static func spirit(for tier: StatusTier?) -> Spirit }   // nil → steady
public struct SketchFlags: OptionSet, Sendable, Codable, Hashable {
    public static let dashedGround, emptySky, figureSketch, lockedBody: SketchFlags
}
public struct SettlementFacts: Sendable, Equatable, Codable {
    public let statusTier: StatusTier?; public let isProvisional: Bool; public let isScored: Bool
    public let hasSleepRecord: Bool; public let watchWornYesterday: Bool
    public let isAgeCalibrating: Bool; public let ageDisplayDelta: Int?; public let ageHalfWidth: Double; public let ageLine: String
    public let isTravel: Bool
    public init(...)
}
public struct SceneInputs: Sendable, Equatable, Codable {
    public let facts: SettlementFacts
    public let ladder: MicrolifeLadder
    public let stepsNow: Double?                   // nil = HealthKit 读不到
    public let stepRatePerMinute120: Double?
    public let minutesUntilHabitualBedtime: Double?
    public let activity: ActivityRecognizerState
    public let exerciseRecovery: Double            // E(now)
    public let weather: Weather?                   // nil = 天空空白
    public let body: BodyShapeState
    public let session: SessionOverride?
    public let subtitle: String
    public let now: Date; public let habitualBedtime: Date?
    public init(...)
}
public struct SceneParameters: Sendable, Equatable, Codable, Hashable {
    public let slopeTier: SlopeTier; public let slopeDegrees: Double
    public let position: Double                    // u
    public let projectedPosition: Double?          // û，仅 û − u > 0.05
    public let weather: Weather?
    public let body: BodyShape; public let spirit: Spirit; public let posture: Posture
    public let keyframePhase: Double               // 组件固定 0
    public let sketch: SketchFlags
    public let figureOpacity: Double
    public let subtitle: String
    public let ageLine: String
    public let sceneVersion: String
}
public enum PositionMapper {
    public static func position(ladder: MicrolifeLadder, steps: Double) -> Double
    public static func projection(ladder: MicrolifeLadder, steps: Double, ratePerMinute: Double, minutesRemaining: Double) -> Double
}
public enum SceneComposer { public static func compose(_ inputs: SceneInputs) -> SceneParameters }
public struct PostureInterval: Sendable, Equatable, Codable { public let start: Date; public let end: Date; public let posture: Posture; public let positionDelta: Double }   // 会话走动段的位移 Δu
public struct SceneSnapshot: Sendable, Equatable, Codable {
    public let base: SceneParameters
    public let generatedAt: Date
    public let weatherTimeline: [WeatherTransition]
    public let postureTimeline: [PostureInterval]  // 会话中非空
    public let eveningEntryAt: Date?               // 20:00 晚间动作条目（阶段 3 字幕为空，条目仍放）
    public let ageLineUntil: Date?                 // 年龄行显示到何时（3 秒收回）
}
public struct SceneTimelineEntry: Sendable, Equatable, Codable { public let date: Date; public let parameters: SceneParameters; public let showsAgeLine: Bool }
public enum SceneTimelineBuilder {
    /// 纯值展开：基参数 + 天气时刻表 + 姿态时刻表 + 年龄行收回 → 按时间升序的条目；widget 进程可调用。
    public static func entries(snapshot: SceneSnapshot, from: Date, until: Date) -> [SceneTimelineEntry]
}
```

**常量表（`SceneConstants.Scene`，规格 10.1、10.2、10.6、15）**

| 常量 | 值 |
|---|---|
| `slope.degrees` | flat 0 / gentle 5 / uphill 11 / steep 18；缺档 → gentle + dashedGround |
| `projection.minimumGap` / `.rateWindowMinutes` | 0.05 / 120 |
| `body.tierCenters`（Δ 节点） | −5, −2.5, 0, +2.5, +5 |
| `body.spineCurvature` / `.strideScale` / `.backpackWeight` | [0, 0.05, 0.15, 0.35, 0.50] / [1.15, 1.05, 1.00, 0.85, 0.70] / [0.3, 0.5, 0.7, 0.9, 1.0] |
| `body.caneOnDelta` / `.caneOffDelta` | ≥ +4 / < +3.5（**裁定**滞回，避免闪烁） |
| `body.spineMaxDegrees` | 40（κ 的量纲说明，渲染用） |
| `body.halfLifeWeeks` / `.weeklyAlpha` | 4 / 1 − 2^(−1/4) = 0.15910 |
| `spirit.eyeBrightness` / `.headPitch` / `.footLift` / `.cadence` | go 1.0/+8/1.0/1.10；steady 0.8/+3/0.85/1.00；care 0.6/−3/0.6/0.90；recover 0.4/−8/0.4/0.80 |
| `opacity.fullHalfWidth` / `.minHalfWidth` / `.floor` | 1.5 / 3.0 / 0.7；α = clamp(1 − 0.3 × (hw − 1.5)/1.5, 0.7, 1.0)。**裁定**：规格 10.2 公式的系数 0.2 在 hw = 3 给 0.8，与同段文字"≥3 岁 0.7"矛盾，取文字端点，规格同步改 |
| `ageLineDuration` | 3 s |
| `eveningEntryHour` | 20 |
| `subtitle.maxSmall` / `.maxMedium` | 12 / 20 汉字（渲染截断，参数本身不截） |

**核心规则**
- **坡度**：`SlopeTier(tier:)`；facts.isProvisional / !isScored / isTravel → 坡角取 gentle 且 `dashedGround`。
- **位置**：stepsNow nil → u = 0 且 `figureSketch`；否则 u = (ladder.stepMicrolives(steps) + ladder.sleepMicrolives − ladder.minimum)/(ladder.maximum − ladder.minimum)，钳 [0, 1]。û：steps_proj = min(ladder.stepCap, steps + rate × max(0, minutesRemaining))；rate 或 minutesRemaining nil → û nil；仅 û − u > 0.05 输出。
- **体型**：周更：`smoothedDelta = prev + α(Δ − prev)`，首次 = Δ；节点线性插值取 κ/σ/ρ；拄杖滞回；`isCalibrating` → `BodyShape.level` + `lockedBody`。
- **精神头**：tier nil → steady。
- **线稿态表**（规格 10.6）：PENDING/UNSCORABLE/临时/TRAVEL → dashedGround（天空照常）；!hasSleepRecord → dashedGround + emptySky，u 从 sleepMicrolives = 0 出发；!watchWornYesterday 或 stepsNow nil → figureSketch，u = 0；isAgeCalibrating → figureSketch + lockedBody；weather nil → emptySky。
- **不透明度**：按 ageHalfWidth；线稿态时仍算但渲染忽略。
- **姿态**：`PostureMapper.posture(...)`，stateDuration = now − activity.stateSince。
- **时间线展开**：条目 = {from} ∪ 天气转换 ∪ 姿态区间端点 ∪ eveningEntryAt ∪ ageLineUntil，每个条目的 parameters 由 base 替换 weather / posture / position(+Δu) / ageLine 显示标志得到；`showsAgeLine` 只在 [from, ageLineUntil) 内为真。
- `sceneVersion = SceneEngine.version`。

**测试清单**
- `坡度四档角度与缺档取缓坡加虚线` —。
- `位置公式黄金六点` — 用 Task 5 阶梯：睡够 0/4,000/6,000/8,000/10,000 与短睡 0 步。
- `虚线投影只在 û − u > 0.05 时出现且封顶` —。
- `投影需要速率与剩余分钟，缺一为 nil` —。
- `体型平滑：固定 Δ 序列的黄金值` — 12 周 Δ 从 0 跳到 −4：第 1 周 −0.636、第 4 周 −2.0（半衰期）、第 12 周 −3.5 ±0.02。
- `体型同一周重复更新无副作用` —。
- `体型节点插值与端点钳制` — Δ −7 与 +7。
- `拄杖滞回 4.0 上 / 3.5 下` —。
- `校准中体型锁持平并置 lockedBody` —。
- `精神头四档与 nil` —。
- `线稿态表七行` — 参数化。
- `不透明度端点与线性` — hw 1.5 → 1.0、2.25 → 0.85、3 → 0.7、4 → 0.7。
- `同一 SceneInputs 两次合成逐位相同且 Codable 往返` — 规格 13 确定性测试。
- `时间线展开：天气转换替换 weather、其余字段不变` —。
- `时间线展开：走动段替换姿态并按 Δu 前移，读段恢复` —。
- `时间线展开：年龄行只在 3 秒窗内为真` —。
- `时间线条目按时间升序且去重` —。

**变异验证**
1. 把不透明度系数改回 0.2 → "hw 3 → 0.7"红。
2. 把体型平滑 α 改成 0.5 → 黄金值三点红。

**提交信息**：`feat(scene): 场景合成——坡度、位置与虚线投影、体型半衰期平滑、精神头、线稿态、SceneParameters 与时间线展开`

---

