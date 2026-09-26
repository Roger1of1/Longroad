## Task 9：FocusSession——状态机、节奏表、专注成本四量、自评、Live Activity 内容模型

**目标**：读书专注的"岩台加走动"状态机（开始、读、走动、结束、自动兜底）、运动会话的计时壳、成本句、自评与 Live Activity 内容状态；不依赖 ActivityKit。

**Files**
- `Sources/FocusSession/FocusKind.swift`、`SegmentKind.swift`、`Segment.swift`、`Rhythm.swift`、`EndReason.swift`、`FocusSessionState.swift`、`FocusPhase.swift`、`FocusSessionMachine.swift`、`HeartRateBucket.swift`、`FocusCost.swift`、`FocusCostCalculator.swift`、`SelfRating.swift`、`LiveActivityContent.swift`、`LiveActivityContentBuilder.swift`、`FocusConstants.swift`
- `Tests/FocusSessionTests/`

**Interfaces**

Consumes：`StatusTier`、`MicrolifeLadder`（VitalsCore）。

Produces：
```swift
public enum FocusKind: String, Sendable, Codable { case reading, exercise }
public enum SegmentKind: String, Sendable, Codable { case reading, walking, exercising }
public struct Segment: Sendable, Equatable, Codable, Hashable { public let kind: SegmentKind; public let start: Date; public let end: Date }
public struct Rhythm: Sendable, Equatable, Codable, Hashable {
    public let readingMinutes: Int; public let walkingMinutes: Int
    public static func standard(for tier: StatusTier?) -> Rhythm       // nil → steady
    public init(readingMinutes: Int, walkingMinutes: Int)
}
public enum EndReason: String, Sendable, Codable { case user, auto, timeout }
public struct FocusSessionState: Sendable, Equatable, Codable {
    public let id: UUID; public let kind: FocusKind; public let start: Date
    public let rhythm: Rhythm; public let statusTier: StatusTier?
    public let plannedSegments: [Segment]          // 开始时一次算到兜底时刻
    public var end: Date?; public var endReason: EndReason?
    public var selfRating: SelfRating?; public var experimentArm: String?
}
public enum FocusPhase: Sendable, Equatable {
    case reading(segment: Segment, index: Int)
    case walking(segment: Segment, index: Int)
    case exercising(since: Date)
    case ended(reason: EndReason)
}
public enum FocusSessionMachine {
    public static func start(kind: FocusKind, at: Date, statusTier: StatusTier?, rhythm: Rhythm, id: UUID) -> FocusSessionState
    public static func phase(of state: FocusSessionState, at now: Date) -> FocusPhase       // 超过兜底 → .ended(.timeout)
    public static func end(_ state: inout FocusSessionState, at: Date, reason: EndReason)
    public static func transitionTimes(_ state: FocusSessionState) -> [Date]                 // 走动段起点，≤ notificationCap 个
    public static func completedSegments(_ state: FocusSessionState, until: Date) -> [Segment] // 截断到 end/now
    public static func walkPositionDelta(walkingMinutes: Int, ladder: MicrolifeLadder, stepsAtStart: Double) -> Double  // Δu_walk
    public static func isEligibleReadingSegment(_ segment: Segment, session: FocusSessionState) -> Bool   // 规格 9.2：≥10 分钟且未被 timeout 截断
}
public struct HeartRateBucket: Sendable, Equatable, Codable { public let start: Date; public let meanHR: Double?; public init(start: Date, meanHR: Double?) }
public struct FocusCost: Sendable, Equatable, Codable, Hashable {
    public let elevationBPM: Double?; public let slopePer10Min: Double?; public let recoveryMinutes: Double?
    public let seatedMinutes: Int; public let hrCoverage: Double
}
public enum FocusCostCalculator {
    public static func cost(session: FocusSessionState, buckets: [HeartRateBucket], baseline: Double, until: Date) -> FocusCost
    public static func sentence(_ cost: FocusCost) -> String                                    // ≤ 20 字
}
public struct SelfRating: RawRepresentable, Sendable, Equatable, Codable, Hashable { public let rawValue: Int; public init?(rawValue: Int) }   // 1...5
public struct LiveActivityContent: Sendable, Equatable, Codable, Hashable {
    public let current: Segment?; public let next: Segment?
    public let staleDate: Date?                    // = 当前读段结束
    public let posture: String                     // Posture.rawValue（不 import SceneEngine）
    public let isEnded: Bool; public let costSentence: String?; public let awaitingRating: Bool
    public let upcomingWeather: [Date]             // 未来 3 h 转换时刻（由 Task 12 填）
}
public enum LiveActivityContentBuilder { public static func content(for state: FocusSessionState, at now: Date, cost: FocusCost?, upcomingWeather: [Date]) -> LiveActivityContent }
```

**常量表（`FocusConstants`，规格 10.5、8.2、15）**

| 常量 | 值 |
|---|---|
| `rhythm` | go 50/5；steady 40/5；care 30/10；recover 25/10（分钟） |
| `readingTimeout` / `exerciseTimeout` | 3 h / 4 h |
| `notificationCap` | 8 |
| `sitDownCancelWindow` | 1.5 s（app 手势，常量放这里） |
| `walkStepsPerMinute` | 80 |
| `walkAdoptionStepsPerMinute` | 80（会话内采纳信号 ≥ 80 × 段长；阶段 4 消费） |
| `minimumEligibleReadingMinutes` | 10 |
| `cost.elevationTiers` | ≤5 "跟平时一样"；6–15 "略高"；>15 "高不少" |
| `cost.slopeThresholdPer10Min` | +2 bpm |
| `cost.recoveryTiers` | ≤5 "落得快"；6–10 "一般"；>10 "落得慢" |
| `cost.recoveryTargetAboveBase` | +5 bpm |
| `cost.minimumHRCoverage` | 0.60 |
| `endStateRetention` | 15 min |
| `ratingRange` | 1…5 |

**核心规则**
- **预排**：从 start 起 读段 → 走动段 交替，直到累计 ≥ readingTimeout 截断最后一段；运动会话只有一个 `.exercising` 段到 exerciseTimeout。
- **phase**：now < end（或 end nil）→ 落在哪个 planned 段；now ≥ 兜底 → `.ended(.timeout)`（调用方据此落库）。
- **Δu_walk** = ladder.stepMicrolives(steps₀ + 80 × 分钟) − ladder.stepMicrolives(steps₀)，除以 (max − min)。
- **成本四量**：高多少 = 会话内桶均值 − base；一路往上 = 最小二乘斜率 × 10 min（>2 才说）；回落 = 每个走动段结束后首次 HR ≤ base+5 的分钟数，多段取均值；坐了多久 = 读段累计分钟（截断到 until）；hrCoverage = 有 HR 的桶 / 会话桶。coverage < 0.6 → 句子只说"坐了 N 分钟"。
- **句子**：拼接顺序 坐了 N 分钟 → 心率 X → 起身后 Y（无走动段则省）；斜率成立时用"一路往上"替代 X 段；总长 ≤ 20 字，超长按尾段丢弃。
- Live Activity：`staleDate` = 当前读段 end；走动段中 current = 走动段、next = 下一读段；结束后 `isEnded`、`awaitingRating = selfRating == nil`。

**测试清单**
- `节奏表四档` —。
- `预排读走交替直到 3 小时且最后一段截断` — 段数与末端。
- `运动会话 4 小时单段` —。
- `phase 在读段、走动段、结束、超时四态` — 边界时刻取左闭右开。
- `用户结束记录 end 与 reason` — 再 end 无副作用。
- `走动段起点作为通知时刻且 ≤ 8 条` — 平地 3 小时有 3 个走动段；陡坡 5 个。
- `Δu_walk 用 80 步/分与阶梯` — 5 分钟 400 步。
- `合格读段：≥10 分钟且未被超时截断` —。
- `成本：高多少三档边界 5/6/15/16` —。
- `成本：斜率 >2 才说一路往上` — 合成上升 3 bpm/10 min。
- `成本：回落分钟数取首次 ≤ base+5、多段平均` —。
- `成本：覆盖 <60% 只说坐了多久` —。
- `句子示例"坐了 95 分钟，心率略高，起身后落得快"` — 字面。
- `句子 ≤ 20 字` — 最长组合。
- `自评只接受 1…5` —。
- `Live Activity 内容 staleDate 等于读段结束、走动段中切换` —。
- `状态与内容 Codable/Hashable 往返` —。

**变异验证**
1. 把预排改成不截断最后一段 → 3 小时测试红。
2. 把回落目标改成 base+10 → 回落测试红。

**提交信息**：`feat(focus): 读书专注状态机、节奏表、成本四量与句子、自评、Live Activity 内容模型`

---

