## Task 12：通知决策——急性红色事件与升级限流、周报选题、抑制、PPV 收紧

**目标**：规格 7.4 / 7.1 的推送决策，只做逻辑与调度接线，不做文案定稿与界面：急性红色 ≤ 1 条/日且豁免周预算；「红色后同一事件 7 天内最多再报 1 次升级」归推送层（承接清单第二节，引擎只输出 `cusumIsRed` 与 `lastRedDay`）；周报每周日晚一条、正文就是一条发现；「有用 / 无关」反馈滚动估 PPV，PPV < 50% 的检测器收紧；设备不一致（Task 6）与「急性交给 WHOOP」抑制。

**规则 A：急性**
- 输入：每个结算周期的 `engineRun`（`DailyEngineOutput`）。红夜 = `cusumIsRed`。
- **事件分段**：红夜 t 与上一个红夜相隔 > 7 天 → 新事件，否则同一事件。
- **推送**：事件里第一个**实际送出**的红夜 → `acuteInitial`。之后以首推日 p0 为锚，窗口 W_j = (p0 + 7(j−1), p0 + 7j]，每个窗口至多一条 `acuteEscalation`（窗口内第一个红夜）。清零后持续病程约每 3–4 天再红一次，因此实际是每周至多一条跟进。
- **幂等**：id = `"acute.<cycleID>"`；同一周期（临时 → 正式、修正）永不重推。
- **日上限**：最后一道经现有 `AcuteNotificationGate`（≤ 1 条/当地日）。
- **抑制**（被抑制的红夜不推，但仍算进事件；解除后同一事件的下一个红夜按首推发）：`CrossSourceRHRStatus.isInconsistent`；`AppPreferences.defersAcuteAlertsToWhoop`；`readiness` 不含 acute；收紧级 L_a > 0 且 `cusumStatistic < (1 + 0.25 L_a) × cusumThreshold`（阈值缺失且 L_a > 0 → 不推）。
- **时刻**：07:00–22:00 内立即，否则顺延到下一个 07:00（裁定值，规格未给）。app 在前台 → 横幅通道（呈现属 UI，这里只给通道）。
- **R3 撤销**：已推送的夜后来被改标 TRANSIENT_IMMUNE（`EngineService` 暴露当前 `relabels`）→ 追加 `notificationRevised`，不推送（规格「通知历史改写为短暂扰动，已恢复」）。

**规则 B：周报**
- 送达时刻：下一个周日 20:00 当地（裁定值，规格只说「星期日晚」）；id = `"weekly.<WeekIndex>"`。每次结算与 app 进前台都重算并覆盖同一 id；无候选则取消。
- 候选 = 上次周报送达之后的 `finding` 事件：长期层（`exceedsMDC && exceedsMCID`）与行为层；超过 4 周仍未送出的作废。
- 过滤：设备不一致 → 丢 sleepRHR 长期发现；同 (层, 键, 方向) 56 天内送过 → 丢（`EngineParameters.Reporting.findingDedupDays`，与 Task 1 同口径）；收紧：长期 L_l → |Δ| ≥ (1 + 0.5 L_l) × MCID，行为 L_b → P(下降) ≥ [0.95, 0.975, 0.99][L_b]；`readiness`。
- 优先级：长期恶化 > 长期好转 > 行为下降 > 周动作（`WeeklyActionCandidate`，ActionEngine 以后给，现在恒 nil）。同类按幅度比（|Δ|/MCID；行为 |累计变化|/实际意义阈）降序，并列按 `FeatureKey.allCases` 顺序。只选一条。
- 送达确认：app 下次运行发现 `now ≥` 某条已预约周报的送达时刻 → 追加 `notificationSent`（去重与 PPV 的依据）。

**规则 C：四要素**（规格 7.4）以结构化 `NotificationFacts` 给出：变了什么（层、键、方向）；有多确定（连续 N 晚 / 8 周累计）；最可能的原因——急性按当夜标签 TRAINING > LATE > WEEKEND，否则「常见外因」；长期 / 行为若同窗有 TST 或步数的行为发现且方向相符则指名，否则空；一件事（周动作，暂空）。`NotificationCopy.render` 是占位文案，只保证不出现禁用词，定稿在 UI 阶段。

**规则 D：PPV 收紧**
- `notificationFeedback` 事件 {id, 层, useful}。每层按时间折叠：窗口 = 上次收紧之后最近 10 条；≥ 6 条且有用率 < 0.5 → 收紧一级（最多 2 级）并清窗；两次收紧至少隔 56 天。只收紧不自动放宽（放宽要人裁）。
- 默认 readiness 三层全开：急性确认层的 h 本就是在用户自己的残差上按 ARL0 120 校的（规格 7.1），规格 13 要的「用户自身 8 周回放」由 Mac 工具出报告（`dv-inspect` 第 3 节；Task 1 已由回放实验室完成，`FindingRateReport` 不再单独实现）；报告不达标由 Roger 在调试页关掉该层（`"notification.readiness"`）。

**Files**
- `Sources/ModelEngine/DailyEngineOutput.swift`、`EngineRunner.swift`（`cusumThreshold`：当夜生效阈值 h × 倍数；只加输出字段、不改任何数值，不升版本）
- `Sources/Ingestion/EngineService.swift`（`currentRelabels()`）
- `Sources/AppCore/NotificationDecisions.swift`（新：`AcutePushPolicy`、`WeeklyDigestPolicy`、`DetectorTightening`）、`NotificationRecord.swift`（新）、`NotificationCopy.swift`（新）、`NotificationCoordinator.swift`（新）、`AppCoreConstants.swift`（`Notification.*`、`Weekly.*`）、`TriggerHub.swift`（结算后、进前台时调协调器）
- App target：`UNNotificationCategory`（「有用 / 无关」两个动作）注册与回调转发到 `NotificationCoordinator.recordFeedback`（薄适配器，不是界面）

**Interfaces**

Consumes：`DailyEngineOutput.{cusumIsRed, cusumStatistic, labels, activeLayers, dayIndex}`、`EngineFindingEvent`、`LongTermFinding.{key, cumulativeChange, isImprovement, exceedsMDC, exceedsMCID}`、`BehaviorFinding.{key, probabilityDeclining, cumulativeChange}`、`EngineParameters.LongTerm` 的 MCID、`EngineParameters.Behavior` 的实际意义阈、`EngineParameters.Reporting.findingDedupDays`、`AcuteNotificationGate.permitAcuteRed()`、`NotificationScheduling`、`NotificationRequestSpec`、`AppPreferences.defersAcuteAlertsToWhoop`、Task 6 `EngineService.latestCrossSourceStatus()`、`WeekIndex`、`VitalsStore.{events(kind:from:to:), appendEvent}`。

Produces：
```swift
// ModelEngine
extension DailyEngineOutput { public let cusumThreshold: Double? }   // 缺键 nil；未激活 CUSUM 的夜 nil
// Ingestion
extension EngineService { public func currentRelabels() -> [Int: ContextLabel] }
// AppCore
public enum NotificationLayer: String, Sendable, Codable, CaseIterable { case acute, longTerm, behavior }
public enum NotificationKind: String, Sendable, Codable { case acuteInitial, acuteEscalation, weekly }
public enum DeliveryChannel: String, Sendable, Codable { case push, banner }
public enum CauseHint: Sendable, Equatable, Codable { case label(String), covariate(String), commonExternal }
public struct NotificationFacts: Sendable, Equatable, Codable {
    public let layer: NotificationLayer
    public let featureKey: String?
    public let worsening: Bool?
    public let consecutiveNights: Int?
    public let windowWeeks: Int?
    public let cause: CauseHint?
    public let action: String?
}
public struct NotificationRecord: Sendable, Equatable, Codable {
    public let id: String
    public let kind: NotificationKind
    public let cycleID: String?
    public let dayIndex: Int?
    public let deliverAt: Date
    public let channel: DeliveryChannel
    public let facts: NotificationFacts
}
public struct AcuteNight: Sendable, Equatable, Codable {
    public let cycleID: String
    public let dayIndex: Int
    public let isRed: Bool
    public let statistic: Double
    public let threshold: Double?
    public let labels: [String]
}
public struct NotificationGuards: Sendable, Equatable {
    public let deviceInconsistent: Bool
    public let acuteDeferredToWhoop: Bool
    public let readiness: Set<NotificationLayer>
    public let tightening: [NotificationLayer: Int]
    public let appInForeground: Bool
}
public enum AcutePushDecision: Sendable, Equatable { case none(reason: String), deliver(NotificationRecord) }
public enum AcutePushPolicy {
    public static func decide(tonight: AcuteNight, history: [AcuteNight], delivered: [NotificationRecord],
                              guards: NotificationGuards, now: Date, calendar: Calendar) -> AcutePushDecision
}
public struct WeeklyActionCandidate: Sendable, Equatable, Codable { public let actionID: String; public let text: String }
public struct DigestCandidate: Sendable, Equatable, Codable {
    public let layer: NotificationLayer
    public let featureKey: String
    public let worsening: Bool
    public let magnitudeRatio: Double
    public let probability: Double?          // 行为层 P(下降)
    public let recordedAt: Date
}
public enum WeeklyDigestPolicy {
    public static func nextDelivery(after: Date, calendar: Calendar) -> Date
    public static func candidates(findings: [(event: EngineFindingEvent, recordedAt: Date)]) -> [DigestCandidate]
    public static func select(candidates: [DigestCandidate], delivered: [NotificationRecord], guards: NotificationGuards,
                              since: Date, weeklyAction: WeeklyActionCandidate?, deliverAt: Date, weekIndex: Int) -> NotificationRecord?
}
public struct NotificationFeedback: Sendable, Equatable, Codable { public let notificationID: String; public let layer: NotificationLayer; public let useful: Bool; public let at: Date }
public enum DetectorTightening {
    public static func levels(feedback: [NotificationFeedback]) -> [NotificationLayer: Int]
}
public enum NotificationCopy { public static func render(_ facts: NotificationFacts) -> (title: String, body: String) }
public actor NotificationCoordinator {
    public init(store: VitalsStore, engine: EngineService, scheduler: any NotificationScheduling, gate: AcuteNotificationGate,
                defaults: SharedDefaults, now: @escaping @Sendable () -> Date, calendar: Calendar,
                isForeground: @escaping @Sendable () -> Bool)
    public func afterSettlement() async      // 急性决定 + 周报重算
    public func appBecameActive() async      // 周报送达确认 + 重算
    public func recordFeedback(notificationID: String, useful: Bool) async
}
```

**测试清单**

急性
- `事件首个红夜推 acuteInitial`
- `7 天内第二个红夜推一次升级，第三个不推`
- `第 8–14 天窗口再允许一次升级`
- `相隔 > 7 天无红 → 新事件`
- `同一周期重结算不重推`
- `当日已推一条 → 第二条被日闸拒绝`
- `设备不一致期间的红夜不推；解除后同一事件的下一个红夜按首推发`
- `急性交给 WHOOP 时不推`
- `收紧一级：统计量 < 1.25 h 不推；阈值缺失且收紧 > 0 不推`
- `22:00 后的决定顺延到次日 07:00`
- `前台走横幅通道`
- `已推的夜改标 TRANSIENT_IMMUNE → 追加 notificationRevised、不推`

周报
- `下一个周日 20:00（跨夏令时按当地钟点）`
- `优先级：长期恶化 > 长期好转 > 行为下降 > 周动作`
- `同类按幅度比降序，并列按 FeatureKey 顺序`
- `56 天内同层同键同方向不重复`
- `设备不一致时丢 sleepRHR 长期发现`
- `没有候选时取消本周 id`
- `每次重算覆盖同一 id`
- `超过 4 周未送出的候选作废`
- `收紧一级：长期层要求 |Δ| ≥ 1.5 × MCID；行为层要求 P ≥ 0.975`

PPV
- `≥ 6 条且有用率 < 0.5 → 升一级并清窗`
- `两次收紧至少隔 56 天`
- `最多两级`

文案与接线
- `占位文案不含禁用词（疾病、风险、死亡、ARL、后验、应该、必须）`
- `协调器：结算后急性决定落 notificationSent 并调度；周报落 notificationScheduled`
- `送达确认：过了送达时刻的周报在下次运行落 notificationSent`
- `反馈事件落库并进入收紧计算`

**变异验证**
1. 升级窗口改成以「上一个红夜」为锚（滑动）→ 「第 8–14 天窗口」「第三个不推」至少一条红。
2. 去重窗口 56 → 0 → 「56 天内不重复」红。

**提交信息**：`feat(notify): 通知决策——急性红色按事件分窗限流升级、设备不一致与交给 WHOOP 抑制、周报单条选题与去重、有用 / 无关反馈收紧阈值`

---

## 闸口

**地基闸（Task 5 之后，一次）**：只问方向与结构。
1. Task 1 的零假设年率：三层是否在预算内；不在预算内的层怎么裁（本计划不调阈值）。
2. 2.4.0 → 2.6.0 三次升版：「新版本在旧输入上逐位相同」的测试是否真的覆盖了未触及的路径；检查点续跑跨版本是否只全量一次。
3. 影子滤波器的输入是否与主滤波器逐项相同（改标、协变量、冻结、第 15 夜替换、硬件更换）。

**风险名单**（只有这四个任务在各自完成后审一次；名单外实现者自测 + 控制者看一眼 diff）
- Task 5：动快照布局与重放 / 检查点路径，失败是静默的（换错状态不会崩）。
- Task 8：Schema 迁移 + 会话开始路径，单元没写进去不会有任何报错。
- Task 9：统计量错了照样出数（方差、自由度、日聚合），只有模拟测试能看见。
- Task 12：抑制与限流的错误表现为「该推的没推」，最难被发现。

**收口闸（Task 12 之后，唯一一次跨任务审查）**：只看接缝，findings 一轮修完。
1. 数据链：`plan` → 单元入库 → 结束 / 自评 / 补填 → 分析 → 生命周期 → `PersonalRhythm.resolve` → 下一场会话的 `rhythms`，一条合成的「十周」端到端测试在 AppCore 里走通。
2. 确定性：同一库两次跑周任务，`experimentAnalysis` 与生命周期状态逐位相同。
3. 版本：真机库从 2.3.0 升到 2.6.0 只全量重放一次；V3 → V4 迁移在带阶段 3 数据的库上。
4. 通知抑制链：Task 6 的状态、`defersAcuteAlertsToWhoop`、readiness、收紧四者在 `NotificationGuards` 里一一接上。
5. 本计划「承接清单逐条判断」表逐条勾；规格同步改动（附录 A）逐条勾。

---

## 需要真实数据校准的参数清单（与 Mac 分析工具对接）

Mac 工具（`dv-inspect`，devicectl 从 App Group 容器拷库）能读到的：`RawObservation`、事件日志（`engineRun`、`finding`、`degraded`、`crossSourceRHR`、`discountReselection`、`experimentAnalysis`、`forecastLabel`、`notification*`）、`ExperimentUnitRecord`、`FocusSessionRecord`；并可链接 Swift 包直接调用 `EngineRunner`、`FeatureModelSpecs.spec(for:profile:levelDiscount:)`、`FindingRateReport`、`ExperimentAnalyzer`、`ForecastCalibrator`。

| # | 参数（现值） | 所在 | Mac 工具要算的量 | 改值规则 |
|---|---|---|---|---|
| 1 | 跨源 RHR 期望差 [0, +10] bpm | `CrossSourceRHRCheck.expectedDifference` | Roger 全部日子的 D_d 分布（中位数、5–95%）；前 8 周稳定期的中位数 | 稳定期中位数落在区间外 → 区间改为「稳定期中位数 ± 5 bpm」；规格 4.4 同步 |
| 2 | 连续越界 14 天、窗 28 天、每源 ≥ 14 值 | 同上 | 两源的日缺失率；D_d 的日间抖动 | 缺失率 > 30% 时每源最少值降到 10 |
| 3 | δ 网格 {0.95…0.98}、燃烧期 14、最少 42、门槛 1.0 nat；趋势块不重选 | `EngineParameters.FeatureModel` | 各键 ℓ(δ) 曲线（含三个趋势特征的 ℓ(δ_trend)）；门槛处的 BF 分布 | 某趋势特征在 0.95 或 0.98 上 ln BF > 3 → 再议是否纳入重选（需先重跑 Task 1 回放） |
| 4 | CUSUM AR(1) φ（实机清单第 5 项） | 引擎快照 `calibration` | Roger 夜间 RHR 残差的 φ̂ 与 95% 区间 | φ̂ 超出模拟网格 → 扩网格 |
| 5 | 三层年发生率预算：长期 ≤ 2、行为 ≤ 4、急性红 ≤ 3 | 规格 7.4；Task 1 | 真实数据全量回放的 `FindingRates`；逐条人工标注有无意义 | 某层超预算或人工判定无意义率 > 50% → 该层 readiness 关，交收口后裁定阈值 |
| 6 | 观测噪声初值（RHR 2.0、ln rMSSD 0.15、RR 1.0 …） | 规格 5.6 | 一阶差分方差的一半（规格 5.6 的重估口径）与 DLM 在线 S 的比值 | 比值偏离 > 2 倍 → 改初值（冷启动期才有影响） |
| 7 | 实验：n* = 60（CS 最紧处） | `ConfidenceSequence` | 每周合格单元数、有自评的比例 | 预计 6 个月单元数远离 60 → n* 改为「6 个月预计单元数」（改前跑零假设测试） |
| 8 | 实验：自评 SD 与日内相关 | Task 9 | 自评的残差 SD、同日单元残差相关、日间自相关到滞后 7 | 日间自相关在滞后 7 仍 > 0.2 → HAC 滞后改 14 |
| 9 | 迟到补填窗 48 h、覆盖门 60% | `ExperimentUnitService` | 会话结束时与 +2 h / +24 h / +48 h 的心率覆盖分布 | 48 h 时覆盖仍 < 60% 的比例 > 20% → 延长到 72 h |
| 10 | 自评归属：走动段内结束归前一读段 | `RatingAttribution` | `ratingDelayMinutes` 分布 | 中位延迟 > 5 分钟 → 改为只收读段内结束的自评 |
| 11 | 走动采纳 80 步/分 | `FocusConstants.walkAdoptionStepsPerMinute` | 走动段步频分布（按臂分） | 10 分钟臂中位步频 < 60 → 采纳门改 60 |
| 12 | 精神预报校准：≥ 40 条、26 周窗、每 4 周、一步；标签只收本人结束的读书会话（运动会话、兜底收尾不收；Task 11 裁定） | `SceneConstants.Forecast.Calibration`、`ForecastCalibrator`、`ForecastLabelRecorder` | 在 Roger 标签上的 ρ 曲面（27 邻格与全网格）；`forecastCalibration` 事件的参数轨迹；运动会话自评与天气档的秩相关（另算，不进校准） | 曲面在 ±0.05 内平坦 → 冻结校准（不再移动）；运动会话自评与天气档同向且 ρ 与读书会话相当 → 再议纳入 |
| 13 | 通知时刻：周日 20:00；急性 07:00–22:00 | `AppCoreConstants.Weekly` / `.Notification` | 主睡眠 end 的 28 日中位数、入睡中位数 | 按 Roger 作息改；属于偏好，也可给设置项 |
| 14 | 开放周期 `updated_at` 是否随 strain 变（实机第 0 项） | Ingestion 编排器 | 同一开放周期 `RawObservation` 的 `updated_at` 变化序列 | 会变 → 开放周期只看 `timezoneOffset`（承接第二节） |
| 15 | 急性基线最少有效夜 10 | `EngineParameters.Baseline` | 夜缺失率与 15 夜窗内有效夜分布 | 不可用率 > 5% → 降到 9 并重跑 Task 1 |
| 16 | TRAINING 当夜 strain 两种取法 | `ContextLabelSequencer` | 逐夜比较 `previousCycle.strain` 与 `rows[t−1].strain` | 出现差异 → 开任务统一为 `rows[t−1]` |
| 17 | PPV 收紧：窗口 10、最少 6、间隔 56 天、两级 | `DetectorTightening` | 上线后反馈条数 / 月 | 每月反馈 < 2 条 → 最少条数降到 4 |
| 18 | 实验：`minimumClaimDays = 56`（回归里有单元的日历日 ≥ 56 才出结论态与次要结局方向；裁定 R4-9-1） | `ExperimentConstants.Analysis` | 自评残差的日内相关（同日单元）与方差、每周有单元的日数；在真实单元上重放每周分析，看 56 天之前 CS 越界的次数 | 依据：零效应模拟（每日约 3 个单元）只用 n ≥ 60 一道门时误报间隔 11.1% / 走动 7.5%，加 56 天门后 3.3% / 4.3%。真实数据的日内相关明显低于模拟（< 0.1）→ 可降到 42 天（先重跑零假设测试确认 ≤ 5%）；明显更高（> 0.4）或每周有单元的日数 < 4 → 维持或升到 84 天 |
| 19 | 实验：定案要连续两次有新合格单元的周分析同号（`requiredStreak = 2`；没有新单元的周不投票，R4-10-1） | `ExperimentConstants.Lifecycle` | 在真实单元上逐周重放分析：结论态相邻两周翻转（有帮助 ↔ 还在观察）的次数 | 翻转一年 > 2 次 → 升到 3；从不翻转 → 维持（置信序列本身已任意时刻有效，这一条只是抗抖动，不降到 1） |

---

## 附录 A：规格同步改动（随任务提交）

| 任务 | 规格位置 | 改动 |
|---|---|---|
| 2 | 5.6「其他特征」表 | 加「实现」列：宽先验 + 消费方门控（理由见阶段 4 Task 2） |
| 3 | 5.2 WEEKEND 行 | 判定写成「次日为休息日（周末或公共假日，按居住地静态表，含调休）」 |
| 5 | 5.1 折扣因子段 | 写明网格 {0.95, 0.96, 0.97, 0.98}、只对局部水平块、对数贝叶斯因子 ≥ 1 |
| 6 | 4.4 一致性检查 | 写明日间 RHR 取法、D_d 公式、「最近 14 天全部越界」的无状态判定 |
| 9 | 9.2「调节变量」句、9.3 功效段 | 调节变量改为「随机化下不混淆，调节是次要分析」；功效按置信序列重写（1.0 / 0.64 / 0.42 SD） |
| 9 | 9.3「g 含星期几」 | 改为休息日指示 |
| 11 | 10.3 校准段 | 写明相关对象是天气档 |
| 12 | 7.4 推送规则 | 写明事件分段、按首推日分窗的升级、周报优先级与 56 天去重、PPV 收紧规则 |

## 附录 B：自审记录（起草后）

1. **签名引用核对**：各任务 Consumes 的现有签名逐个对照了 `Sources/`：`FocusSessionMachine.plannedSegments(kind:start:rhythms:)` 已有每对节奏的注入点；`FocusEvent` 只在内存归约（grep 核对），改关联值不涉及持久化；`FeatureModelSpecs.spec` 只有 `EngineRunContext` 两处调用；`FeatureRowDigest` 有 `Mirror` 覆盖测试，加字段必先红；`AppleDailyRecord` 合成 Codable 对可选字段缺键解出 nil。
2. **规格 9.2 与 10.5 的自评矛盾**：9.2 说「下一读段结束时的自评、同日可得多次」，10.5 只有会话结束时一次自评。本计划不改 UI：会话结束自评按 `RatingAttribution` 归到一个读段；`segmentRated` 为以后「起身时一键自评」留好入口。在那之前主结局每场至多一条，心率次要结局每个读段都有。已写进 Task 8 与方法页。
3. **随机化时机等价性**：一次抽完 6 对与逐段抽是同一分布（独立、p 固定、不看结局）；唯一的差别是用户可能在 Live Activity 里看到后面几段的长度（预期效应）。ȳprev 只用严格更早的日，不受它影响；本段自评是否受「知道下一段多长」影响无法排除，写进方法页的局限。
4. **置信序列的代价**：固定 n 的功效数（规格 9.3）在任意时刻可停时要乘约 1.5；已在 Task 9 写明并进方法页。没有改成固定 n 检验——规格明确要可随时看。
5. **δ 重选为何不事后回放**：DLM 水平冻结依赖当天 CUSUM 状态，历史上不存；影子滤波器是唯一能做到「换入即等于从头跑」的办法，代价只在前 12 周。
6. **趋势块不重选**：规格 5.1 只说 δ_level；趋势折扣是阶段 2 的裁定值，且 Task 1 的长期层误报率是在它固定时测的。列入校准清单第 3 条。
7. **硬件更换的额外动作**（检测器与 SWC 重置、基线下界）超出规格 5.7 原文，理由是阶跃偏移会让滞后基线连报约 3 周；代价写明（约 17 夜急性静默）。
8. **跨源检查每次都算**而不是每周：判定不变、成本可忽略；事件仍按周留痕。
9. **公共假日的数据来源**：只允许从官方原文抄录，计划里不写任何具体日期，避免凭记忆出错。
10. **通知默认全开**的理由写在 Task 12 规则 D；Mac 工具的真实数据回放是人工闸，不是代码闸。
11. **ActionEngine 不在委托范围**：Task 12 的 `WeeklyActionCandidate` 与周报优先级已给它留位；建议作为追加任务或独立计划。
12. **测试数**：8 + 6 + 16 + 8 + 15 + 13 + 16 + 19 + 23 + 12 + 12 + 28 = 176（新增；现有约 1,556 条不计）。
