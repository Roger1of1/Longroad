# Task 8 报告：SceneEngine——坡度、位置、体型平滑、精神头、线稿态 → `SceneParameters`；时间线展开

日期 2026-09-19。分支 `main`。测试 1050/1050（原 1016，新增 34）；`xcodebuild build -project DualVitals.xcodeproj -scheme DualVitals -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` BUILD SUCCEEDED。
`SceneEngine.version` 仍 `"3.0.0"`（首次落这些路径，不改既有数值结果）。SceneEngine 仍只 import Foundation + VitalsCore。

## 做了什么

`Sources/SceneEngine/` 新增 18 个文件（契约签名逐字取自简报；不同类型各占一文件）：

- `SceneConstants+Scene.swift`：规格 10.1 / 10.2 / 10.6 / 15 常量表逐条——`Slope` 0/5/11/18°、`Projection` 0.05 / 120 min、
  `Body` 节点 [−5, −2.5, 0, 2.5, 5]、κ/σ/ρ 三表、拄杖 4.0 上 / **3.5 下（裁定滞回）**、40°、半衰期 4 周 α = 1 − 2^(−1/4)、
  `SpiritByTier` 四档、`Opacity` 1.5 / 3.0 / 0.7 / **系数 0.3（裁定，规格原 0.2）**、年龄行 3 s、晚间 20 时、字幕 12 / 20、
  **`Timeline.maxEntries = 48`（裁定，WidgetKit 预算）**。
- `SlopeTier`、`BodyShape`（`.level`）、`BodyShapeState`、`Spirit`、`SketchFlags`（OptionSet，四位）、`SettlementFacts`、`SceneInputs`、
  `SceneParameters`、`PostureInterval`、`SceneSnapshot`、`SceneTimelineEntry`：契约值类型，全部 `Sendable + Equatable + Codable`，
  `SceneParameters` / `BodyShape` / `Spirit` / `SketchFlags` 另加 `Hashable`。
- `BodyShapeSmoother`：`update`（首次 = Δ，之后 `prev + α(Δ − prev)`；同周 / 更早周 / 非有限 Δ 无副作用；拄杖滞回按**平滑后** Δ 推进）、
  `shape(for:isCalibrating:)`（校准中或尚无周更 → 持平；否则节点线性插值、两端钳）。内部 `blend(delta:)` 暴露相邻两档的交叉淡入权重供测试。
- `SpiritMapper`、`PositionMapper`（u 钳 [0, 1]，阶梯退化不除零；投影 `min(stepCap, steps + rate × max(0, remaining))`，非有限速率不外推）。
- `SceneComposer.compose`：线稿态表逐行；有效状态档 = 非临时、已 SCORED、非 TRAVEL 时的 `statusTier`，同时喂给坡度、精神头与
  `PostureMapper`；缺档 → 缓坡 + Steady + `dashedGround`；睡眠记录缺失 → `dashedGround` + `emptySky`、天气置 nil、阶梯睡眠项改 0；
  手表 / HealthKit 不可用 → `figureSketch`、u = 0、无投影；校准中 → `figureSketch` + `lockedBody` + 持平体型；天气 nil → `emptySky`；
  不透明度照算；`stateDuration = max(0, now − stateSince)`；`keyframePhase = 0`；`sceneVersion = SceneEngine.version`。
- `SceneTimelineBuilder.entries`：候选时刻 = {from} ∪ 天气转换 ∪ 姿态端点 ∪ 晚间 ∪ 年龄行收回，裁到 [from, until] 后升序；
  每条参数 = base 替换 weather（最后一个 `at ≤ t`；`emptySky` 时不生效）/ posture（含 t 的区间，否则 base）/ position
  （已结束段 Δu 之和 + 进行中段按时间线性累积，钳 [0, 1]；`figureSketch` 时不累积）/ 投影（领先 ≤ 0.05 收回）；
  `showsAgeLine` 只在 [from, ageLineUntil) 为真；相邻同画面去重；封顶 48 条。另公开 `parameters(at:snapshot:)` 供 Task 12/14 单点求值。
- `ActivityRecognitionPhase`（顶层任务要求的枚举状态机，收 Task 7 疑虑 2）：`.awaiting(state)` → `advance(bucket:...)` →
  `.advanced(state:exerciseEnded:)`。`advance` 内部先在更新前快照上调 `hasExerciseEnded` 再 `step`，调用方只能拿到正确顺序的结果，
  没有「先 step 再问」的 API。Task 12 接线时用它，不直接调那两个静态函数。

测试 4 个新文件：`SceneComposerTests.swift`（12 条，含 10 行参数化线稿态表）、`BodyShapeTests.swift`（8 条）、`TimelineTests.swift`（10 条）、
`ActivityRecognitionPhaseTests.swift`（4 条）；`TestSupport.swift` 加 `SceneFixtures`（35 岁男 k = 48/45 的黄金阶梯与「一切正常」输入）。
简报测试清单 17 条全部有对应测试，名字按清单；另加顶层任务点名的「权重连续不跳」「条目上限」「线稿不前移」「天空空白不生效」。

## 金标准值推导

| 项 | 推导 | 值 | 容差 |
|---|---|---|---|
| 黄金 u 六点 | Task 5 阶梯 (ML − min)/(max − min)，k 约掉 | 0.234 / 0.339 / 0.630 / 0.855 / 1.0 / 0 | 0.001 |
| 投影封顶 | 6,000 步 + 10 步/分 × 780 min = 13,800 → 10,000 | û = 1.0 | 1e-12 |
| 投影阈值 | 6,000 → 7,000 步 u 0.742（差 0.11，画）；→ 6,300 步 u 0.664（差 0.034，不画） | | 0.001 |
| 体型平滑 | Δ 0 → −4：−4(1 − (1−α)^n)，n = 1 / 4 / 12 | −0.636 / −2.0 / −3.5 | 0.002 / 1e-9 / 1e-9 |
| 拄杖滞回 | 4.0（上）→ Δ 3 → 3.841（保持）→ Δ 0 → 3.230（收）→ Δ 10 → 4.307（再上） | | 0.001 |
| 不透明度 | 1 − 0.3(hw − 1.5)/1.5 | 1.5 → 1.0、2.25 → 0.85、3 → 0.7、4 → 0.7 | 1e-12 |
| 走动段 | 10:50–10:55 Δu 0.04；10:52:30 展开 | 0.5 → 0.52（半程）→ 0.54 | 1e-9 |

## 裁定（简报没写死、我定的）

1. **有效状态档统一**：`isProvisional || !isScored || isTravel` 时把 `statusTier` 视为 nil，坡度、精神头、姿态（`PostureMapper` 的「今晨 Recover」）
   三处用同一个值——TRAVEL 日带 Recover 档不会画歇着。`statusTier == nil` 本身（UNSCORABLE）也置 `dashedGround`（简报常量表「缺档 → gentle + dashedGround」）。
2. **睡眠记录缺失时天气置 nil**（不只置 `emptySky` 标志），时间线展开时 `emptySky` 的基参数不接受天气转换——天空空白在整段时间线上稳定，
   不会 07:00 空白、11:25 突然多云。
3. **拄杖滞回作用在平滑后的 Δ**（不是原始后验 Δ），与 κ/σ/ρ 同一输入；否则体型还在年轻侧时拐杖可能先出现。
4. **走动段 Δu 在段内按时间线性累积**：段起点条目位置未变，段终点条目 +Δu，中途 reload 得到比例值——位置在时间上连续；
   投影 û 不随 Δu 前移，只在领先 ≤ 0.05 时收回（û 本来就是速率外推，走动段是它的一部分）。
5. **`figureSketch` 时不累积 Δu**：Δu 是节奏表的预期步数不是测到的，「位置停在起点」的线稿小人不能凭预期前移（「绝不用旧值冒充今日值」同一原则）。
6. **去重规则 = 参数与 `showsAgeLine` 都相同的后一条丢弃**；20:00 晚间条目在阶段 3 字幕为空时与前一条无差别，会被去掉——「条目仍放」落实为
   `eveningEntryAt` 仍是候选时刻，阶段 4 晚间字幕非空后自然出条目（见疑虑 2）。
7. **`BodyShapeSmoother.update` 对更早的 `weekIndex` 也无副作用**（不只同周）：乱序周更没有合法含义，忽略比二次平滑安全。
8. **`Timeline.maxEntries = 48`**：按时间顺序保留最早的，超出靠下一次 reload 续上。
9. **`hasExerciseEnded` 顺序封装为 `ActivityRecognitionPhase`**（enum 两态），不改 Task 7 的两个静态函数签名。

## 变异验证（五组，均在验证后经 `git checkout` 原样还原，`swift test --no-parallel` 回到 1050/1050）

| 变异 | 结果 |
|---|---|
| 不透明度系数 0.3 → 0.2（简报 #1） | 5 处红：常量回归 + hw 2.25 → 0.9、hw 3 → 0.8、合成 0.9、线稿态 0.733 |
| 体型平滑 α → 0.5（简报 #2） | 7 处红：黄金三点 −2.0 / −3.75 / −3.999、常量、滞回剧本 5.875 |
| 坡度映射 Recover ↔ Go 对调（顶层 #1） | 4 处红：`SlopeTier(tier:)` 两档 + 合成两档 |
| 线稿态条件去掉——缺档不置 `dashedGround`（顶层 #2） | 5 处红：线稿态表 PENDING / UNSCORABLE / 临时 / TRAVEL 四行 + 坡度测试 |
| 线稿态条件去掉——校准中不置 `figureSketch + lockedBody`（顶层 #2 第二种） | 1 处红：线稿态表「校准中」行 |
| 时间线去重去掉（顶层 #3） | 6 处红：「升序且去重」相邻相同 2 处 + 期望序列 3 处、`emptySky` 条目数 |

## 与简报的偏差

- 简报测试清单说「线稿态表七行」，实现为 10 行参数化（七行规格表 + 「一切正常」+ 「无天气」+ 校准中单列），每行同时断言标志、坡度 / 精神头、天空、位置、体型。
- 简报文件清单外新增 `ActivityRecognitionPhase.swift` 与其测试（顶层任务要求）。
- 规格 10.2 与 15 节的不透明度系数已同步改 0.3 并注明日期与原值（计划附录 B 第 4 条「规格由 Task 8 顺手改一行」）。

## 疑虑与留给后续的

1. **`SettlementFacts.watchWornYesterday = false` 把今日位置钉在 u = 0**（简报规则），即使今天步数读得到——规格 10.6 原文是「位置停在起点」，
   「起点」与「u = 0」对睡够的用户差 0.23。按简报实现；收口闸看是否改成「停在 0 步的起点」（`PositionMapper.position(steps: 0)`）。
2. **20:00 晚间条目在阶段 3 会被去重掉**（裁定 6）。若 Task 14 需要一个 20:00 的条目做 `.atEnd` 刷新锚点，要么给 `SceneSnapshot` 加晚间字幕字段，
   要么 Task 14 自己在末尾补一条——本包不放两条相同画面的条目（顶层硬约束）。
3. **走动段 Δu 的段内线性累积**意味着组件在段中 reload 会看到中间位置；若 Task 13/14 用 `ProgressView(timerInterval:)` 自己做段内连续位移，
   应以段起点条目的 `position` 与终点条目的 `position` 为两端，不要再叠加本包的比例值。
4. **`SceneInputs` 里 `ladder.sleepMicrolives` 与 `facts.hasSleepRecord` 有冗余**：Task 11 按 TST nil 建阶梯时睡眠项已是 0，本包仍强制改 0——两边一致时无差别，
   不一致时以 `hasSleepRecord` 为准。
5. `Timeline.maxEntries = 48` 与「走动段线性累积」都是裁定值 / 裁定规则，实机看 WidgetKit 条目数与内存后再定。
