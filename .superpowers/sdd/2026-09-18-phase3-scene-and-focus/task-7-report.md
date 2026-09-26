# Task 7 报告：SceneEngine——活动识别与姿态映射

日期 2026-09-19。分支 `main`。测试 1016/1016（原 997，新增 19）；`xcodebuild build -project DualVitals.xcodeproj -scheme DualVitals -destination 'platform=iOS Simulator,name=iPhone 17 Pro'` BUILD SUCCEEDED。
`SceneEngine.version` 仍 `"3.0.0"`（本任务是新功能落地，不改变既有数值路径，按 Task 6 报告的先例不升版本号）。

## 做了什么

`Sources/SceneEngine/` 新增 8 个文件（契约签名逐字取自简报）：

- `SceneConstants+Activity.swift`：规格 10.4 / 15 常量表逐条（`Sedentary` 20/+10/2 桶、`Walking` 100/+25/1 桶进入 1 桶退出、
  `Exercise` 650/+30/2 桶进入、通用退出 1 桶 / 断续 4 桶、结束量级 +15/100、`unknownAfterNoHR` 15 min、
  `Baseline` 14/7 天、**裁定** 24 桶最小静止样本、RHR+8、`PostureRule` 10 min / 0.1 / 30 min）。
  `intermittentSports`、`IntermittentDetection`（停走判断的三个数字）标为裁定值/文档常量——规格只给了
  「golf/tennis/球类」与「≥3 分钟静止段、20 分钟窗 ≥2 段」的描述，没给算法；本包不 import HealthKit，
  不实现这个判断，只留常量供 Task 11/12 对照。规格「实机核对目标」（召回 ≥0.90、误判 ≤1/日）按简报原话
  不进 Swift 常量，只写进本文件的文档注释。
- `ActivityBucket.swift`、`ActivityState.swift`、`ActivityRecognizerState.swift`、`Posture.swift`、`SessionOverride.swift`：
  契约里的值类型，全部 `Sendable + Equatable + Codable`（`ActivityRecognizerState` 另有本任务新写的 Codable 往返测试）。
- `PostureMapper.swift`：识别状态 → 姿态，纯函数，会话覆盖优先，静坐三个「歇着」附加条件 OR。
- `ActivityRecognizer.swift`：核心状态机，`baseline(buckets:)` + `step(...)` + `hasExerciseEnded(...)`。

测试：`Tests/SceneEngineTests/ActivityTests.swift`，19 个 `@Test`（含 1 个 10 行参数化 = 计 1 个 `@Test`，
Swift Testing 按 10 个 test case 展开）。简报测试清单逐条对应，另加两条本任务自己认为该补的测试
（见下「与简报的偏差」）。

## 关键设计裁定（简报没写死、我定的）

1. **运动的退出触发 = 「结束」量级，不是入场条件的反面。** 规格判定表运动行的「退出宽限」列，与紧跟在表后面
   「运动结束的判定：HR < base+15 且 steps < 100」这句话，我把两者当成同一件事——状态机里运动态的退出触发
   直接用这个更严格的「结束」量级，而不是入场条件（steps≥650 或 HR≥base+30）的反面。理由：
   (a) 规格原文的表述顺序就是这样紧跟着给的；(b) 若退出触发用入场条件的反面，`hasExerciseEnded` 就需要一套
   独立于状态机 `exitGraceRemaining` 的计数器，但契约里 `ActivityRecognizerState` 只有一个宽限字段，
   `hasExerciseEnded` 的签名也只接受现成的 `state`，没有位置放第二个计数器；(c) 这样两个方向的验证都能满足——
   `intermittentExitGraceBuckets`（断续宽限 4 桶）在这套设计下真正参与状态机计数，能被变异验证捕获
   （见下）；若改用「入场反面」触发退出，这个常量在状态机里就是死代码，无法在包内测试里验证它的作用。
   代价：简报「运动 → 走路若走路条件成立，否则静坐若成立」这句话里的「走路」分支，在当前四个数值
   （结束条件 steps<100 与走路入场 steps≥100 互斥）下不可达——保留了这个检查（防御性/为未来调常量留口子），
   在 `fallBackFromExercising` 的注释里写明了这个事实。
2. **「否则保持」不算真正结束。** 宽限耗尽后，若这一桶既不满足走路也不满足静坐条件（罕见的中间量级），
   `current` 保持 `.exercising` 不变，此时**不**设置 `lastExerciseEnd`——只有真正切到走路或静坐才算「结束」，
   避免 `lastExerciseEnd` 与 `state.current` 互相矛盾。
3. **「优先级 运动 > 走路 > 静坐」的真正实现位置是 `highestSatisfiedState` 里 if 语句的检查顺序**，
   不是 `ActivityState.priority`（那个整数只用于比较「本桶最高态」与 `current` 的相对高低，决定走促进候选
   还是走回落分支）。变异验证 #2（见下）验证的就是这个检查顺序。
4. **`hrAboveBase` 在心率缺失时按 0 处理**：既不让「≤ 上限」类条件（静坐、走路）因缺数据而失败，
   也不让「≥ 下限」类条件（运动的心率路径）白白达标——缺心率的桶只能靠步数路径判定。
5. **`hasExerciseEnded` 的调用约定**：调用方应在**本桶更新前**的 `state` 快照上调用（先 `hasExerciseEnded`
   后 `step`），才能在「结束」真正发生的那一桶拿到 `true`；`step` 调用之后 `current` 已经不是
   `.exercising`，这个函数会一直回 `false`。已在文档注释里写明，测试里也是这个调用顺序。
6. **15 分钟无心率期间「不改 candidate」是字面意思**：候选字段原样冻结，不清零也不推进；`current` 被强制设为
   `.unknown`。恢复有心率后必须重新走一遍候选累积（哪怕候选恰好没被打断过）才能确认进入任何一态——
   这就是「恢复后需要重新进入」的含义，测试用「断前 2 桶已进静坐 → 3 桶无心率转未知 → 恢复第 1 桶仍未知、
   第 2 桶才回静坐」验证。
7. **`intermittentSports` 集合**是裁定值：规格只给「golf / tennis / 球类」的描述，没给完整枚举；按
   `HKWorkoutActivityType` 的 case 名列了高尔夫、网球、球拍类与常见球类共 17 项。本包不 import HealthKit，
   换算逻辑（`isIntermittentWorkout` 怎么从锻炼记录算出）留给 Task 11/12。

## 变异验证（四组，均在验证后原样还原，`swift test --no-parallel` 回到 1016/1016 绿）

| 变异 | 结果 |
|---|---|
| `Sedentary.enterBuckets` 2 → 1（简报变异 #1） | 常量回归红 + 「读书…第 2 桶进入静坐」红（`states[0]` 提前变 `.sedentary`）+「重新进入」测试红（4 处） |
| `highestSatisfiedState` 检查顺序改成 走路 → 运动（简报变异 #2，「优先级」的真正落点） | 新增的「优先级 运动 > 走路」专项测试红（2 处）；跑步/骑车/高尔夫剧本因数值互斥未被这条命中，已在报告里说明原因 |
| `Exercise.enterBuckets` 2 → 1（顶层任务变异 #1「把持续时间要求去掉」） | 常量回归红 + 「跑步」剧本红（`entering` 提前变 `[.exercising, .exercising]`，误判测试失败）+ 「优先级」测试与「骑车」剧本各带一处红 |
| `Exercise.intermittentExitGraceBuckets` 4 → 1（顶层任务变异 #2「高尔夫宽限改成与跑步相同」） | 常量回归红 + 「高尔夫标记为断续」剧本红（6 处：提前在第 1 个回落桶就判定结束并回落到静坐） |

第二组变异需要额外说明：顶层任务与简报都写「优先级改为 走路 > 运动 → 跑步剧本红」，但按规格给定的跑步夹具
（170 步/分、+50 bpm）验算，走路条件（HR ≤ +25）在这组数值下永远不成立，检查顺序对跑步剧本的结果没有影响——
这不是实现的漏洞，是这组测试数据本身对优先级顺序不敏感（骑车、高尔夫剧本同理，各自的数据只满足一态）。
为了让「优先级」这条规则真正被一组变异捕获，另加了一个专项测试（步数 700、心率 +20——同时满足运动的步数路径
与走路的入场条件），并用它验证了检查顺序的变异确实致红。已按顶层任务额外要求的两组变异（enterBuckets 去掉、
高尔夫宽限拉平）逐一复核，均按预期致红。

## 与简报的偏差

- 简报「变异验证」列的两组（静坐 enterBuckets、优先级）与顶层任务复述的两组（跑步 enterBuckets、高尔夫宽限）
  不完全一致；四组本报告都做了，结果见上表。
- 高尔夫的两个测试剧本用的数据不完全是字面意义上的「高尔夫」：「全程走路不抖动」剧本按规格给的
  「3 分走/2 分停、+15 bpm」构造（周期与桶对齐，桶级步数恒 180，全程判定走路，不触碰运动/结束逻辑）；
  「断续宽限 20 分钟」剧本为了触及运动态的退出宽限机制，先用高强度数值（步数 850、+50 bpm）把状态推进
  `.exercising`，再验证 `isIntermittentWorkout: true` 时的宽限确实是 4 桶而非 1 桶——这条测试验证的是
  **机制**（`intermittentExitGraceBuckets` 生效），不是"高尔夫这项运动本身的心率会到 +50"这件事；已在
  测试注释里说明。
- 新增了「优先级 运动 > 走路」专项测试与「手机端延迟」剧本（顶层任务要求，规格 13 节没有这一条，
  按"识别器禁止 Date()/Task，不读墙钟"这条全局约束设计：同一桶序列无论调用方何时真正调用 `step`，
  结果逐位相同）。

## 疑虑与留给后续的

1. `fallBackFromExercising` 里「回到上一层：运动 → 走路」这一分支在当前四个数值下不可达（见裁定 #1），
   是数值巧合还是应该保留给未来调参——留给收口闸看一眼常量是否会往这个方向调。
2. `hasExerciseEnded` 要求调用方在**未更新的** `state` 上调用，调用顺序容易错（先 `step` 后调用会永远拿到
   `false`）；Task 9/12 接这个函数时要注意，我在文档注释里写了但没有类型层面的保护。
3. `intermittentSports`、`IntermittentDetection` 三个数字目前只是文档常量，实际的"锻炼记录里数静止段"判断
   逻辑不在这个包里，Task 11/12 要单独实现并测试。
4. `Baseline.windowMinimumBuckets = 24`（≥2 小时静止桶）是裁定值，规格未给；若实机数据显示典型用户白天
   很难攒够 2 小时纯静止桶，可能需要调低，会影响 14→7 天→RHR+8 的回退频率。
