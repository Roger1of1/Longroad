## Task 14：选择——急性限制、优先级、冷却、措辞轮换、字幕时窗、周动作、回放

**目标**：规格 8.1 禁忌、8.3 选择规则、8.5 文案、10.6 字幕行落成纯函数：每个周期恰好一条日决定（含 E），每周至多一条 W；可重放（回放一次跑完与逐日生产路径逐位相同）。

**Files**
- `Sources/ActionEngine/`：`ActionConstants+Cooldown.swift`、`ActionConstants+Subtitle.swift`、`ActionConstants+Weekly.swift`、`ActionConstants+Copy.swift`、`IssuedAction.swift`、`SubtitleWindow.swift`、`BlockReason.swift`、`BlockedCandidate.swift`、`DailyActionDecision.swift`、`DayDecisionInputs.swift`、`ActionSelector.swift`、`ActionSelector+Replay.swift`、`ActionCopy.swift`、`SubtitleKind.swift`、`ActionLines.swift`、`ActionSubtitle.swift`、`WalkProgress.swift`、`WeeklyActionInputs.swift`、`IssuedWeeklyAction.swift`、`WeeklyActionDecision.swift`、`WeeklyActionSelector.swift`
- `Tests/ActionEngineTests/`

**Interfaces**

Consumes：Task 13 全部；`FocusSessionState.{kind, plannedSegments, end}`、`Segment.{kind, start, end}`、`SegmentKind`、`FocusKind`。

Produces：
```swift
public struct IssuedAction: Sendable, Equatable, Codable {       // 已投放（有非空时窗）的 A–D 与 E 巩固句
    public let dayIndex: Int
    public let action: ActionID
    public let variant: Int
    public let consolidatedAfter: ActionID?                        // E 巩固句时 = 被巩固的动作
}
public struct SubtitleWindow: Sendable, Equatable, Codable { public let from: Date; public let until: Date; public let text: String }
public enum BlockReason: String, Sendable, Codable { case coldStart, acuteRestriction, cooldownConsecutive, cooldownWindow, lowerPriority, parameterUnavailable }
public struct BlockedCandidate: Sendable, Equatable, Codable { public let action: ActionID; public let source: TriggerSource; public let reason: BlockReason }
public struct DailyActionDecision: Sendable, Equatable, Codable {
    public let cycleID: String
    public let dayIndex: Int
    public let decidedAt: Date
    public let action: ActionID                    // A–E
    public let chosenSource: TriggerSource?
    public let parameters: ActionParameters
    public let variant: Int
    public let consolidatedAfter: ActionID?
    public let text: String?                       // E 空行为 nil
    public let morning: SubtitleWindow?
    public let evening: SubtitleWindow?
    public let evaluation: TriggerEvaluation
    public let blocked: [BlockedCandidate]
    public let deviceInconsistent: Bool
    public let engineVersion: String
    public let libraryTag: String
    public let supersedesDecidedAt: Date?          // Task 16 安全降级时填
    public var isIssued: Bool { get }              // morning 或 evening 非 nil
    public var issued: IssuedAction? { get }       // isIssued 时的冷却 / 轮换记录
}
public struct DayDecisionInputs: Sendable, Equatable {
    public let today: ActionDay
    public let history: [ActionDay]                // 严格早于今天，≥ 60 天（不足给多少算多少）
    public let issued: [IssuedAction]              // 严格早于今天的已投放记录，≥ 近 60 天
    public let yesterdayDecision: DailyActionDecision?
    public let yesterdayAdoption: AdoptionOutcome?
    public let context: TriggerContext
    public let deviceInconsistent: Bool
    public let decidedAt: Date
    public let calendar: Calendar                  // 当地 12:00 / 20:00 / 次日 04:00 用它
}
public enum ActionSelector {
    public static func decideDay(_ inputs: DayDecisionInputs) -> DailyActionDecision
    /// 从头逐日决定：第 k 天的 issued / yesterdayDecision 取自前 k−1 天的输出；adoption 由调用方按决定给。
    public static func replay(days: [ActionDay], decidedAt: (ActionDay) -> Date, context: (ActionDay) -> TriggerContext,
                              adoption: (DailyActionDecision) -> AdoptionOutcome?, deviceInconsistent: (ActionDay) -> Bool,
                              calendar: Calendar) -> [DailyActionDecision]
}
public enum ActionCopy {
    public static func render(_ action: ActionID, parameters: ActionParameters, variant: Int) -> String?
    public static func consolidation(after action: ActionID, variant: Int) -> String
    public static func clock(_ minuteOfDay: Int) -> String                 // "23:00"
    public static let forbiddenWords: [String]                             // 规格 8.5 与 7.4
}
public enum SubtitleKind: String, Sendable, Codable { case action, consolidation, neutralObservation, systemState }  // neutralObservation 第一版无产生方（R-A3）
public struct ActionLines: Sendable, Equatable {
    public let now: String?                        // 此刻应显示的动作行；nil = 无
    public let fromEvening: String?                // 今天 20:00 起的行：nil = 无决定（沿用基准），"" = 清空，其余 = 替换
}
public enum ActionSubtitle {
    public static func lines(decision: DailyActionDecision?, at: Date, walkedMinutes: Double) -> ActionLines
}
public enum WalkProgress {
    /// 当地日 `day` 内、读书会话里已开始的走动段分钟（截到 min(段尾, 会话 end, now)）。
    public static func walkedMinutes(sessions: [FocusSessionState], day: DateInterval, now: Date) -> Double
    /// 给 UI 画形状用（不出数字）：min(1, walked / N)；非 A 决定为 nil。
    public static func fraction(decision: DailyActionDecision, walkedMinutes: Double) -> Double?
}
public struct WeeklyActionInputs: Sendable, Equatable {
    public let weekIndex: Int
    public let deliverAt: Date
    public let daysSinceFirstScored: Int           // 按 deliverAt 算
    public let longTermActive: Bool
    public let aerobicDeclines: [FeatureKey]       // (deliverAt − 28 d, deliverAt] 内的长期层恶化发现
    public let lastQualifiedVO2At: Date?
    public let acuteActive: Bool
}
public struct IssuedWeeklyAction: Sendable, Equatable, Codable { public let weekIndex: Int; public let variant: Int }
public struct WeeklyActionDecision: Sendable, Equatable, Codable {
    public let weekIndex: Int
    public let deliverAt: Date
    public let action: ActionID?                   // .weeklyAerobic 或 nil
    public let variant: Int
    public let text: String?
    public let sources: [TriggerSource]
    public let blocked: [BlockedCandidate]
}
public enum WeeklyActionSelector {
    public static func decide(_ inputs: WeeklyActionInputs, issued: [IssuedWeeklyAction]) -> WeeklyActionDecision
}
```

**规则 A：日选择**（按序）
1. 候选 = {`source.action` : source ∈ evaluation.sources}，每个动作记下使它成立的第一个源（allCases 序）。冷启动未开放 → `blocked(coldStart)`。
2. **急性激活**（R-A16）：候选只留 D；A、B、C → `blocked(acuteRestriction)`。D 在这里只可能来自它自己的非急性来源（R-A4）。
3. **冷却**（规格 8.3「同一动作连续 ≤ 2 天，14 天内 ≤ 5 次」；D 的「连续 ≤ 2」同时是 Javaloyes 的连续休息上限，R-A6）：只数 `issued`（已投放）——昨天与前天（dayIndex t−1、t−2）都投放了同一动作 → `cooldownConsecutive`；[t−13, t−1] 内投放 ≥ 5 次 → `cooldownWindow`。
4. **参数**：B 的 X 为 nil、C 的 M 为 nil → `parameterUnavailable`。
5. **优先级** D > A > B > C（R-A2）：取第一个没被挡的，其余 → `lowerPriority`。
6. 都没有 → E：满足 R-A17 → 巩固句（按被巩固的动作选句）；否则空行（`text = nil`，没有时窗）。急性激活日 E 恒空行。
7. **设备不一致**（R-A15）：选择不变，`deviceInconsistent` 照抄输入。

**规则 B：措辞轮换**（规格 8.3「每条动作 ≥ 2 种等价措辞轮换」）：variant = (该动作最近一次 `issued` 的 variant + 1) mod 模板数，60 天内没投放过为 0；E 巩固句按 (E, consolidatedAfter) 分别轮换。无随机、可重放。

**规则 C：字幕时窗**（R-A11；时刻都按 `calendar` 的当地日）

| 决定 | 早窗 | 晚窗 |
|---|---|---|
| A、D、E 巩固句 | 决定 < 12:00 → [决定, 20:00) | 无（20:00 起清空） |
| B、C | 决定 < 12:00 → [决定, 20:00) | [max(20:00, 决定), 次日 04:00)，决定 < 次日 04:00 即有，**不受 12:00 门限** |
| E 空行 | 无 | 无 |

`ActionSubtitle.lines`：`now` = at 落在早窗或晚窗内的那一行，A 在 `walkedMinutes ≥ N` 后为 nil（投放完成）；`fromEvening` = 晚窗的文本，决定存在但无晚窗时为 `""`，决定为 nil 时 nil。

**规则 D：文案**（规格 8.5）：模板存 `ActionConstants.Copy`，每条动作 ≥ 2 句，例：A「今天走 {N} 分钟，够了」「走 {N} 分钟就好」；B「今晚 {X} 前躺下」「{X} 前上床」；C「今晚多睡 {M} 分钟」「今晚补 {M} 分钟觉」；D「今天别上强度」「今天轻松点动」；E 巩固句（C 之后）「昨晚睡够了，今天照旧」「睡够了，照旧就好」，A / B / D 之后各两句；W「本周补一次户外有氧」「这周出门快走或跑一次」。全部占位，UI 阶段定稿；测试只钉长度、禁用词、数字三条。

**规则 E：与会话的关系**：`WalkProgress` 只读 `FocusSessionState`；动作引擎不产生、不修改任何 `Rhythm`。无会话的日子 A 只有字幕这一个载体（规格 8.2）。

**规则 F：周选择**（规格 8.2 W、8.4、8.1 禁忌）
1. 源：`aerobicDecline`（`aerobicDeclines` 非空且 `longTermActive`）；`vo2Stale`（`daysSinceFirstScored ≥ 84` 且 `lastQualifiedVO2At` 为 nil 或早于 deliverAt − 28 天，`AgeParameters.Metric.VO2Max.staleAfterDays`）。
2. 急性激活 → `blocked(acuteRestriction)`（「禁用 A 与 W」）。
3. 周冷却（R-A12）：上两周（weekIndex w−1、w−2）都发了 W → `cooldownConsecutive`；[w−7, w−1] 内发了 ≥ 3 次 → `cooldownWindow`。只数**实际送出**的周报里带 W 的那些（Task 16 从 `notificationSent` 取）。
4. 措辞按已发 W 的 variant 轮换。

**测试清单**
- `单源：每个源给出对应动作、参数与文案`
- `优先级：D、A、B、C 四源同日成立取 D，其余记 lowerPriority`
- `急性激活：A/B/C 被挡；D 自身来源成立 → D；只有急性 → E 空行`
- `急性激活：W 被挡`
- `TRAVEL：C 不出，B 照常且 X 为目的地钟点`
- `冷却：同一动作连续第 3 天被挡，降到下一个候选`
- `冷却：[t−13, t−1] 内第 6 次被挡（按 dayIndex 窗，不按条数）`
- `冷却只数已投放：12:00 后决定的 A（无时窗）不算`
- `Javaloyes：D 最多连续 2 天，第 3 天换下一个候选或 E（R-A6 出处）`
- `措辞轮换：同一动作相邻两次投放措辞不同并循环；E 巩固句按被巩固的动作分别轮换`
- `E 巩固句：昨日 C 已采纳且今天 sleepDebt 不成立 → C 的巩固句；昨日未采纳、来源仍成立或今天急性 → 空行`
- `时窗：A/D/E 早窗 [决定, 20:00)；12:00 后决定无早窗`
- `时窗：B/C 早窗 + 晚窗 [20:00, 次日 04:00)；13:00 决定只有晚窗；20:30 决定晚窗从 20:30 起`
- `字幕：A 在当日走动段累计 ≥ N 后 now 为 nil`
- `字幕：fromEvening 对 A/D/E 为 ""、对 B/C 为晚窗文本、无决定为 nil；次日 04:00 后 now 为 nil`
- `文案：全部模板 × 参数极值（N 15/45、X 00:00–23:30 每格、M 30/90）≤ 12 字、无禁用词、除参数外无数字`
- `设备不一致：选择逐位不变，只多一位标记`
- `确定性：同一输入两次逐位相同；history 与 issued 乱序给入结果不变`
- `回放：replay 一次跑完与逐日 decideDay（历史取前几天的输出）逐位相同（120 天合成序列）`
- `周动作：第 84 天起 VO2 28 天无合格样本 → W；第 182 天起长期层 VO2 / 步速恶化 → W；好转与第 83 天不触发`
- `周冷却：连续 2 周后第 3 周被挡；8 周内第 4 次被挡`
- `走动进度：只数读书会话、只数已开始的走动段、跨午夜的会话按当地日切、提前结束按 end 截`
- `DailyActionDecision / WeeklyActionDecision Codable 往返 ==；未知动作码解码失败`

**变异验证**
1. 冷却数进未投放的决定 → 「冷却只数已投放」红。
2. 急性分支放出 A → 「急性激活：A/B/C 被挡」红。
3. 措辞恒取 0 → 「措辞轮换」红。

**提交信息**：`feat(action): 动作选择——急性只留 D / E、优先级 D > A > B > C、连续 2 天与 14 天 5 次冷却、措辞轮换、字幕早晚时窗、周动作 W 与周冷却、逐日回放`

---

