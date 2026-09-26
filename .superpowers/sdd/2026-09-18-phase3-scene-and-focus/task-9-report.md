# Task 9 报告：FocusSession——状态机、节奏表、专注成本四量、自评、Live Activity 内容模型

日期 2026-09-19。分支 `main`。测试 1109/1109（原 1050，新增 59：FocusSessionTests 58 + SceneEngineTests 1）；
`xcodebuild build -project DualVitals.xcodeproj -scheme DualVitals -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` BUILD SUCCEEDED。
`FocusSession.version` 仍 `"3.0.0"`。FocusSession 只 import Foundation + VitalsCore（不 import SceneEngine，姿态用 rawValue 字符串）。
`Package.swift` 未改：Task 1 已立 `FocusSession` 库与测试 target，依赖正是 `["VitalsCore"]`。

## 做了什么

`Sources/FocusSession/` 新增 20 个文件（契约签名逐字取自简报；不同类型各占一文件；全部 `Sendable + Equatable + Codable`，
ActivityKit 内容状态与事件 / 副作用另加 `Hashable`）：

- `FocusConstants`：规格 10.5 / 8.2 / 9.2 / 15 常量表逐条——节奏四档 50/5、40/5、30/10、25/10；兜底 3 h / 4 h；通知 ≤ 8；1.5 s 取消窗；
  80 步/分（位移与采纳信号各一条）；合格读段 10 min；成本分档 ≤5 / (5, 15] / >15、斜率 >2 bpm/10 min、回落目标 +5、≤5 / (5, 10] / >10、
  覆盖 0.60、句长 20；收尾保留 15 min；自评 1…5。**裁定值**两条：`Cost.minimumSlopeBuckets = 3`（两点连线不是趋势）、
  `Cost.bucketLength = 5 min`（与 `SceneConstants.Activity.bucketLength` 同值、不跨包引用）。措辞集中在 `Cost.Wording`，姿态字符串在 `Posture`。
- 契约值类型：`FocusKind`（带 `timeout`）、`SegmentKind`、`Segment`（`[start, end)`，解码校验）、`Rhythm`（`standard(for:)`，nil → Steady；
  两段 ≥ 1 min 前置条件 + 解码校验）、`EndReason`、`SelfRating`（`init?(rawValue:)` 只收 1…5，解码范围外抛错）、`HeartRateBucket`、
  `FocusCost`（三个心率量可选 = 样本不足，`hasSufficientHRCoverage`）、`FocusSessionState`（简报字段 + `cost: FocusCost?`、`timeoutDate`、`isEnded`）、
  `FocusPhase`、`LiveActivityContent`。
- `FocusSessionMachine` 原语（简报契约）：`start` / `plannedSegments(kind:start:rhythms:)`（预排：读走交替到 3 h、末段截断；运动单段到 4 h；
  第 k 对用 `rhythms[k]`、超出用最后一个——规格 9.2 的注入点，阶段 3 只传一个）/ `phase(of:at:)`（左闭右开；`now ≥ 兜底` → `.ended(.timeout)`）/
  `end`（幂等；`at ≥ 兜底` 时时刻钳到兜底、原因强制 `.timeout`；`at < start` 钳到 start）/ `transitionTimes`（走动段起点，取前 8）/
  `completedSegments`（截到 `min(until, end)`，零长不出）/ `walkPositionDelta`（阶梯退化给 0，非有限步数按 0 步）/
  `isEligibleReadingSegment`（读段、按会话结束截断后 ≥ 10 min、实际终点早于兜底）。
- `FocusSessionMachine.reduce(_:event:upcomingWeather:)`（顶层硬约束的 `(state, event) → (state, effects)`）：`FocusEvent` 六种
  （`start` / `tick` / `userEnd` / `exerciseEnded` / `costComputed` / `rate`，时刻全由事件携带），`FocusEffect` 七种
  （`scheduleWalkNotifications` / `cancelWalkNotifications` / `presentLiveActivity(content)` / `dismissLiveActivity(after:)` / `computeCost(until:)` /
  `recordEvent(FocusLogEntry)` / `reloadWidget(reason)`），`FocusTransition { state?, effects }`。三条结束路径共用一段固定顺序的收尾 effects。
  `FocusLogEntry.kind` 给出计划「事件种类新增」的 `"focusSession"` / `"selfRating"`。
- `FocusCostCalculator.cost`：会话窗 `[start, min(until, end, 兜底))`，会话桶 = 起点落在窗内的桶；高多少 = 有心率桶均值 − base；一路往上 =
  最小二乘斜率 × 10 min（≥ 3 桶）；回落 = 每个走完的走动段之后（到下一走动段起点 / cutoff 为止）首个均值 ≤ base + 5 的桶起点 − 段终点，多段均值；
  坐了多久 = 读段累计分钟四舍五入；覆盖 = 有心率桶 / 会话桶（无桶 0）。`sentence`：坐了 N 分钟 → 心率 X（斜率成立时「一路往上」替代）→
  起身后 Y；覆盖 < 0.6 只说坐了多久；超长按尾段丢弃。
- `LiveActivityContentBuilder.content`：读段 current = 读段、next = 走动段、`staleDate` = 读段 end；走动段 current = 走动段、next = 下一读段、
  `staleDate` = 走动段 end（同一规则：过期就画 `next`）；运动 current = 运动段、`staleDate` = 兜底；结束 `isEnded`、`awaitingRating = selfRating == nil`、
  `costSentence`（空句 → nil）、姿态 `standing`。

测试 11 个文件 58 条：简报 17 条全部有对应测试（名字按清单），另加顶层任务点名的三条结束路径各一、逐档节奏（`节奏表四档` + `逐档段数与走动段数`
四档参数化）、归约器 10 条、坏 payload 解码。`SceneEngineTests` 加一条钉 `Posture` 五个 rawValue，与 `FocusConstants.Posture` 互为守卫。

## 金标准值推导

| 项 | 推导 | 值 |
|---|---|---|
| 预排段数 / 走动段数 / 末段 | go 50/5：3 对 165 + 读 15；steady 40/5：4 对整 180，末段是完整走动；care 30/10：4 对 160 + 读 20；recover 25/10：5 对 175 + 读 5 | 7/3/15、8/4/5、9/4/20、11/5/5 |
| 通知封顶 | 10/5 自定义：12 个走动段 → 取前 8，末条 115 min | 8 |
| Δu_walk | 6,000 → 6,400 步在 [6000, 8000] 段内线性：0.4533 × 0.2 / (0.7467 + 1.2715) | 0.044925（容差 1e-5） |
| 斜率 | 8 桶每桶 +1.5 bpm = 3 bpm / 10 min；0.75 → 1.5 不说 | 3 / 1.5（容差 1e-9） |
| 回落 | 走动段 50–55 后 55 桶 72、60 桶 68、65 桶 64 → 首个 ≤ 65 在 +10；两段 10 与 5 均值 | 10、7.5 |
| 回落下界 | 55 → 95 全 80 bpm：最后桶终点 95 − 55 | 40（落得慢）；62 min 结束只观察 10 → nil |
| 覆盖 | 19 桶 10 桶有值 | 10/19 = 0.526 → 只说坐了 |
| 句长 | 「坐了 180 分钟，心率跟平时一样，起身后落得慢」字母数字计 | 20；分档全组合穷举 ≤ 20 |

## 裁定（简报没写死、我定的）

1. **`FocusSessionState` 加 `cost: FocusCost?`**：规格 10.5「记录」含 cost 四量，归约器在 `costComputed` 后要它才能把成本句放进 Live Activity 内容；
   只增不改，Task 10 落库时直接取。
2. **「字」的口径 = 字母与数字，标点与空格不算**：按此四量任一分档组合都 ≤ 20（最长恰 20），截尾只是安全网；若数空格与标点，规格自己的示例就是 20、
   三位数分钟的多数组合会被截掉回落句。
3. **回落分档措辞按规格表字面拼「起身后一般」**（不是「起身后回落一般」）——后者会让「≥100 分钟 + 跟平时一样 + 一般」这一组合超 20 被截；
   信息完整优先于顺口，收口闸可改措辞。
4. **回落分钟 = 首个达标桶起点 − 走动段终点**（不取桶中点或终点）：5 分钟桶本来就 ±2.5，取起点是「首次观察到 ≤ base+5」的字面；
   走动后始终不回落但已观察 > 10 min 的段取「最后有心率桶终点」作下界计入（落得慢成立），观察不足 10 min 的不计；会话在走动中结束的段不算回落。
5. **斜率至少 3 桶**、**会话桶 = 起点落在窗内**（跨起点的桶不算，跨 cutoff 的算）、**坐了多久四舍五入到分钟**。
6. **`end` 的钳制**：`at ≥ 兜底` → 时刻 = 兜底、原因 = `.timeout`（app 睡着后补记的手动结束，真实结束是兜底）；`at < start` → start。
7. **`phase` 在 `now < start` 按第一段**（不另设「未开始」相）；手工构造的带缝段表退回最后一个起点 ≤ now 的段；空段表按兜底结束。
8. **合格读段用实际终点**：用户在 176 min 结束时末段（预排 165–180）实际 11 min 且早于兜底 → 合格；兜底截断或 < 10 min 不合格。
   规格 9.2「会话未被 3 小时兜底截断」按段判（只有被截的那段不合格），不整场作废。
9. **归约器**：`start` 在进行中忽略（组件按钮此时是「结束」）；`tick` 未到兜底只发 `presentLiveActivity`（服务按 `==` 去重）；
   `exerciseEnded` 对读书会话忽略（读书没有自动收尾）；`rate` 首击为准、结束前忽略；`costComputed` 结束前忽略。
   Live Activity 的 start / update / end 判定留给 Task 12 的 presenter（`presentLiveActivity` 一个 effect + `dismissLiveActivity(after:)`），
   本包不区分——ActivityKit `end` 后不能再 update，是否在成本句到位前就 `end` 是 presenter 的事。
10. **运动会话的成本句**：坐了 0 分钟时省略「坐了」，只剩心率句；什么都没有给空串，内容模型把空句映成 nil。
11. **`Segment` / `Rhythm` 解码校验**（终点 ≥ 起点、分钟 ≥ 1），坏 payload 抛错不崩，与 `MicrolifeLadder` 同一做法。

## 变异验证（六组，均在验证后按备份逐字节还原，`swift test --no-parallel` 回到 1109/1109）

| 变异 | 结果 |
|---|---|
| 预排不截断最后一段（简报 #1） | 11 处红：预排段数 / 末端 / 末段长度、逐对注入、Live Activity 末段 |
| 回落目标改 base+10（简报 #2） | 4 处红：单段 10 → 5、两段均值 7.5 → 2.5、措辞 |
| 三小时兜底去掉——`phase` 不在兜底给 `.ended(.timeout)`（顶层） | 5 处红：四态 180 / 600 min、运动 240 min、收尾内容、结束后可再开始 |
| 三小时兜底去掉——`end` 不钳到兜底 / 不强制 timeout（顶层第二种） | 6 处红：结束路径三 + tick 兜底收尾 |
| 「一路往上」判定改反（> → <）（顶层） | 11 处红：斜率 3 / 1.5 / −3、恰好 2、字面示例、最长组合、成本回喂 |
| 节奏表陡坡与平地对调（顶层） | 62 处红：预排、锚点、通知时刻、回落窗等 |

## 与简报的偏差

- 契约之外新增：`FocusSessionMachine.reduce` 与 `FocusEvent` / `FocusEffect` / `FocusTransition` / `FocusLogEntry` / `FocusReloadReason`
  五个类型（顶层硬约束）；`plannedSegments(kind:start:rhythms:)` 公开（规格 9.2 注入点）；`FocusSessionState.cost`；
  `FocusKind.timeout`、`FocusSessionState.timeoutDate / isEnded`、`Segment.contains / minutes`、`FocusPhase.isEnded` 等便利成员。
- `LiveActivityContent.staleDate` 在走动段中 = 走动段 end（简报只写了读段 end；同一规则的延伸）。
- `SceneEngineTests` 加一条 `Posture` rawValue 守卫（非本任务文件清单）。

## 疑虑与留给后续的

1. **Live Activity 的 end 时机**：成本要等心率桶（手表同步有时延，规格 18），收尾内容分两步到（先 `isEnded` 无句、后带句）。ActivityKit `end` 后不能
   update，Task 12 的 presenter 应在收尾时只 `update`、到 `dismissLiveActivity(after:)` 或自评后才 `end`；`computeCost` 拉桶失败也要回喂
   （空桶 → 覆盖 0）否则内容停在无句态。
2. **走动段结束后的下一读段**：LA 内容只带 current + next，走动段过期后视图没有再下一段的数据，靠 app 醒来 `tick` 刷新；组件 timeline 不受影响。
   Task 14 若要不靠唤醒，可让内容多带一段（改 `LiveActivityContent`，本包一处改）。
3. **每段随机化的记录**：`plannedSegments(rhythms:)` 能按对注入，但 `FocusSessionState.rhythm` 只记一个；阶段 4 逐段臂应按规格 9.2 单独落表
   （段序号 + 两个因子的臂），`experimentArm` 字符串只够记整场。
4. **「起身后一般」措辞**（裁定 3）与「字」口径（裁定 2）都是为放下 20 字做的取舍，收口闸看是否改句式。
5. **成本对运动会话意义有限**（心率必然高）：Task 12 可只对读书会话展示句子；本包对两种会话都算。
6. `walkStepsPerMinute` 与 `walkAdoptionStepsPerMinute` 同为 80，分两条是简报的意思（位移 vs 采纳信号可独立调），阶段 4 消费后者。
