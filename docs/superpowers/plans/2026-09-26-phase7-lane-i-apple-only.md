# 阶段 7 车道 I：只戴 Apple Watch（没有 WHOOP）的用户——实现计划（精简简报格式）

> **For agentic workers:** 与[阶段 7 计划](2026-09-25-phase7-algorithms-and-data.md)同一套纪律：本计划只给签名、规则与测试名，**不给代码**；每个任务先写测试再写实现（红 → 绿），完成后跑本任务的变异验证再提交。任务号接着阶段 7 往后编（T29 起），T28 收口排在本车道之后。进度与状态以 [`docs/progress.md`](../../progress.md) 为准。

**Goal:** 让只戴 Apple Watch（夜里也戴）、没有 WHOOP 的用户得到完整的产品：山坡与小人、身体年龄与微生命、精神预报、动作、每日报告与周报。Apple 数据撑不起的层要**诚实地降级**（朦胧 / 「数据不够」），不冒充 WHOOP 的精度。同时把读取 HealthKit 生殖健康三类（R-P7-I4）接进 T12 的门控。

**Owner 的方向（2026-09-26）：** 上架美国 App Store 要考虑只有 Apple Watch 没有 WHOOP 的用户，以及男女差异；「按你计划，选综合最优」。裁定 R-P7-I1…I8 见 `docs/progress.md` 第 3 节，本计划只引用、不重复。

**Architecture:** 「夜间来源」（`NightSource`：`whoop` / `appleWatch`）按档案选一个，一个档案同一时间只有一个来源，换来源 = 设备更换（阶跃标记、重建基线）。Apple 来源的做法是**合成与 WHOOP 同形的记录**：从 HealthKit 的睡眠分期与夜间生理组装 `CycleRecord` / `SleepRecord` / `RecoveryRecord`（新 `CycleID` 命名空间 `aw-`），于是 `FeatureRowBuilder`、`DayBoundary`、`EngineService`、`AgeEngine`、`Insights` 的主体不动；差异集中在四处：HealthKit 读项（`HealthKitSource`）、夜的组装（`Ingestion` 新的纯函数）、结算与回填的来源协议（`Ingestion`）、引擎的按设备参数表（`ModelEngine` 升版）。回放实验室加 Apple 设备测量层与成对的 Apple 单持人群，引擎改动一律按预注册在它上面选、在留出种子上确认。

**Tech Stack:** 同阶段 7。验证：云端 Linux 只能编纯逻辑包；macOS 的测试与回放数字用 `.github/workflows/macos-verify.yml`（裁定 R-P7-I8）。

**基线：** `main` `1934382`（ModelEngine 2.13.0、AgeEngine 3.6.0、SceneEngine 3.4.0、ActionEngine 1.1.0、Experiment 1.2.0、Insights 1.0.0）。**开工条件**：阶段 7 在 Mac 上中断的七个任务（T10/T11、T12、T17、T20、T24、T25、T26）推送、盘点并合入之后（`docs/progress.md` 第 2 节）；本车道的实验室任务 T29 与纯函数任务 T31 不碰那些车道的文件，可以先做。

**范围（owner 的裁定 → 落点）**

| 委托项 | 落点 |
|---|---|
| 只戴 Apple Watch 也能用（R-P7-I1） | T29（实验室）、T30（读项）、T31（夜的组装）、T32（来源协议与结算）、T33（引擎按设备参数）、T35（下游）、T36（没有结算也画场景） |
| 要求戴表睡觉，没戴按缺失（R-P7-I2） | T31（没有主睡眠 → 不出行，由占位行补下标）、T32（引导与设置的端口文字，UI 随阶段 6） |
| 性别未设维持现状（R-P7-I3） | 不改；T29 的实验室照旧不产生 nil 性别 |
| 读生殖健康三类（R-P7-I4） | T34（接 T12 的 `ReproductiveStatusInterval`） |
| 男女差异：按性别的约束只进新预注册（R-P7-I5） | T33、T37 的预注册按性别各自满足硬预算 |
| 缺传感器只关该通道（R-P7-I6） | T31（逐通道缺失）、T33（结构性缺失的通道与次要门） |
| 已预注册的 T11、T12、T16、T21 不改，在 Apple 人群上复验（R-P7-I1） | T37 |

**不在本车道：** 任何视图（引导的「我夜里戴什么」一步、设置页的来源切换、审核演示模式随阶段 6）；WHOOP API 条款的本地存储问题（`docs/progress.md` B4，另立计划）；Apple 的 Readiness / Sleep Score / Health Age（HealthKit 不开放，规格第 3 节）；夜内心率的前后半夜对比（阶段 7 附录 B 推迟项）。

---

## 0. 依据与现状（一页）

逐条来自 2026-09-26 的四份调研（摘要在 `docs/progress.md` 第 7 节）：

- **今天只戴 Apple Watch 的用户什么都看不到。** 结算从 `whoop.recentCycles()` 开始（`SettlementCoordinator.swift:337`），`.notConnected` → `.noData`；回填停在 `BackfillIssue.whoopNotConnected`；`AppleDailyRecord` 以 WHOOP `cycleID` 为键、窗口来自 WHOOP 睡眠，所以连白天数据都不落库；没有结算 `SceneService.loadContext` 抛 `noSettlement`，场景一笔不画。
- **夜间 Apple 数据一项都没读**：`sleepAnalysis` 只用来判断「WHOOP 最近写过睡眠没有」（`TriggerHub.swift:221-232`）。
- **两个会让 Apple 单持悄悄失效的坑**：
  1. strain 恒缺 → `CovariateBuilder` 的三列永不建立 → `FeatureFilter` 对 ln rMSSD 与睡眠 RHR 取 `UpdateMask.none`，**这两个特征永远不进滤波**（身体年龄的 RHR 项、状态项、动作 D 的冷启动、实验的远端结局随之全空）。
  2. 确认层的红色要求呼吸率或皮温在当夜或前两夜 z ≥ 2（`EngineRunner.swift:245-256, 530-552`）；Apple 的呼吸率 / 腕温稀或缺时红色被压住。
- **写死了 WHOOP 特性的常量**：SWC 带下限 0.06（WHOOP 对 ECG ±5.9%）、ln rMSSD MCID 0.075、睡眠 RHR 个人范围下限 1 bpm（WHOOP 给整数）、SWS < 30 分 HRV 噪声 ×4、校准夜 ×4 并排出检测、皮温先验 33.5 °C、REM 900 s / TST 1800 s、+4 / +2 bpm、SpO2 0.5、训练者 HRV 先验 +0.25（来自 WHOOP 会员）。`UserProfile` 没有设备字段。
- **Apple 的数据现实**（外部调研，[H] = Apple 文档，[M] = 多源二手，[L] = 单一来源或推断）：
  - 睡眠分期 `sleepAnalysis` 自 watchOS 9；awake 只在睡眠样本之间；watchOS 11 起不写 inBed；≥ 1 小时的非计划睡眠也记 [H/M]。
  - HRV：`heartRateVariabilitySDNN` 每夜几条、对胸带 MAPE 约 29% [M]；`heartRateVariabilityRMSSD`（「Recovery HRV」）是 iOS / watchOS 27 的类型 [H]，据报只有 **Series 12 与 Ultra 4** 写 [M]。
  - 睡眠 RHR 要从睡眠区间里的心率算（`restingHeartRate` 是白天静坐估计、会被替换）[H]；Series 12 每 5 秒采心率，更早的手表夜间采样间隔未公开 [L]。
  - 呼吸率睡眠中自动写，无 PSG 验证 [L]；腕温 `appleSleepingWristTemperature` 每夜一个绝对值，Series 8+ / Ultra / SE 3，要睡眠专注模式 [H/M]；SpO2 在美国由 iPhone 计算，第三方可读与来源都待实机核 [L]。
  - 负荷：`activeEnergyBurned`、`appleExerciseTime`、`physicalEffort`（METs）[H]；Apple 的 Training Load 不在 HealthKit [H]。
  - iOS 27 可只授权「有限历史」，`earliestAuthorizedSampleDate(for:)` 可检测 [H]。
- **工具链**：Mac 上是 Xcode 26.3 + iOS 26.2 SDK，没有 `heartRateVariabilityRMSSD` 的符号。HealthKit 的标识符是字符串包装，`HKObjectType.quantityType(forIdentifier:)` 对未知标识符返回 nil，所以可以用原始字符串在运行时探测（裁定 R-P7-I12），不必等 Xcode 27。

---

## 1. Global Constraints

阶段 7 计划第 1 节全部沿用（依赖边界、确定性、增量 = 全量、永不改数据、数字只在详情层、健康框架、只在设备端、引擎版本纪律、预注册、常量集中、一个文件一个类型）。本车道新增：

- **WHOOP 用户逐位不变**：凡改引擎、结算、年龄、动作、报告的任务，都写「`nightSource == .whoop` 的档案，全部输出与上一版逐位相同」的测试；回放的 WHOOP 队列除命令行一行外逐字节相同。
- **不混源**：一个档案同一时间只有一个夜间来源；Apple 来源只读 Apple Watch 自己记录的样本（`SourceAllowlist`：`com.apple.health.<UUID>` 且 `productType` 为 `Watch…`），**排除** WHOOP 写进健康的睡眠、心率、呼吸率、SpO2（`com.whoop.iphone`）与第三方 app 的写入；SpO2 的来源规则等实机第 38 项（美版可能记为 iPhone）。
- **不冒充**：Apple 的 SDNN 永远不进 `lnRMSSD`（构念不同）；腕温是绝对值、但与 WHOOP 皮温不同处测得，不共用先验；没有的量就是 nil，不从别的量推。
- **键名是存储契约**：`FeatureKey` 的 rawValue、`ObservationKind` 的既有值不改名；Apple 的 RMSSD 进 `lnRMSSD`，新量用新键。
- **存储不升 schema**：Apple 的夜作为新的 `ObservationKind`（字符串，按 kind 存 JSON）；`DailySettlement` 只加可选字段、`decodeIfPresent`。
- **所有权**：`SettlementCoordinator.swift`、`BackfillService.swift`、`TriggerHub.swift` 在本车道只由 T32 改；`EngineParameters+Device.swift`（新）只由 T33 改；`HealthKitSource` 的读项由 T30、T34 改（T34 只加生殖三类）。

## 2. 命名与版本

| 项 | 值 |
|---|---|
| `NightSource`（VitalsCore，新） | `whoop = "whoop"`、`appleWatch = "appleWatch"` |
| `CycleID` 命名空间 | Apple 夜 `aw-<夜锚点当地日 yyyy-MM-dd>`（与占位行 `missing-`、WHOOP 的 UUID 都不冲突） |
| `ObservationKind` 新 case | `appleNight = "appleNight"`（一夜一条：主睡眠、分期汇总与夜间生理汇总；按内容比较幂等，同 `appleDaily`） |
| `HealthQuantity` 新 case | `heartRateVariabilitySDNN`、`heartRateVariabilityRMSSD`（原始标识符，运行时探测）、`respiratoryRate`、`oxygenSaturation`、`appleSleepingWristTemperature`、`activeEnergyBurned`、`physicalEffort` |
| `HealthCategory` 新 case | `sleepStages`（`sleepAnalysis` 的分期读取，与现有「WHOOP 最近写过睡眠」的探测分开）、T34 的 `contraceptive`、`pregnancy`、`lactation` |
| `UserProfile` 新字段 | `nightSource: NightSource`（缺省 `.whoop`，`decodeIfPresent`；进快照，改了全量重放） |
| `ProfileSettings` 新字段 | `nightSource: NightSource?`（nil = 按 WHOOP 是否连接推断，见 R-P7-I10）；`whoopHardwareChanges` 语义不变 |
| `FeatureRow` 新字段 | `lnSDNN: Double?`（T38 第二部分起生产的 SWC 带读它，只有 SDNN 的表；见 T38「第二部分的实现」）、`daytimeLoad: Double?`（Apple 的 strain 替代量，见 R-P7-I14）、`hrvSampleCount: Int?` |
| `FeatureRowDigest.domain` | 在当时的版本上 +1（T33 合入时定） |
| `ModelEngine.version` | +1（T33；按合入先后，R-P7-37）；T38 若采纳再 +1 |
| `AgeEngine` / `ActionEngine` / `Insights` / `SceneEngine` | T35 各 +1 minor（只动 Apple 来源的口径；WHOOP 逐位不变） |
| 新 degraded key | `apple.nightUnavailable`、`apple.hrvUnavailable`、`apple.limitedHistory`、`apple.channelStructurallyAbsent` |
| `EngineReplayCLI` | 新预设 `apple`（调参种子，Apple 单持成对队列）、`apple-holdout`（留出种子）；新表 AG–AJ（第 6 节）；节号按合入先后分配 |
| `lr-inspect` 新节 | 「Apple 夜间来源」：每夜有无主睡眠、各通道有值夜占比、HRV 样本数分布、有限历史的起点（只列比例） |
| 实机清单 | `docs/field-validation.md` 第 36–42 项 |
| 校准清单 | 第 77 条起 |

## 3. 设计裁定（本车道新增；owner 的 R-P7-I1…I8 见 `docs/progress.md`）

| # | 问题 | 裁定 | 理由 |
|---|---|---|---|
| R-P7-I9 | Apple 来源怎么接进管线 | 合成与 WHOOP 同形的 `CycleRecord` / `SleepRecord` / `RecoveryRecord`，键 `aw-`；周期 = 主睡眠入睡 → 下一次主睡眠入睡（与 WHOOP 周期同义），最新一条开放 | 下游（建行、配主睡眠、白天窗、夜锚点、年龄、报告）零改动；差异集中在组装与参数表，好审好测 |
| R-P7-I10 | 来源怎么选 | 档案设置 `nightSource`；nil 时：WHOOP 已连接 → `.whoop`，否则 `.appleWatch`。换来源在换的那一夜标 `hardwareChanged`（复用 R4-4 的机制：过程噪声放大、检测器与 SWC 带重置、跨源学习重起），并因 `UserProfile` 变了而全量重放 | 双持用户保持现状；换来源等同换设备，基线不跨设备混 |
| R-P7-I11 | 主睡眠与夜 | Apple Watch 的 asleep* 样本（Core / Deep / REM / Unspecified）按间隙 ≤ 90 分并成段；夜锚点日（入睡 − 12 h 的当地日，用样本的 `HKMetadataKeyTimeZone`，缺则设备时区）里最长的段、且睡着 ≥ 3 h 为主睡眠，其余 ≥ 1 h 的段为小睡；没有主睡眠 = 这夜没有（没戴、充电），不出周期，下标由占位行补（R-P7-I2） | 与 WHOOP「没记录的夜不开新周期」同口径；3 h 与 Apple 腕温约 4 h 的门同量级，低于它的夜生理量本来就不稳 |
| R-P7-I12 | HRV | 有 `heartRateVariabilityRMSSD` 样本（运行时用原始标识符探测，Series 12 / Ultra 4）→ 主睡眠区间内样本的中位取 ln 进 `lnRMSSD`；只有 SDNN → `lnRMSSD` 为 nil、`lnSDNN` 记下（先只进实验室变体 T38；Q-I1 按推荐缺省 (a)，T38 过预注册后第二部分让生产的 SWC 带读它——只进坡度，ModelEngine 2.16.0）；`hrvSampleCount` 记样本数 | 不混构念；旧表的坡度要不要靠 SDNN 是产品取舍，先在实验室量 |
| R-P7-I13 | 睡眠 RHR | 主睡眠区间内 Apple Watch 心率的 5 分钟桶均值（`HKStatisticsCollectionQuery`，与白天同一张桶表的做法），取最低 10% 桶的均值（≥ 12 个桶才给值），保留一位小数 | 调研：`restingHeartRate` 不可用；旧表夜间采样稀，「最低 5 分钟」退化成单个样本，最低 10% 的均值更稳；与 WHOOP「睡眠期、慢波加权」同为睡眠构念 |
| R-P7-I14 | strain 替代量 | `daytimeLoad` = 白天窗内 `physicalEffort` 的 MET·分钟（MET ≥ 3 的部分）之和；缺 `physicalEffort` 时用 `activeEnergyBurned`（千卡）；只在 `.appleWatch` 档案上进协变量（协变量本来就按人 z 化，单位无关）、TRAINING 标签与动作 D；β₁ 先验中心同 WHOOP、SD 加倍 | 协变量缺 strain 会让 HRV / RHR 永不进滤波（第 0 节坑 1）；z 化后只要单调就可用，先验放宽让数据说话 |
| R-P7-I15 | 打分态与校准夜 | Apple 夜的 `scoreState`：主睡眠 ≥ 3 h 且睡眠 RHR 有值 → `SCORED`；主睡眠已结束但手表还没同步到起床后的心率 → `PENDING_SCORE`（结算等，14:00 截止同 WHOOP）；否则 `UNSCORABLE`。`userCalibrating` = 该来源（或换来源 / 换表后）的前 4 个打分夜 | 保留 WHOOP 的结算节奏与冷启动计数；「前 4 夜」与实验室的 WHOOP 校准夜同数，T33 可按预注册改 |
| R-P7-I16 | 换手表 | Apple 来源下，主睡眠区间心率样本的 `productType` 变了（如 Watch7,x → Watch8,x）自动在那一夜标 `hardwareChanged` | WHOOP 做不到自动检测（R4-4），Apple 的样本带设备型号，能做就做；不同代的 HRV / 心率算法可能不同 |
| R-P7-I17 | 有限历史授权 | 回填起点 = max(90 天前, `earliestAuthorizedSampleDate`)；有限历史时落 `apple.limitedHistory`，冷启动照常从第一夜数 | iOS 27 的新授权流，基线要能从少量数据起步 |
| R-P7-I18 | 结构性缺失的通道 | 某通道在该来源上从未有值（如 SE 没有腕温、SpO2 读不到）→ 该通道「结构性缺失」：R1 上限与 R3 带内检查按 R-8-8 跳过；**确认层的次要门**若呼吸率与皮温都结构性缺失，由 T33 按预注册在三个候选里选（见 T33） | 缺传感器只关那个通道（R-P7-I6），但不能因此让红色永远出不来或永远被压住 |

## 4. 接口契约（签名以各任务为准，这里是冻结前的草图）

```swift
// VitalsCore
public enum NightSource: String, Sendable, Codable, CaseIterable { case whoop, appleWatch }
public struct AppleNightRecord: Sendable, Equatable, Codable {       // 一夜一条，ObservationKind.appleNight
    public let cycleID: CycleID                                       // aw-yyyy-MM-dd
    public let sleepStart: Date, sleepEnd: Date, timezoneOffset: TimeInterval
    public let asleepTime: TimeInterval, remTime: TimeInterval?, deepTime: TimeInterval?, awakeTime: TimeInterval?
    public let naps: [DateInterval]
    public let sleepRHR: Double?, heartBucketCount: Int
    public let lnRMSSD: Double?, lnSDNN: Double?, hrvSampleCount: Int
    public let respiratoryRate: Double?, wristTemperatureCelsius: Double?, spo2Percentage: Double?
    public let watchProductType: String?                              // 换表检测（R-P7-I16）
    public let lastSampleAt: Date                                     // PENDING 判定（R-P7-I15）
    public let fetchedAt: Date
    public func hasSameMeasurements(as other: AppleNightRecord) -> Bool
}

// HealthKitSource（T30）
extension HealthKitSource {
    public func sleepStageSamples(from: Date, to: Date) async throws -> [SleepStageSample]
    public func appleNight(for session: SleepSession, fetchedAt: Date) async throws -> AppleNightRecord
    public func earliestAuthorizedDate() async -> Date?
    public func daytimeLoad(window: DateInterval) async throws -> Double?
}

// Ingestion（T31：纯函数）
public enum AppleNightAssembler {
    public static func sessions(from samples: [SleepStageSample], calendar: Calendar) -> [SleepSession]
    public static func mainSleeps(_ sessions: [SleepSession]) -> [SleepSession]      // 每个夜锚点日至多一条
    public static func records(nights: [AppleNightRecord], now: Date)
        -> (cycles: [CycleRecord], sleeps: [SleepRecord], recoveries: [CycleID: RecoveryRecord])
}

// Ingestion（T32）
public protocol NightlySource: Sendable {
    var source: NightSource { get }
    func recentNights(now: Date) async throws -> NightlyBatch          // 同形记录 + 是否就绪
    func history(from: Date, to: Date) async throws -> NightlyBatch
}
public struct WhoopNightlySource: NightlySource { /* 包 WhoopReading，行为与现在逐位相同 */ }
public struct AppleNightlySource: NightlySource { /* HealthKitSource + AppleNightAssembler */ }

// ModelEngine（T33）
extension UserProfile { public let nightSource: NightSource }        // 缺省 .whoop
public struct DeviceParameters: Sendable, Equatable { /* 按 NightSource 选：噪声表、先验、SWC 下限、RHR 范围下限、SWS 规则、校准夜、次要门 */ }
```

**唯一来源不变式**：结算、引擎、年龄、报告读的都是同一份（WHOOP 的或合成的）周期 / 睡眠 / 恢复记录；`AppleNightRecord` 只由 `AppleNightAssembler` 翻译，别处不读它的字段。

## 5. 任务索引与依赖

```
立即 ─┬─ T29 实验室 C（Apple 测量层、成对队列、AG–AJ 表）──────────────┐
      └─ T31 夜的组装（纯函数）──┐                                   │
中断车道合入后 ── T30 读项 ──────┴─→ T32 来源协议与结算 ★ ─→ T33 引擎按设备参数 ★ ─┬─→ T35 下游 ─→ T37 复验 ─→ T28 收口
                                                                  └─→ T38 SDNN 变体（按 Q-I1）
T12 合入后 ── T34 生殖健康读取
T32 之后 ── T36 没有结算也画场景
```

| # | 任务 | 包 | 预计测试 |
|---|---|---|---|
| 29 | 回放实验室 C：Apple 设备测量层与成对单持队列（引擎未改） | EngineReplayLab、EngineReplayCLI | 22 |
| 30 | HealthKit 读项：睡眠分期、夜间心率桶、HRV（SDNN / RMSSD 探测）、呼吸率、腕温、SpO2、白天负荷、有限历史 | HealthKitSource、VitalsCore | 24 |
| 31 | 夜的组装：分段、主睡眠、合成同形记录、打分态、换表检测（纯函数） | Ingestion、VitalsCore | 26 |
| 32 | ★ 夜间来源协议、Apple 结算路径、回填、触发、组合根选来源 | Ingestion、AppCore、App | 28 |
| 33 | ★ 引擎按设备参数：strain 替代列、打分与校准、SWS 规则、先验与下限、次要门（预注册） | ModelEngine、EngineReplayLab | 26 |
| 34 | 生殖健康三类读取与女性档案的二次授权（接 T12） | HealthKitSource、VitalsCore、App | 16 |
| 35 | 下游：年龄、动作（C 睡眠需求替代、D 负荷）、报告与序列的来源标注、实验、场景 | AgeEngine、ActionEngine、Insights、Experiment、SceneEngine、AppCore | 24 |
| 36 | 没有结算时也画场景（位置与姿态只靠 Apple 白天数据） | AppCore、SceneEngine | 12 |
| 37 | 在 Apple 队列上复验 T11、T12、T16、T21 的选定值（按性别） | EngineReplayLab、docs | 8 |
| 38 | 旧表 SDNN 变体（实验室；按 Q-I1 决定是否进生产） | ModelEngine、EngineReplayLab | 12 |
| | **合计** | | **约 198** |

## 6. 回放实验室：Apple 单持队列与预注册

### 6.1 测量层（T29）

- **成对设计**：`DataVariant.appleWatch`——同一个合成人、同一段生活（`LifePlanner`、`PhysiologyModel` 的潜在生理不变），换成 Apple 的读数与缺失。WHOOP 队列的取数一处不改（R-P7-43：新成分只从新随机流取，16 号起追加）。
- **读数模型**（参数全部进 `AppleMeasurementParameters`，带出处与 [H]/[M]/[L]）：睡眠 RHR = 潜在睡眠 RHR + 设备偏移（人内常数，N(0, 1.5)）+ 噪声（旧表 SD 1.5、Series 12 SD 1.0），不取整；ln RMSSD（Series 12）= 潜在 + 噪声 SD 0.12（假设，介于 WHOOP 与 SDNN 之间，敏感性 0.08 / 0.18 两档）；ln SDNN = 0.9 × 潜在 ln RMSSD + 0.3 + 噪声 SD 0.30、每夜 1–6 个样本（MAPE 约 29% 对应的量级）；呼吸率 SD 0.8 rpm；腕温绝对值、人内偏移、SD 0.25 °C，前 5 夜无值；SpO2 SD 1.5 点，50% 的人结构性缺失（美版不确定）。
- **缺失模型**：每人夜里戴表率 ~ Beta（均值 0.80，范围约 0.5–0.97，充电习惯）；机型分布（Series 12 / Ultra 4：30%，Series 8–11 / Ultra 2–3：55%，SE：15%，决定 RMSSD 与腕温有无）；HRV 样本数按机型。
- **记录组装**：Apple 版 `RecordAssembler`，产出与 T31 同形的记录（直接调生产的 `AppleNightAssembler.records`，保证实验室与生产同一翻译）。

### 6.2 新表

| 表 | 内容 | 建于 | 用于 |
|---|---|---|---|
| AG | Apple 单持 vs WHOOP（成对）：红色事件 / 激活人年、感染检出、无意义推送、长期层、行为层；**按性别 × 机型分行** | T29（现行 = 引擎未改） | T33、T37 |
| AH | 坡度档：有档日占比、翻档 / 激活人年、Care 进入延迟；按机型（RMSSD / 只有 SDNN） | T29 | T33、T38 |
| AI | 覆盖：每夜有主睡眠、各通道有值、HRV 样本数；冷启动完成的中位夜数 | T29 | T31、T33 |
| AJ | 次要门三候选与 strain 替代的消融 | T33 | T33 |

### 6.3 预注册（T33 与 T38 共用；沿用阶段 7 计划第 6.2 节）

- 调参种子 = `apple`（20260923–25），留出 = `apple-holdout`（20260926–28），人群构成同 `full`、设备与缺失按 6.1。
- **硬预算（按性别各自满足，R-P7-I5）**：红色事件 ≤ 3.00 / 激活人年；无意义推送 ≤ 6.0 / 人年；长期层 ≤ 2 / 激活人年；行为层 ≤ 4。留出容差同阶段 7（红 ≤ 3.15、推送不放宽）。
- **目标**：Apple 队列的感染检出最大；报告与 WHOOP 队列同一成对用户的差。
- **WHOOP 队列**：逐字节不变（除命令行一行），否则停下查。
- 候选网格、平局规则与具体取值在各任务开工时**先单独提交**（像 T16 的 R-P7-H1…H6），再跑。

## 7. 任务

### Task 29：回放实验室 C——Apple 设备测量层与成对单持队列（引擎未改）

**目标**：在改任何生产代码之前，量出「现行引擎 + Apple 数据」会怎样（预计：HRV / RHR 不进滤波、红色被次要门压住），作为 T33 的现行基线。

**Files**：`Sources/EngineReplayLab/`：`AppleMeasurementParameters.swift`、`AppleReadingModel.swift`、`AppleWearModel.swift`、`AppleRecordAssembler.swift`（新）、`ReplaySeed.swift`（追加流）、`ReplayScenario.swift`（`DataVariant.appleWatch`）、`ReplayConfiguration.swift`（`apple`、`apple-holdout`）、`ReplayReport+LaneI.swift`（AG–AI）、`UserOutcome.swift`（机型维度）；`Sources/EngineReplayCLI/main.swift`；测试 `Tests/EngineReplayLabTests/AppleCohortTests.swift`。

**规则**：6.1；T31 合入前，`AppleRecordAssembler` 暂以本任务内的最小翻译实现，T31 合入后改为调 `AppleNightAssembler.records` 并加对拍测试。

**测试清单**（约 22）：`WHOOP 队列逐字节不变（rf3 --null-only 与 full --null-only）`、`新流只追加：旧流取数次数不变`、`成对：同一用户两种设备的潜在生理逐夜相同`、`机型决定 RMSSD / 腕温有无`、`戴表率分布`、`SDNN 每夜样本数按机型`、`睡眠 RHR 不取整`、`腕温前 5 夜无值`、`SpO2 结构性缺失比例`、`AG 表按性别 × 机型分行`、`apple 与 apple-holdout 只差种子`、`确定性：两次运行逐字节相同`，其余为各读数模型的分布检查。

**回放**：`--preset apple`、`--preset apple-holdout` 各一次（macOS），写「现行」节。预期并记录：Apple 队列 HRV / RHR 入滤波的夜 ≈ 0、红色被次要门压住的比例。

**提交信息**：`test(replay-lab): 阶段 7 车道 I 实验室 C——Apple 设备测量层、成对单持队列与机型 × 性别分表（引擎未改）`

### Task 30：HealthKit 读项

**Files**：`Sources/HealthKitSource/`：`HealthQuantity.swift`、`HealthCategory.swift`、`HealthReadItem.swift`、`HealthReadItem+HealthKit.swift`、`HealthKitQuerying.swift`（分期读取、区间内心率桶、RMSSD 原始标识符探测、`earliestAuthorizedSampleDate`）、`SourceAllowlist.swift`（新量的来源规则：Watch-only；SpO2 暂 Watch-only，实机第 38 项定）、`BackgroundDeliveryPlan.swift`（`sleepAnalysis` 的 Apple Watch 来源也触发）、`SleepStageSample.swift`（新）；`App/Info.plist` 与 `App/InfoPlist.xcstrings`（用途说明加睡眠与夜间生理一句，双语）。

**规则**：只读 Apple Watch 来源；WHOOP 写入的睡眠 / 心率 / 呼吸率 / SpO2 一律排除（测试钉住）；`heartRateVariabilityRMSSD` 用原始标识符 `HKQuantityTypeIdentifierHeartRateVariabilityRMSSD`，`quantityType(forIdentifier:)` 为 nil 时当作「本系统没有」、不请求授权（实机第 36 项核标识符字符串）；新读项只在 `nightSource == .appleWatch` 时请求（`HealthReadAudience` 加 `.appleNightSource`）。

**测试清单**（约 24）：来源过滤（WHOOP 写入的睡眠不进分期）、RMSSD 探测为 nil 时不请求也不报错、区间心率桶只在睡眠区间内、腕温单位 °C、SpO2 百分比换算、有限历史起点、授权清单按来源与性别、用途说明覆盖新读项（`HealthReadRegistryTests`）。

**提交信息**：`feat(healthkit): Apple 夜间来源的读项——睡眠分期、睡眠区间心率桶、HRV（SDNN、RMSSD 运行时探测）、呼吸率、腕温、SpO2、白天负荷、有限历史起点（只读 Apple Watch，排除 WHOOP 写入）`

### Task 31：夜的组装（纯函数）

**Files**（实现时调整：分段与生理汇总是纯函数，放 VitalsCore，T30 的 `HealthKitSource` 要复用、而它不能依赖 Ingestion）：`Sources/VitalsCore/`：`NightSource.swift`、`SleepStageSample.swift`、`SleepSession.swift`、`NightSessions.swift`、`SleepSessionBuilder.swift`（分段、主睡眠、小睡归属、夜锚点日）、`AppleNightPhysiology.swift`（睡眠 RHR、HRV、呼吸率、SpO2、腕温的汇总）、`AppleNightRecord.swift`；`Sources/Ingestion/`：`AppleNightAssembler.swift`、`AssembledNights.swift`、`AppleNightScoring.swift`；`Sources/Storage/`：`RawObservation.swift`（`appleNight`）、`VitalsStore.swift`（`ingest(appleNight:)`、`appleNights(from:to:)`，内容比较幂等）、`VitalsStore+Purge.swift`（`appleNight` 不随 WHOOP 删除，随「删除全部数据」删除）；测试 `Tests/IngestionTests/AppleNightAssemblerTests.swift`。

**规则**：R-P7-I9、I11、I13、I15、I16；周期 `start` = 主睡眠入睡、`end` = 下一个主睡眠入睡、最新一条开放；`CycleRecord.strain` 恒 nil（负荷走 `FeatureRow.daytimeLoad`）；`SleepRecord.sleepNeeded` 恒 nil；`RecoveryRecord.hrvRMSSD` = exp(lnRMSSD) 或 nil。

**测试清单**（约 26）：`间隙 ≤ 90 分并段、> 90 分分开`、`夜锚点日取最长段、< 3 h 不算主睡眠`、`小睡 ≥ 1 h`、`跨时区按样本时区`、`没戴的夜不出周期（占位行补下标）`、`周期首尾相接、最新开放`、`ID 在样本晚到后不变（增量 = 全量）`、`PENDING → SCORED 的转换`、`前 4 个打分夜校准`、`换表那一夜标 hardwareChanged`、`WHOOP 队列用不到本类型（逐位不变）`、`AppleNightRecord 编码往返与内容幂等`。

**提交信息**：`feat(ingestion): Apple 夜的组装——睡眠分段与主睡眠、合成 WHOOP 同形的周期 / 睡眠 / 恢复记录（aw- 命名空间）、打分态与校准夜、换表自动标记（裁定 R-P7-I9、I11、I13、I15、I16）`

### Task 32：★ 夜间来源协议、Apple 结算路径、回填、触发、组合根

**目标**：`.appleWatch` 档案从安装第一天起能结算、回填、落 `appleDaily`、跑引擎；`.whoop` 档案逐位不变。

**Files**：`Sources/Ingestion/`：`NightlySource.swift`、`WhoopNightlySource.swift`、`AppleNightlySource.swift`、`SettlementCoordinator.swift`（`whoop.recentCycles()` 换成 `nightly.recentNights()`；WHOOP 专有的节流、预算、补齐、重新授权只在 `.whoop` 下）、`BackfillService.swift` / `BackfillPlanner.swift`（`.whoop` 阶段按来源：Apple 历史是本机的，无分页无限流，起点按 R-P7-I17）、`EngineService.swift`（`loadInputs` 读当前来源的记录）、`CrossSourceRHRCheck` 调用处（`.appleWatch` 不跑，状态为「不适用」）、`DataQualityAssessor.swift`（「有打分的恢复」→「当夜生理在」）；`Sources/AppCore/TriggerHub.swift`（观察者触发按来源）、`WhoopConnectionState` 相关文字端口；`App/AppEnvironment.swift`（按 `ProfileSettings.nightSource` 与 R-P7-I10 构造来源）。

**规则**：就绪 = 主睡眠结束且手表已同步到起床后的心率（`lastSampleAt > sleepEnd`）；14:00 截止出临时结算（同 WHOOP）；已结算的夜内容变了（样本晚到）→ `.corrected`（同 WHOOP 的 `updatedAt` 比较，改用内容比较）。

**测试清单**（约 28）：`WHOOP 档案：结算、回填、触发逐位不变`（现有测试全绿 + 对拍）、`Apple 档案：第一天就能结算`、`没戴的夜：不结算、场景照旧（T36）`、`样本晚到 → corrected 且重放`、`14:00 临时结算`、`回填起点 = max(90 天, 有限历史)`、`换来源 → 那一夜 hardwareChanged、全量重放一次`、`跨源检查在 Apple 档案上不跑`、`观察者只在 Apple Watch 的睡眠写入时触发`、`删除全部数据清掉 appleNight`。

**风险名单审查**：WHOOP 逐位不变的证据、Apple 就绪判定会不会永远 PENDING、增量 = 全量。

**提交信息**：`feat(ingestion): 夜间来源协议——Apple 单持的结算、回填与触发，WHOOP 路径逐位不变（裁定 R-P7-I10、I15、I17）`

### Task 33：★ 引擎按设备参数（预注册）

**目标**：第 0 节的两个坑与 WHOOP 常量按 `UserProfile.nightSource` 选参数；`.whoop` 逐位不变。

**Files**：`Sources/ModelEngine/`：`UserProfile.swift`（`nightSource`）、`EngineParameters+Device.swift`（新）、`DeviceParameters.swift`（新）、`CovariateBuilder.swift`（Apple 用 `daytimeLoad` 列）、`FeatureRow.swift`（新字段、`hrvNoiseMultiplier` 按设备）、`FeatureModelSpecs.swift`（先验按设备）、`SWCBand.swift` / `EngineParameters+SustainedBand.swift`（下限按设备）、`EngineRunner.swift`（次要门按设备，只在 `// MARK:` 长期与确认区块外加一个查表）、`ModelEngine.swift`（升版）；`Sources/EngineReplayLab/`（变体行）。

**预注册的维度**（取值在开工时先提交）：
1. 次要门（呼吸率与皮温都结构性缺失时）：(a) 照旧要求（红色基本出不来）、(b) 改用 SpO2 z ≤ −2 或睡眠 RHR 连续 2 夜 z ≥ 2、(c) 不要求次要门但 CUSUM 阈值加严一档。
2. SWC 带下限（Apple RMSSD）：{0.06, 0.08, 0.10}。
3. 睡眠 RHR 个人范围下限：{0.5, 1.0} bpm。
4. HRV 噪声倍数：SWS 规则关、按 `hrvSampleCount` < 3 ×2。
5. 校准夜数：{4, 7}。
- 约束：6.3 的硬预算按性别各自满足；WHOOP 队列逐字节不变。目标：Apple 队列感染检出最大。平局取离 WHOOP 现值最近的点。

**预注册（2026-09-26 提交；在任何 T33 变体回放之前。第 23.1 节「现行」已看过，下面的规则不依赖它以外的结果）**：

T33 拆成两步，各自升一次 ModelEngine，先后合入。

- **T33a（结构，不调参）**——修第 0 节坑 1，不是选参：
  1. `UserProfile.nightSource`（VitalsCore 的 `NightSource`，缺省 `.whoop`；编码时 `.whoop` 不写键，旧快照与 WHOOP 档案的 JSON 逐字节不变）。
  2. Apple 档案的回归块两列：z(TST_t)、bedtimeShift_t（β 先验与 WHOOP 的第 2、3 列相同）。理由：strain 列在 Apple 上**结构性**缺失，
     若沿用 Task 14 的边缘化，缺列 β 从不被观测、却每天被 `regressionDiscount` 折扣放大方差，观测方差随之无界增长，HRV / RHR 实质上被静音；
     删列是唯一不引入新假设的做法。负荷列回来由 T33b 决定。
  3. Apple 档案关掉「慢波 < 30 分钟 HRV 噪声 ×4」（规格 5.6 的依据是 WHOOP 在慢波期测 HRV；Apple 的 RMSSD / 深睡分期没有这层关系，
     保留只会让大多数 Apple 夜的 HRV 被随机降权）。校准夜 ×4 照旧。
  4. 其余（校准夜 4、次要门、SWC 与 RHR 下限、CUSUM 阈值）全部沿用 WHOOP 现值。
  - **验收**（`apple` 调参种子，全部满足才合入）：(i) WHOOP 口径的所有表逐字节不变（运行信息的引擎版本行除外）；
    (ii) Apple 口径协变量已建立的天 ≥ 90%、睡眠 RHR 入滤波的天 ≥ 70%、Series 12 组 ln rMSSD 入滤波的天 ≥ 70%；
    (iii) 硬预算按性别：红色 ≤ 3.00、无意义推送 ≤ 6.0、长期层 ≤ 2 / 激活人年——**若同一性别的 WHOOP 口径（同一引擎）已经超了某项预算，
    该项对 Apple 的约束改为「不高于同性别 WHOOP 值」**（裁定 R-P7-I20：T33 不比现行生产更严，WHOOP 的超额另记，交 T37 与 T11 复验）；
    (iv) `apple-holdout` 同样满足 (i)–(iii)，红色容差 3.15（第 6.3 节）。
  - 不满足 (iii) 或 (iv)：不合入，转下面的应急网格（先提交结果前不改网格）。
  - **修订 R-P7-I21（2026-09-26，看过调参种子第 24.1 节之后、跑留出种子之前；如实记为事后修订）**：调参种子上 (i)、(iii) 全过，(ii) 的
    「Series 12 组 ln rMSSD 入滤波的天」69% < 70%（协变量 96%、睡眠 RHR 71% 过）。原 (ii) 的分母是引擎运行的**全部**天（含没戴表的占位行），
    而第 23.AI 表已给出 Series 12 戴表的夜只有 77%——70% 的门槛几乎等于要求九成以上的戴表夜都入滤波，定得不对。修订：加 (ii′)「入滤波的夜 ÷
    戴表的夜 ≥ 85%」（睡眠 RHR 全体、ln rMSSD Series 12 组），(ii) 或 (ii′) 过即算这一条过；原 (ii) 照样出、照样判、不删。只动这条健全性检查，
    预算 (iii)、留出 (iv)、目标与应急网格一字不改。
- **应急网格（只在 T33a 不过 (iii) / (iv) 时跑）**：Apple 档案的 CUSUM 阈值倍数 ∈ {1.0, 1.1, 1.2} × 校准夜 ∈ {4, 7}，共 6 点。
  约束同 (iii)；目标 = Apple 感染检出最大；平局（检出差 < 1 个百分点）取离 WHOOP 现值最近的点（先比倍数、再比校准夜）；留出种子确认，不过则不采纳、
  报告写明并停下等 owner。
- **T33b（负荷列，消融）**：`daytimeLoad`（R-P7-I14：MET ≥ 3 的 MET·分钟，缺则活动能量）从 HealthKit 读到 `AppleDailyRecord` → `FeatureRow`，
  Apple 档案的回归块回到三列（β₁ 先验中心同 WHOOP、SD 加倍）。实验室的 Apple 负荷 = 潜在 strain 的单调变换 + 噪声（新随机流 18，参数 [L]）。
  AJ 表对照 L0（T33a 的两列）与 L1（三列）。**采纳 L1 的条件**：调参与留出上 Apple 感染检出都不低于 L0、且 (iii) 满足；否则保留 L0，
  负荷只进 TRAINING 标签与动作 D（T35）。因为实验室的负荷与 HRV 的关系是假设出来的，L1 即使采纳也列入实机清单复核。
- **T33b 的实现草图（2026-09-26 定，开工前可改）**：不给 `FeatureRow` 加字段——`AppleDailyRecord` 加补充字段 `daytimeLoad`（先用
  `activeEnergyBurned` 在白天窗里的总和，千卡；`physicalEffort` 的 MET·分钟要样本时长，查询层现在只给样本值与时刻，另起一步），
  `FeatureRowBuilder` 对 `aw-` 周期把它填进行的 `strain` 槽（WHOOP 周期不动）。于是协变量（按人 z 化，单位无关）、TRAINING 标签（个人 P90）
  与动作 D 的 P90 都自动拿到 Apple 的负荷，引擎只需把 Apple 的回归块改回三列、β₁ 先验 SD 加倍（ModelEngine +1）。风险：凡是把 strain
  当 WHOOP 读数显示的地方（报告、导出、诊断）要对 `aw-` 周期改标「活动能量」或不显示，开工时先 grep `strain` 的显示点。实验室：Apple 口径的
  白天负荷 = 潜在 strain 的单调变换 + 噪声（新随机流 18，参数 [L]），AJ 表加 L0 / L1 两行。
  **开工前必须先解决的坑（2026-09-26 记）**：三列布局下，负荷列的 60 日窗凑不满 14 个值（用户没授权活动能量、手表白天不戴）时协变量整条
  建立不起来——又回到坑 1（HRV / RHR 不进主滤波）；改成「缺列边缘化」则缺列 β 被折扣无界放大（T33a 删列的理由）。可选：(a) 档案加
  「有无负荷」位、按它选两列 / 三列（有了负荷就换布局 = 全量重放一次）；(b) 回归块对从未观测的列不折扣（DLM 改动，要指纹证据 WHOOP 不变）。
  另：第 24 节表明负荷列只影响主滤波（长期层、SWC），不影响急性检出，所以 T33b 的收益有限，排在 T33c 的检出改动之后。
- **T33b 执行口径（2026-10-02 云端提交，裁定 R-P7-I24；先于任何 T33b 的回放，取代上面的草图里与之不同的地方）**：
  1. **负荷的来源**：`AppleDailyRecord.daytimeLoad` = 白天窗内 Apple Watch 来源 `activeEnergyBurned` 的总和（千卡；补充字段，读不到、没有手表来源为 nil）；
     回填的补充字段重读升到版本 3，`engineFieldsMatch` 收它（变了照记待重放）。
  2. **进行**：`FeatureRowBuilder` 对 Apple 夜间来源的周期（`aw-`）把它填进行的 `strain` 槽（与步数同一条「窗只含一个白天」的规则），WHOOP 周期不动——
     TRAINING 标签（个人 P90）、动作 D 的 P90 与协变量都拿到 Apple 的负荷（都是按人的相对量，单位无关）。凡把 strain 当 WHOOP 读数显示或导出的地方，
     对 `aw-` 周期不显示或改标「活动能量」（实现时 grep `strain` 的显示点）。
  3. **坑的解法**（草图里 (b) 的无状态版本，不加档案位、不在有无负荷之间换布局）：Apple 档案的回归块三列 [z(负荷_{t−1}), z(TST_t), bedtimeShift_t]，
     整条建立与否只看后两列（同 T33a）；负荷列的 60 日窗没建立（< 14 个值或样本 SD 为 0）的夜，该列取 0 且算已知（不边缘化），该列 β 当夜不折扣
    （折扣因子 1）——它对当夜观测没有贡献、β 停在先验不长；建立之后当夜缺 → 照 Task 14 边缘化（均值 0、方差 1），照常折扣。β₁ 先验中心同 WHOOP、SD 加倍。
     没有负荷数据的 Apple 用户与两列等价（多出的那一格恒为 0）。这条规则只在 Apple 档案走，WHOOP 逐位不变。
  4. **实验室**：Apple 口径的白天负荷 = 100 × exp(0.15 × 当天观测的 strain) × LogNormal(0, 0.25)（千卡；新随机流 19，参数 [L] 是假设、不调）；
     那一天手表白天没戴（`hasHeartRate` 为假）时为 nil。WHOOP 口径不变。
  5. **变体与判定**（预设 `apple-load` / `apple-load-holdout`，与 `apple` 同种子、同规模，Apple 与 WHOOP 各一份空跑与急性注入；写第 36 节 AJ2 表）：
     L∅ = 现行（Apple 不用负荷）；L0 = 负荷只进 `strain` 槽（TRAINING 标签、动作 D），回归块两列；L1 = L0 + 三列。
     - **采纳 L1** ⇔ 调参与留出两组种子上 Apple 感染检出 L1 ≥ L0（簇数不少），且 L1 的 (iii) 按性别硬预算满足（同 T33a，R-P7-I20）；
     - 否则**采纳 L0** ⇔ 两组种子上 L0 的 (iii) 满足，且 Apple 感染检出 L0 ≥ L∅ − 1 个百分点；
     - 否则 **L∅**（负荷只落库，不进行）。
     WHOOP 口径各数三行相同（健全性检查）。不选参、没有平局。L1 或 L0 采纳也列入实机清单复核（实验室里负荷与 HRV 的关系是假设出来的）。
- 维度 2（SWC 带下限）、维度 3（睡眠 RHR 范围下限）不影响感染检出（目标量），按本条平局规则直接取 WHOOP 现值，不跑；
  维度 1 的次要门只在呼吸率与皮温**都**结构性缺失时才有意义，第 23.AI 表里所有机型都有呼吸率，不跑，留作 T37 复验时再看。
- **T33d（Apple 档案的次要门；预注册 2026-09-26，依据第 25 节，在任何 T33d 回放之前提交）**：第 25 节把 Apple 与 WHOOP 的检出差距逐项拆开，
  最大、而且几乎不花误报的一样是呼吸率噪声（+61 簇、红色 +0.06），作用在确认层的次要门上。上一条「维度 1 只在都结构性缺失时才有意义」因此修正：
  门对 Apple 有意义的原因是呼吸率噪声冲淡了感染的上升，不是缺通道。
  - **只动** Apple 档案的门里**呼吸率那一条**；皮温一条、窗 3 夜、热夜皮温不算、CUSUM 本身、R2 候选的次要通道都不动；WHOOP 档案逐字节不变。
  - **网格**（6 点，用 `CUSUMVariant` 在同一份逐日轨迹上离线重算，`current` 与引擎逐位一致）：呼吸率门的统计量 ∈ {单夜 z（现行）、
    近 2 夜合并 z = (z_t + z_{t−1}) / √2（前一夜没有呼吸率 z 时退回单夜 z）} × 门阈 ∈ {2.0, 1.75, 1.5}。(单夜, 2.0) = T33a 现行。
    合并时除以 √2：两夜独立时空跑里合并 z 仍是单位方差，门被随机打开的机会与同一门阈的单夜 z 可比；持续两夜、每夜 δ 的上升合并后是 √2·δ。
  - **目标**：Apple 口径的感染簇检出（调参种子 `apple`）最大。
  - **约束**（全部满足才算可行点）：(a) 按性别的硬预算，规则同 T33a 的 (iii)（R-P7-I20）；(b) **精度护栏**：急性注入场景里 Apple 口径的红色事件
    落在感染簇窗内（簇首夜到末夜 + 2 夜）的比例，不低于同一次运行里的现行点 (单夜, 2.0)；(c) WHOOP 口径逐字节不变。
  - **平局**：检出差 < 1 个百分点时取离现行最近的点——先比门阈离 2.0 的距离，再比统计量（单夜优先）。
  - **留出**：`apple-holdout` 上采纳点满足 (a)（红色容差 3.15）与 (b)，且检出不低于现行点；不过则不采纳，报告写明并停下等 owner。
  - **采纳且不是现行点**：ModelEngine +1（`EngineParameters` 按 `nightSource` 取门的统计量与门阈），生产与采纳变体逐夜对拍；呼吸率噪声 0.8 rpm
    是 [L] 假设，采纳值进实机清单复核。
  - **报告加两个产品指标**（新表 AL，所有网格点与 WHOOP 口径各一行；只报告，不参与选点）：**提醒精度**（即 (b) 的比例）与**检出延迟**
    （检出的感染簇从簇首夜到第一个红夜的夜数，中位与四分位）。
  - **不在这次网格里**：让确认规则容忍缺夜（第 25 节结论 3：检出与误报一起涨）；睡眠 RHR 的平滑（结论 4，R2 已要求连续 2 夜）。

**测试清单**（约 26）：`WHOOP 档案全部输出逐位不变`、`Apple 档案：daytimeLoad 让协变量建立、HRV / RHR 进滤波`、`结构性缺失通道按 R-8-8 跳过`、`次要门按设备`、`下限按设备`、`nightSource 变 → 全量重放`、`增量 = 全量`、`AJ 表各候选一行、生产 = 采纳变体逐夜对拍`。

**风险名单审查**：预注册逐字执行、留出过预算、按性别过预算、WHOOP 逐字节不变。

**提交信息**：`feat(engine): 按夜间设备选参数——Apple 单持的负荷协变量、打分与校准、HRV 噪声、SWC 与 RHR 范围下限、次要门（ModelEngine +1，裁定 R-P7-I14、I18，预注册 AJ 表）`

### Task 34：生殖健康三类读取（接 T12）

**目标**：R-P7-I4——按 `HealthReadItem.swift:12-21` 的四步：三个 `HealthReadItem`（受众 `.femaleProfile`）、`VitalsCore.ReproductiveStatusInterval`（避孕 7 类 + 妊娠 + 哺乳，`end: Date?`）、`HealthKitSource.reproductiveStatus(from:to:)`（不过来源白名单）、组合根在读到女性档案后前台二次授权（`appBecameActive` 之后，不在后台）；`AppEnvironment.anchorProvider` 读它（回看 400 天，T12 已改则沿用）交给 T12 的 `CycleModel.gates`。

**规则**：只在本机、**不落库**（只进引擎快照的锚点）、不进导出（含教练受众，统一阶段 7 计划第 905 与 1944 行的措辞冲突）、不进诊断；读失败复用快照里的上一份；iOS 27 新增的 `menopausalState` 不在本任务（记为推迟项）。

**测试清单**（约 16）：`男性与性别未设档案不请求`、`女性档案二次授权只请求多出来的三项`、`区间解析（开放区间、重叠）`、`不落库：存储里找不到`、`导出与诊断里没有`、`读失败复用快照`、`T12 门控收到区间（妊娠 → suppressed）`、`用途说明覆盖`（`HealthReadRegistryTests` 的受众断言随之改）。

**提交信息**：`feat(healthkit): 读生殖健康三类（避孕、妊娠、哺乳）——只在本机、不落库、不进导出与诊断，女性档案前台二次授权，接 T12 门控（撤回 R-P7-G1 的推迟，裁定 R-P7-I4）`

**实现时定下的口径（2026-09-26，云端）**：
- **只在月经锚定规则下申请与读取**（`App/ReproductiveStatusWiring.isActive` = `MenstrualTuning.production.phaseRule == .anchoredCycle`）。旧规则（T12 未采纳时的生产）只用 `legacyAnchor`，
  用不到区间；读了反而让 `EngineService` 的检查点核对（旧规则要求快照里的模型与新模型相等，快照的旧锚点解读为 `.unavailable`）永远对不上。所以生产仍 `.legacy` 时不弹二次授权、
  不读，引擎输出逐位不变；T12 采纳（改 `MenstrualTuning.production`）的同一次改动里自动生效。
- **请求过才算读到**：`HealthAuthorizing.additionsRequested(sex: .female)`（`statusForAuthorizationRequest` 只看这三类）为真 → `.available(区间)`，否则 `.unavailable`。
  被拒读出来是空的，与「没记过」一样按自然周期（R-P7-I4 接受）。
- **进行中的区间**：结束不早于读取时刻、或零长的样本算进行中（`end == nil`）；这是按文档推断的，真机核对见 `docs/field-validation.md` 第 20 节。
- **导出与诊断**：降级 `menstrual.gatedByStatus` 的 reason 不再写门控种类（降级落事件表，事件表随导出走）；诊断报告不数这条降级（`DiagnosticsCollector.privateDegradationKeys`，
  `degraded` 的计数一并扣掉）。报告里的数据说明只有「周期建模暂停」（不写种类），随报告事件导出——这一条没有改。

### Task 35：下游

- **AgeEngine**：睡眠 RHR 参照（60 / 64 bpm，WHOOP 睡眠构念）对 Apple 睡眠 RHR 沿用（同为睡眠构念，R-P7-I13），`dataNotes` 标来源；SRI 用合成的 `SleepRecord`（覆盖规则不变）；21 个打分夜的门按 R-P7-I15。
- **ActionEngine**：C（睡眠债）的 `sleepNeeded` 在 Apple 下用个人近 28 夜 TST 中位（≥ 14 夜，否则不评估）；D 的 strain P90 改读 `daytimeLoad`；采纳的心率区间回退照旧（Apple 本来就有）。
- **Insights**：`MetricStyleCatalog` 的来源标注按设备（「Apple Watch」/「WHOOP」）；睡眠时长带 = 个人 TST 中位 ± 0.5 h（Apple 下）；HRV 质量规则按 `hrvSampleCount`；`HazeReason` 文案不点名 WHOOP（双语、过禁用表）。
- **Experiment**：饮酒调节项的 WHOOP 日志在 Apple 下为空（按缺失）；远端结局随 T33 恢复。
- **SceneEngine**：起床时刻读合成主睡眠；「WHOOP 睡眠 RHR + 8」的回退改为「睡眠 RHR + 8」（来源无关）。
- 各包 +1 minor；每包一条「WHOOP 逐位不变」。约 24 条测试。

### Task 36：没有结算也画场景

`SceneService.loadContext` 在没有结算时不抛，而是用 Apple 白天数据画位置与姿态、坡度与天空取线稿态（`SketchFlags` 现有语义）；两种来源都受益（WHOOP 未连接、新装第一天、审核员）。约 12 条测试（含「有结算时逐位不变」）。

### Task 37：在 Apple 队列上复验

T11（急性刻度）、T12（周期处理）、T16（持续带 m、n）、T21（「有点不对劲」阈值）的**已采纳值**在 `apple` / `apple-holdout` 上各跑一次，按 6.3 的硬预算（按性别）判定：过 → 两种来源共用；不过 → 在 T33 的 `DeviceParameters` 里给 Apple 另设，按该任务原预注册的网格在 Apple 队列上重选（新预注册，先提交）。结果写一节。

**T37 第一部分：T11（2026-09-26 提交，先于任何 T37 回放）**：T11 的采纳值（A3 的 4-01，ModelEngine 2.15.0）改的是急性层，对 Apple 档案同样生效。在 `apple-t37`（调参种子）与 `apple-t37-holdout`（留出种子）上各跑一次，写第 27 节（AG–AJ 加 AL）。**判定只看 AJ 的 (iii)**：按性别的硬预算——红色 ≤ 3.00（留出 ≤ 3.15）、无意义推送 ≤ 6.0、长期层 ≤ 2 / 激活人年，同性别 WHOOP（同一引擎）已超的那一项改为「不高于同性别 WHOOP」（R-P7-I20）。两组种子都过 → 两种来源共用 T11 的值；任何一项不过 → 按本任务原文在 Apple 队列上按 T11 原预注册的网格重选（新预注册，先提交）。(ii) 只作健全性检查、不作判定；AL 的提醒精度与检出延迟只报告（R-P7-I22）。另作对照（不判）：第 24 节（T33a，T11 之前）同一批人的 Apple 数字。

**T37 第二部分：T16、T21 与第一部分之后的采纳（2026-10-02 云端提交，裁定 R-P7-I23；先于任何 T37 第二部分的回放）**：第一部分之后进了生产的有
T38（f 0.20 · g 1，本来只对只有 SDNN 的表）、T21 第二次口径（θ 2.75 · 任意通道 · 门不算，Insights 1.1.0）、T15₀（时钟拨动 + 身体不适，ModelEngine 2.17.0）、
T18（两个心肺通道进长期层与周报，2.18.0）；T16 的持续带 (m, n) 在第一部分时已在生产，整套预算随引擎一起复验过，但它自己的约束 (i)–(iii) 没在 Apple 轨迹上看过；
T12 没采纳，不复验。新预设 `apple-t37b` / `apple-t37b-holdout`：与 `apple` 同种子、同规模，场景 = WHOOP 与 Apple 口径各一份空跑、急性注入、ln rMSSD −0.12 × 8 周
（T16 约束 (i)(ii) 用的那个注入），在当前生产引擎上各跑一次，写第 35 节（`replay-results-p7-37b` / `-holdout`）。三项判定，**两组种子都过才算过**：
- **(a) 预算**：第一部分 AJ 表的 (iii)，同一预算、同一规则（按性别：红色 ≤ 3.00（留出 ≤ 3.15）、无意义推送 ≤ 6.0、长期层 ≤ 2 / 激活人年；R-P7-I20）。
  长期层此时含两个心肺通道，推送里的周报数含它们的发现。不过 → 先在同一批人上分别关掉 T15₀ 的标签、T18 的两键重算定位是哪一个（诊断，不选格），
  再按该任务的原预注册在 Apple 队列上重选（新预注册、先提交）。
- **(b) T16**：生产的 (m, n) 在 Apple 轨迹上对 Apple 自己的 (0, 1) 满足 T16 的 (i)–(iii)——−0.12 爬坡期 Care 占比 − 成对空跑同窗 Care 占比 ≥ (0, 1) 的这个差 − 1 个百分点；
  首次进入 Care 的延迟中位 ≤ (0, 1) + 3 天；空跑 Care → Go 次数 ≤ (0, 1)——且翻档次数 / 激活人年低于 (0, 1)：即 T16 留出确认的同一条
 （`TierPolicyPreregistration.confirms`），计数口径同第 22 节。不过 → 在 T33 的 `DeviceParameters` 里给 Apple 另设，按 T16 的十二格在 Apple 队列上重选（新预注册）。
- **(c) T21**：生产设置在 Apple 空跑上 possible ≤ 12 / 确认层激活人年（留出 ≤ 13），likely 与红事件期逐日一致（不一致的天 = 0）；早期命中、全簇命中只报告，
  与同一批人的 WHOOP 口径并列。不过 → 按 T21 第二次口径的二十格在 Apple 队列上重选（新预注册）。
不选参、没有网格与平局。WHOOP 口径各数应与第 27、30b 节同一批人的对应数一致（健全性检查：AJ 与第 27 节只差第一部分之后的采纳，Y 表的 WHOOP 一行与第 30b 节
生产那一格逐数相同）。只按 (a)(b)(c) 判，其余照列。

### Task 38：旧表 SDNN 变体（按开放问题 Q-I1）

**顺序（裁定 R-P7-I22，2026-09-26）**：提前到 T33d 之后、T37 之前——上架时多数 Apple 用户的表只有 SDNN，坡度与长期层缺 HRV 通道；第 25 节表明感染检出不靠 HRV，所以本任务的目标量是坡度档（AH 表），不是检出。

实验室变体：`lnSDNN` 作为 HRV 通道（自己的先验、SWC 下限 {0.10, 0.15, 0.20}、样本数门），AH 表对照「没有 HRV 通道时坡度只在急性层有档」。Q-I1 选 (a) 时：过预注册才进生产（ModelEngine +1）；不过则旧表的坡度保持朦胧并在报告里写明原因。

**T38 预注册（2026-09-26 云端，先于任何 T38 回放提交；R-P7-I22 ⑤：坡度档只影响画面、不触发推送，放宽为「写明依据、调参种子上选、留出种子确认」，仍先写网格）**

- **变体只动坡度**：只有 SDNN 的机型（Series 8–11 / Ultra 1–3、SE）的夜，ln SDNN（主睡眠区间内样本的中位，`AppleNightPhysiology` 同一口径）**只进 SWC 带**（建立、重算、7 日均值、逐日与持续带位置），不进主滤波、长期层、急性层与 Kiviniemi——所以急性、确认、长期、行为层与推送逐夜不变，变体只改档位。Series 12 / Ultra 4 与 WHOOP 不受影响。
- **实验室做法**（与 T16 的 Z 表、T33d 同样离线）：Apple 口径的轨迹多记每夜的 ln SDNN 与样本数（`DayTrace.lnSDNN` / `sdnnSampleCount`，WHOOP 轨迹恒 nil，WHOOP 输出逐字节不变）；变体把只有 SDNN 的夜的 ln rMSSD 换成 ln SDNN（样本数 ≥ g 才算有值）后，用生产的 `SWCBand.step`（带宽下限作参数，缺省生产值，引擎不改）逐日重算带与持续带，档 = `StatusItem.tier`（急性黄 / 确认红照旧取轨迹里的）。
- **网格**：带宽下限 f ∈ {0.10, 0.15, 0.20} × 样本数门 g ∈ {1, 3}，6 格；对照「现行」（只有 SDNN 的机型没有坡度档，朦胧）。f 的依据：ln SDNN 夜间设备噪声约 0.30（MAPE 约 29% [M]，`AppleMeasurementParameters`），7 夜均值的噪声约 0.11，带宽不宜窄于 7 日均值自身的噪声；WHOOP 的 0.06 是它对 ECG 的 LoA。
- **队列与场景**：`apple-slope`（调参种子 20260923–25）/ `apple-slope-holdout`（20260926–28），人群同 `apple`；场景 = WHOOP 与 Apple 口径各一份空跑与三个 HRV 慢变化注入（−0.12 × 8 周、−0.24 × 8 周、+0.12 × 8 周，同 Z 表）。只统计只有 SDNN 的机型的用户；同一用户的 WHOOP 轨迹按生活计划夜（`DayTrace.night`）配对作参照。
- **目标**：**与 WHOOP 同档的覆盖** = 两边都有档且同档的夜 ÷ WHOOP 有档的夜（空跑）。既罚错档也罚没档。
- **约束**（空跑，调参种子，全部满足才可行）：(i) **反向率** ≤ 5%：两边都有档的夜里一边 Go、另一边 Care 的占比；(ii) **翻档** ≤ 1.5 × 同一批人 WHOOP 口径的翻档 / 激活人年；(iii) **空跑 Care 占比** ≤ 同一批人 WHOOP 的 + 5 个百分点（坡不会无故偏阴）。另报（不作约束）：三个注入的目标档进入比例与延迟中位、Series 12 用户 Apple RMSSD 对 WHOOP 的同档覆盖（「好到什么程度」的参照）。
- **平局**：目标差 < 1 个百分点为并列，取 f 大的（更稳），再取 g 大的。
- **采纳**：调参种子上选出的格，在留出种子上 (i)–(iii) 仍全满足 → 采纳，进生产（第二部分：引擎的 SWC 带对 Apple 档案里没有 RMSSD 的夜读 ln SDNN，下限 f、样本数门 g，ModelEngine +1；详情层把 HRV 标成 SDNN）。没有可行格或留出不过 → 不采纳，只有 SDNN 的表坡度保持朦胧，报告写明原因（现状）。
- 回放节：第 29 节（标记 `replay-results-p7-38` / `-holdout`），新表 AN。

**第二部分的实现（2026-09-26 云端，ModelEngine 2.16.0；依据是 Linux 预览——调参选中 f 0.20 · g 1、留出 (i)–(iii) 全过，`docs/replay-previews-linux.md`；macOS 正式回放若结论不同就撤回）**

- **判「只有 SDNN 的表」**：`AppleNightAssembler` 按 `watchProductType` 分表，这台表在库里的全部夜从没写过 RMSSD 样本（`rmssdSampleCount > 0` 一夜都没有；没有型号的夜归一类）→ 它的打分夜在 `RecoveryRecord.hrvSDNN` 填 SDNN（样本数 ≥ `EngineParameters.SWC.sdnnMinimumSamples` = 1）。写过 RMSSD 的表一夜都不填，两种 HRV 不在同一条带里混；换表那一行 `hardwareChanged`，带在那里重置。每次读都按全部夜重组，所以一台表第一次写 RMSSD 时它以前的夜也不再带 SDNN（行变了，全量重放一次）。
- **引擎**：`FeatureRow.lnSDNN`（打分夜 ln SDNN；WHOOP 与写 RMSSD 的表恒 nil，编码缺键、`FeatureRowDigest` 只在有值时追加标记字节 2 + 比特，域不升）与 `swcHRV = lnRMSSD ?? lnSDNN`。`SWCBand` 的建立 / 重算窗、7 日均值、逐日与持续带位置读 `swcHRV`；窗里的有效夜读的是 ln SDNN 时半宽下限取 `max(0.06, sdnnMinimumHalfWidth = 0.20)`；Kiviniemi 只读 ln rMSSD。主滤波、长期层、急性层、确认层不读 `lnSDNN`。WHOOP 与写 RMSSD 的表逐位不变。
- **下游**：`hrvBelowBand`（动作引擎 easyDay 的来源之一，只是动作卡、不推送）随带在旧表上生效；`kiviniemiTrigger` 与 `lnRMSSDDeviation` 不变。Insights：HRV 序列在只有 SDNN 的夜画 SDNN、点标 `SeriesPoint.hrvMeasure = .sdnn`（编码缺键）；准备度的「7 日 HRV」同样标 `Measured.hrvMeasure`；覆盖把这种夜算 HRV 在场、质量恒 reduced；报告的两个夜数（7 日窗有效夜、累计有效 HRV 夜）算这种夜。「标成 SDNN」的字样由 UI 读 `hrvMeasure` 出（UI 阶段）。
- **实验室**：`SDNNSlopeTally.current` 是 Apple 口径的生产档位——2.16.0 起与 f 0.20 · g 1 那一格逐位相同（`SDNNSlopeTests` 钉住）；变体的离线重算把 `lnSDNN` 置 nil，下限只按变体的 f。AN 表那一行改名「Apple 生产（ModelEngine 版本）」。

---

## 8. 闸口

- **车道 I 地基闸（T29、T31 之后）**：AG–AI 表的现行值（是否复现「HRV 不进滤波、红色被压」）；`AppleNightRecord` 与 `NightSource` 契约冻结；开放问题 Q-I1…Q-I3 的答复；T33 的预注册定稿。
- **风险名单**：T32（结算路径）、T33（引擎参数）。
- **收口**：并入 T28 的收口闸：终版引擎在 WHOOP 与 Apple 两个队列上的 A–AJ 全表、按性别的硬预算逐条勾、接缝（报告的来源标注 ↔ 引擎来源、场景 ↔ 报告在 Apple 档案上每天一致）。

## 9. 校准清单追加（第 77 条起）

| # | 参数 | 所在 | `lr-inspect` 的量 | 改值规则 |
|---|---|---|---|---|
| 77 | 主睡眠：并段间隙 90 分、≥ 3 h、小睡 ≥ 1 h（R-P7-I11） | `AppleNightAssembler` | 每夜有主睡眠的比例、被拆成两段的夜占比 | 拆段 > 10% 的夜 → 间隙改 120 分 |
| 78 | 睡眠 RHR：最低 10% 桶、≥ 12 桶（R-P7-I13） | `AppleNightAssembler` | 桶数分布、睡眠 RHR 对白天 RHR 的差 | 旧表桶数中位 < 20 → 改为后半夜中位 |
| 79 | 负荷：MET ≥ 3 的 MET·分钟，缺则活动能量（R-P7-I14） | `HealthKitSource.daytimeLoad` | 两种口径的日占比、与 TRAINING 标签的频率 | TRAINING 标签 > 25% 的夜 → P90 改 P93 |
| 80 | 打分：≥ 3 h 且有睡眠 RHR；校准夜 4（R-P7-I15，T33 可改） | `AppleNightScoring` | SCORED / PENDING / UNSCORABLE 占比、PENDING 到结算的时长 | PENDING > 14:00 的夜 > 20% → 查同步（手表与手机） |
| 81 | T33 选定的设备参数 | `EngineParameters+Device` | 同阶段 7 第 52、61、62 条的量，按设备分 | 同阶段 7 各条 |

## 10. 实机清单追加（`docs/field-validation.md` 第 36–42 项；owner 需戴表睡觉至少 14 夜）

| # | 项 | 通过标准 | 不通过的退路 |
|---|---|---|---|
| 36 | `heartRateVariabilityRMSSD` 的原始标识符在 iOS 27 上探测得到、Series 12 夜里写几条 | 有样本、每夜 ≥ 3 条 | 标识符字符串不对 → 等 Xcode 27 用符号 |
| 37 | 睡眠分期、夜间心率桶数、呼吸率、腕温每夜有无 | 戴表的夜 ≥ 90% 有主睡眠；腕温第 5 夜起有 | 清单第 77、78 条 |
| 38 | SpO2 的来源（Watch 还是 iPhone）与第三方可读 | 读得到、来源认得出 | 读不到 → SpO2 在 Apple 来源下结构性缺失 |
| 39 | 就绪判定：起床后多久结算 | 中位 < 1 小时 | 清单第 80 条 |
| 40 | 同一夜 WHOOP 与 Apple 的睡眠 RHR、入睡 / 起床时刻（owner 双持的夜） | 时刻差中位 < 20 分 | 查并段规则 |
| 41 | 有限历史授权下的回填起点 | 与授权起点一致 | — |
| 42 | 换来源（WHOOP → Apple → WHOOP）各一次 | 每次全量重放一次、基线重建 | — |

## 11. 待 Roger 定的开放问题（地基闸前不回答即按推荐缺省执行）

| # | 问题 | 为什么需要你 | 推荐缺省 |
|---|---|---|---|
| Q-I1 | 旧表（Series 12 / Ultra 4 之前，只有 SDNN）的坡度怎么办 | 坡度档只读 HRV；SDNN 每夜几条、误差约 29%。这是「覆盖更多用户」对「画面可信」的取舍 | **(a)** 所有手表都能用；旧表先按 T38 在实验室验 SDNN，过预注册才用，不过则旧表的坡度保持朦胧、其余（急性提醒、年龄、预报、动作）照常，报告写明原因。(b) 只支持 Series 12 / Ultra 4 的单持。(c) 不验证直接用 SDNN（不推荐） |
| Q-I2 | 双持用户能不能某些夜戴 WHOOP、某些夜戴 Apple | 按夜混源会让基线混两种设备；不混则双持用户忘戴 WHOOP 的夜就缺 | **不混**：一个档案一个来源（R-P7-I10），换来源 = 换设备 |
| Q-I3 | App Store 的描述与审核备注 | 阶段 6 Q4 写的是「需要 WHOOP + Apple Watch」，WHOOP 询问信草稿写「只有 Apple Watch 不够用」 | 车道 I 合入后改为「Apple Watch 即可，WHOOP 可选」；询问信发出前改措辞 |

## 附录 A：规格同步（随任务提交）

| 任务 | 规格章节 | 改动 |
|---|---|---|
| T30、T31 | 4.1、4.2 | 来源表加「Apple 单持」一列；「删除的来源」里 Apple 腕温、SDNN 改为「双持时不用；单持时腕温为皮温通道，SDNN 只进实验室」 |
| T31、T32 | 4.3、4.4 | 日边界加 Apple 主睡眠的定义；回退规则加 Apple 的就绪与 PENDING |
| T33 | 5.6、5.7、7.1、15 | 按设备的先验、噪声、下限与次要门 |
| T34 | 4.2、5.1 | 生殖健康三类从「推迟」改为已读，门控按 R-P7-18 |
| T35、T36 | 6.x、8.x、10.6 | 年龄、动作、场景的来源口径 |
