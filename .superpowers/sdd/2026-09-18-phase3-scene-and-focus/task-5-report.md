# Task 5 报告：微生命——寿命表、k、行为当量、截断与粒度、28 天均值、位置阶梯、SRI

日期 2026-09-19。分支 `main`。测试 968/968（原 926，新增 42）；`xcodebuild build … iPhone 17 Pro` BUILD SUCCEEDED，
`DualVitalsKit_AgeEngine.bundle/LifeTables.json` 已随 app 打包。`AgeEngine.version` 仍 "3.0.0"（首次落这些数值路径，不是改既有结果）。

## 做了什么

`Sources/VitalsCore/MicrolifeLadder.swift`（Task 4 留下的前置文件）：契约签名逐字；分段线性两端封顶，非有限步数按 0 步；
`minimum / maximum / stepCap` 派生；自定义 `init(from:)` 校验节点（不等长 / 非升序 / 非有限 → `DecodingError`，不崩溃）。

`Sources/AgeEngine/` 新增 8 个文件 + `Resources/LifeTables.json`，`Package.swift` 给 AgeEngine 加 `resources: [.process("Resources")]`：

- `AgeParameters+Microlife.swift`（规格 6.6、10.1、15）：30 / 17,532 / 365.25；截断 5、粒度 0.5；步数 knots 逐字（4k +2.2、6k 0、8k −1.7、10k −2.8）、
  over60Shift −2,000、over60Age 60、w 0.5、r 0.3/0.5/0.6；睡眠 6 h / +1.3 / 8.5 h / 0 / w 0.4 / r 0.85 三端同值；久坐 w 0；
  28 / 14（裁定）/ 不可评估标签 {TRAVEL}；Scene.zeroStepYears 3.0；SRI 7 / 5 / 4 / [60, 95] / 1440；寿命表五区域、回退 WORLD、资源名。
- `LifeTable.swift` + `LifeTableError.swift`：年龄网格线性插值、越界取端值；`bundled(region:)` 从 `Bundle.module` 读一次并缓存（`Result` 静态常量），
  找不到区域抛 `regionNotFound`；Codable 自校验。
- `MicrolifeConverter.swift`：`k = 17,532 × s(age) / (RLE × 365.25)`；`stepsYears`（结算版：≤首点常数、节点线性、≥末点封顶；≥60 岁节点 −2,000）；
  `sleepYears`；`behaviorDeltaYears = Σ r·w·years`（缺失记 0）；`microlives`（−k × Δ 再截断）；`displayGranule`（0.5，half away from zero）。
  另公开 `stepsTermYears / sleepTermYears / clampToDailyCap / settlementKnots / sceneKnots`。
- `DailyMicrolives.swift`、`DailyMicrolifeSettler.swift`：中心 (r mid, b 0.09)；四角 r ∈ {0.3, 0.6} × b ∈ {0.085, 0.10}——岁当量表是按 b = 0.09 换算的，
  换 b 时整体乘 0.09/b；各角 × (−k)、截断后取 [min, max]；分项未截断；TRAVEL → `isEvaluable = false` 数值照算；缺步数或睡眠 → `isPartial`。
  `rollingMean28`：取最近 28 条、只计可评估日、≥14 才给均值（不求和、不补零）。
- `MicrolifeLadderBuilder.swift`：knots 画面版 [(0, +3.0), (4000, +2.2), (6000, 0), (8000, −1.7), (10000, −2.8)]（≥60 岁后四点 −2,000、首点仍 0）×(−k × 0.25)；
  `sleepMicrolives = −k × 0.34 × sleepYears(TST)`，TST nil → 0；`sleepMinimum` 取 <6 h。
- `SleepRegularityIndex.swift`：8 个当地日 × 1440 分钟的布尔矩阵，记录（含小睡）按 [start, end) 标 asleep；有效日 = 有非小睡记录与之相交；
  只比两日都有效的相邻对；有效日 <5 → nil；SRI = 200·p − 100。`smoothed`：最近 4 个周值均值，<4 → nil，截断 [60, 95]。

测试 7 个新文件（`Tests/VitalsCoreTests/MicrolifeLadderTests.swift` + `Tests/AgeEngineTests/` 6 个）+ `TestSupport` 两个寿命表替身。
简报测试清单 18 条全部有对应测试，名字按清单。

## 寿命表来源（不是回忆值）

`Resources/LifeTables.json` 五区域全部取自 **WHO GHE 2021**（指标 `LIFE_0000000035` "ex - expectation of life at age x"，2021 年，
API `https://ghoapi.azureedge.net/api/LIFE_0000000035`，取数 2026-09-19，四舍五入到 0.01 年）；`WORLD` = WHO GLOBAL 汇总。
JSON 的 `source` 字段写了 URL 与年份。年龄网格 **0, 5, …, 85**（WHO 表在 85+ 是开区间，>85 岁沿用 85+ 的值）——契约注释写的
"0, 5, …, 100" 是形状描述，WHO 不给 90–100，为保持五区域同源没有混入各国统计局表。

| 区域 | 男 e0 | 男 e35 | 女 e35 | k(35, 男) |
|---|---|---|---|---|
| WORLD | 68.89 | 38.54 | 42.97 | 1.245 |
| CN | 74.95 | 41.43 | 46.48 | 1.159 |
| US | 73.72 | 41.13 | 45.51 | 1.167 |
| JP | 81.71 | 47.46 | 52.70 | 1.011 |
| GB | 78.27 | 44.34 | 47.62 | 1.083 |

**⚠️ 事实：简报「校验值：WORLD/CN 男 35 岁 RLE ≈ 45 年」不成立**——WHO 2021 是 WORLD 38.5、CN 41.4；≈45 是英国男（44.3），
即 Spiegelhalter 2012 的口径。规格 6.6 的「35 岁男 RLE 45 → k ≈ 1.07」是公式校验（用合成表钉 48/45 = 1.0667）；内置表的对拍改用 GB
（1.083，容差 0.04），「25 岁与 45 岁落在 ±20%」也用 GB（0.890 / 1.235，相对 1.0667 为 0.83 / 1.16；规格写 ≈0.85 / ≈1.2）。
CN 男 45 岁 k = 1.34，已超 +20%——中国用户的 k 整体比英国高 7–10%，是寿命表事实不是 bug。

## 金标准值推导

| 项 | 推导 | 值 | 测试 |
|---|---|---|---|
| k 锚点 | 17,532 × 1.0 / (45 × 365.25) = 48/45 | 1.066667 | 0.01 / 1e-12 |
| 10,000 步 + 7 h（35 男 k = 48/45） | −k × 0.25 × (−2.8) | +0.746667；区间 [k×0.3×0.5×2.8×0.9, k×0.6×0.5×2.8×0.09/0.085] = [0.4032, 0.9487] | 1e-12 |
| 2,000 步 + 5 h | 睡眠 −k×0.34×1.3 = −0.471467；步数 −k×0.25×2.2 = −0.586667 | −1.058133；区间 [−1.2446, −0.7411] | 1e-12 |
| 截断 | 常数表 RLE 4 → k 12：2,000 步 + 5 h 中心与两端 −5，分项 −5.304 / −6.6 未截；10,000 步 + 7 h 上端 5、下端 4.536 | | == / 1e-9 |
| 阶梯黄金 ML | knots −k×0.25×[3.0, 2.2, 0, −1.7, −2.8] = [−0.8, −0.586667, 0, 0.453333, 0.746667]；sleepMin −0.471467 | min −1.271467、max 0.746667 | 1e-12 |
| 黄金 u 六点 | (ML − min)/(max − min)，k 约掉：0.442/1.892、0.642/1.892、1.192/1.892、1.617/1.892 | 0.2336 / 0.3393 / 0.6300 / 0.8547 / 1.0 / 0 | 0.001 |
| SRI 午睡例 | 8 天 01:00–07:00 + day 2 午睡 1 h → 两对各 60 分钟不一致 | 200 × 9960/10080 − 100 = 97.619 | 1e-9 |
| SRI 半重叠 | 偶数日 00–12、奇数日 06–18 → p = 0.5 | 0 | 1e-9 |

## 裁定（简报没写死、我定的）

1. **b 区间怎么进行为项**：岁当量表是 ln(HR)/0.09，四角把 years 乘 0.09/b（b 0.085 → ×1.0588，b 0.10 → ×0.9）。对每个 b Δ 在 r 上线性、
   对每个 r Δ 在 b 上单调，矩形极值必在角上，中心必在区间内——不需要像 Task 4 那样取凸包，但代码仍 `min(corners, value)` 兜底。
2. **SRI 有效日**：至少一条非小睡记录与该当地日相交（跨午夜的主睡眠让前后两日都有效）。小睡只改状态不改有效性。
   API 没有夜内醒段，SRI 略高估；方法页要写。
3. **SRI 的 `smoothed` 输入**按契约是 `[Double]`（调用方只传非 nil 周，升序）；多于 4 个取最近 4 个。
4. **`rollingMean28` 多于 28 条只取最近 28 条**（契约说"最多 28 条"，这里防御性截尾而不是 precondition）。
5. **阶梯与 `stepMicrolives` 的非有限输入按 0 步**（widget 进程消费，不用 precondition 崩溃）；`LifeTable` / `MicrolifeLadder` 的 init 仍 precondition，
   但 Codable 解码路径改为抛 `DecodingError`（跨进程 payload 坏了不能崩 widget）。
6. **≥60 岁的平移作用在结算版与画面版两处**，画面版首点固定 0 步：[0, 2000, 4000, 6000, 8000]，`stepCap` 8,000 与规格 10.1 虚线投影封顶一致。
7. **寿命表缓存**为 `static let Result`，解析失败每次 `bundled` 都重新抛同一原因（不静默回退）。

## 变异验证

| 变异 | 结果 |
|---|---|
| 阶梯首点 +3.0 → +2.2 | 「阶梯黄金 u 六点」红（5 处：睡够 0 步变 0.261）；「阶梯黄金 ML」红（2 处）；常量回归红（1 处）；共 8 处 |
| `rollingMean28` 去掉可评估过滤 | 「28 天均值只计可评估日且不足 14 天为 nil」红（2 处：TRAVEL 日被计入、13 天 + 15 TRAVEL 给了值） |
| `rollingMean28` 改成求和 | 同上红（3 处）+「是均值不是求和」红（2 处） |
| 去掉单日截断 | 「单日截断 ±5 与 0.5 粒度」红（3 处）+「四角区间包含中心且经截断」红（2 处） |

每次变异后 `diff` 核对还原，最终 968/968。

## 与简报的偏差

- 年龄网格 0, 5, …, 85 而非 …100（WHO 上限）；`LifeTable.bundledRegions` 额外公开。
- 新增 API（契约签名全部保留）：`MicrolifeConverter.stepsTermYears / sleepTermYears / clampToDailyCap / settlementKnots / sceneKnots`、
  `AgeParameters.Microlife.SRI.minutesPerDay`、`LifeTableError`。
- 简报「WORLD/CN 男 35 岁 RLE ≈ 45」校验值改为 GB（见上），WORLD/CN 的真实值另钉。

## 方法页要说的话（交 Task 15）

- 「折算」限定词；1 微生命 = 30 分钟；k 随所在地寿命表与年龄变——同样的一天，中国用户比英国用户多约 7% 微生命幅度。
- SRI 用 WHOOP 睡眠区间（含小睡）按分钟比较相邻两日，没有夜内醒段所以略偏高；有效日 ≥5 才出周值，4 周平滑。
- 28 天均值只在可评估日上算，旅行日既不记负也不补零。

## 疑虑与留给后续的

1. **k 的地区差**：WORLD 男 35 岁 k = 1.245，比规格举例的 1.07 高 16%；用 WORLD 回退的用户（区域未知）会比同龄英国用户「走得快」。
   Task 11 决定区域来源（`Locale.region` 还是设置页）时要知道这点；也可以考虑回退用 CN 而不是 WORLD（本产品首批用户在中国）。
2. **85+ 取端值**：90 岁用户 k 会被高估（e90 真值约 3.5 vs e85 5.35），日截断 ±5 兜住，但阶梯数值会偏大——u 不受影响。
3. **CN 男 45 岁 k = 1.34 超出规格「±20%」**——规格的 ±20% 是对英国表说的，中国表本来就不满足；不改常量，写进这里。
4. SRI 定义与 Phillips 2017 的差别（只有区间、无醒段、有效日判定靠记录相交）会让实际 SRI 比文献人群偏高 2–5 分，参照 80 是否要上调，等真实数据。
