# 车道 I 调研记录：只戴 Apple Watch（2026-09-26）

> 车道 I（[计划](../plans/2026-09-26-phase7-lane-i-apple-only.md)）动工前的调研，原在 `docs/progress.md` 第 7 节，2026-10-09 挪到这里。
> 行号以提交 `9dea04c` 为准，之后多已变动；当时的缺口大多已由车道 I 补上（见计划与 `CHANGELOG.md`）。标「已处理」的条目不再成立。
> 证据等级：[H] = 读过 Apple 文档，[M] = 二手多源，[L] = 单一来源或推断。

- 规格 4.2：夜间全部特征（睡眠 RHR、rMSSD、呼吸率、皮温、SpO2、睡眠分期与 TST、strain）唯一来源是 WHOOP；日边界以 WHOOP `cycle_id` 为键（规格 4.3，`FeatureRowBuilder`）；没连 WHOOP 时回填停在 `BackfillIssue.whoopNotConnected`。Apple 腕温、SDNN 当初按「不戴睡」「误差大」删掉。→ 今天只戴 Apple Watch 的用户什么都看不到。
- 性别已分的地方：HRV 先验（`FeatureModelSpecs` 的 ln rMSSD 幂律）、女性皮温刻度下限 0.3 °C（`BaselineOptions`）、黄体分层、周期相位协变量（`CovariateBuilder`）、生命表、HUNT VO2 常模、参考 RHR（`AgeParameters`）。
- **HealthKit 与 app 层**（2026-09-26 调研，行号以 `9dea04c` 为准）：
  - Mac 的工具链是 **Xcode 26.3 + iOS 26.2 SDK**，iOS 27 的符号（`heartRateVariabilityRMSSD`、`zoneGroupsByType`）编不进来（`HealthKitQuerying.swift:466-479` 已有先例）。
    2026-10-08 起 `zoneGroupsByType` 与 `earliestAuthorizedSampleDate` 都套 `#if compiler(>=6.4)`（Xcode 27 = Swift 6.4）+ `#available(iOS 27.0, macOS 27.0, *)` 写好，
    升 Xcode 27 后自动编进来；RMSSD 仍按原始标识符运行时探测（与 iOS 27 的公开标识符同一个字符串，不用改）。
  - 夜间 Apple 数据**一项都没读**：`sleepAnalysis` 只用来问「WHOOP 最近 12 小时写过睡眠没有」（`TriggerHub.swift:221-232`），不读分期；呼吸率、腕温、SpO2、HRV 均未读。
  - 结算从 `whoop.recentCycles()` 开始（`SettlementCoordinator.swift:337`），没有周期就停；`SceneService.loadContext` 没有结算就抛 `noSettlement`（`SceneService.swift:293-295`）→ 连只用 Apple 白天数据的位置与姿态也不画。**快速收益**：让场景在没有结算时也能画（审核员没有 WHOOP 时至少看得到东西）。
  - 引导第一步是 WHOOP（`OnboardingFlow.swift:11`），可跳过但跳过后什么都没有；阶段 6 R-P6-20（试用在连好 WHOOP 之后开始）与 Q4（审核备注写明需要 WHOOP + Apple Watch）要随车道 I 重议。
  - `docs/history/whoop-developer-inquiry-draft.md:21` 对 WHOOP 说「只有 Apple Watch 不够用」，与车道 I 矛盾，发信前要改。（已处理：信已发出，WHOOP 已许可，B4 / B5 解除。）
  - 生殖健康：`HealthReadItem.swift:12-21` 有四步实施注释；受众机制 `HealthReadAudience.femaleProfile` 与 `additions(for:)` 已在；`Insights` 的「周期建模暂停」标注已预留（`SeriesInputs.reproductivePauses`，现恒空）。**消费方 T12 在 main 上还没有**（`MenstrualAnchor` 仍是旧的取模逻辑），在中断的 T12 分支里。计划里「教练导出不含生殖区间」（第 1944 行）与「不进导出」（第 905、2215 行）措辞冲突，实施时统一为不进导出。
  - ~~没有 `PrivacyInfo.xcprivacy`~~：2026-09-26 已补（app 与 widget 各一份，不追踪、不收集、UserDefaults 理由 CA92.1 / 1C8F.1；`app-build` 检查两个包里都有），已合入。（已处理）
  - 车道 I 的改动量（大 → 小）：以 Apple 睡眠为键的日边界与行（XL）→ 特征语义与重新验证（XL：SDNN ≠ rMSSD、腕温是相对基线的偏差而 `FeatureRow.skinTemp` 是绝对值、SpO2 稀疏、睡眠 RHR 要从睡眠区间内的心率桶算、没有 strain 与打分态）→ Apple 结算路径（L）→ 无结算也画场景（M–L）→ HealthKit 新读项与来源白名单（M，美版 SpO2 可能由 iPhone 计算，来源要实机核）→ 身体年龄输入（M）→ 组合根的来源模式（M）→ 引导与 UI 文案（S–M）→ plist 与文档（S）。
- **数据层**（2026-09-26 调研）：
  - 夜间 / 日边界 / 行键 / 结算触发全来自 WHOOP；没有任何「夜间来源」抽象，唯一的来源枚举是 `WorkoutSource { whoop, appleWatch }`。`AppleDailyRecord` 也以 WHOOP `cycleID` 为键、窗口来自 WHOOP 睡眠，所以连 Apple 白天数据都不落库。
  - **关键坑**：`CovariateBuilder` 的回归列要 strain（60 天窗 ≥ 14 个值）；strain 恒缺 → 协变量永不建立 → `FeatureFilter` 对 ln rMSSD 与睡眠 RHR 取 `UpdateMask.none`，**这两个特征永远不进滤波**（`FeatureFilter.swift:84-91`）。车道 I 必须给 strain 替代量或让该列结构上可缺。
  - 其他 WHOOP 语义：`isScored` / `isCalibrating` 管着观测、检测器、冷启动与年龄的计夜；没有 SWS 时 `hrvNoiseMultiplier` 恒 ×4；皮温先验 33.5 °C 是 WHOOP 腕部绝对值；R1 用 REM；TRAINING 标签用 strain，TRAVEL 用周期时区；ActionEngine 的睡眠债触发用 WHOOP `sleepNeeded`；`CrossSourceRHRCheck` 在单持时无意义。
  - **改动最少的方案（车道 I 计划的出发点）**：从 HealthKit 合成与 WHOOP 同形的 `CycleRecord` / `SleepRecord` / `RecoveryRecord`（新 `CycleID` 命名空间如 `aw-…`，不能与占位行的 `missing-` 冲突；周期 = 主睡眠入睡到下一次入睡），`FeatureRowBuilder`、`DayBoundary`、`EngineService`、年龄与 `Insights` 基本不动；工作集中在：HealthKit 读睡眠分期与夜间生理、结算协调器换成「夜间来源」协议（就绪 = 手表在主睡眠结束后同步且有生理样本）、回填的 `.whoop` 阶段换成按来源、引擎语义（strain 列、打分态、HRV 噪声、先验与单位）升版并回放复验。存储不必升 schema（`ObservationKind` 是字符串，按 kind 存 JSON）。换来源的那一夜复用 `hardwareChanged` 作阶跃标记。
- **引擎与回放实验室**（2026-09-26 调研）：
  - 除 strain 外的第二个关键坑：**确认层的红色要求呼吸率或皮温在当夜或前两夜 z ≥ 2**（`EngineRunner.swift:245-256, 530-552`）。Apple 的呼吸率 / 腕温缺或稀时，红色会被压住并记「次要门无法评估」。
  - 写死了 WHOOP 特性的常量：SWC 带下限 0.06（WHOOP 对 ECG 的 ±5.9%）、ln rMSSD MCID 0.075、睡眠 RHR 个人范围下限 1 bpm（WHOOP 给整数）、SWS < 30 分 HRV 噪声 ×4、校准夜 ×4 并排出检测、皮温先验 33.5 °C、REM 900 s 与 TST 1800 s、+4 / +2 bpm 与 SpO2 0.5、训练者 HRV 先验 +0.25（来自 WHOOP 会员）。`UserProfile` 没有设备字段 → 车道 I 要给档案或快照加「夜间设备」，按它选参数表（ModelEngine 升版、全量回放）。
  - `lnRMSSD` 键名是存储契约，别改名；Apple 有 RMSSD 就喂 RMSSD，只有 SDNN 则要另一套先验、SWC 下限与 MDC / MCID。
  - 回放实验室没有「设备测量层」（读数 = 潜在生理 + 噪声，唯一的设备效应是睡眠 RHR 取整与 `.whoopStep`）。接入点：新随机流（16 号起，只追加，R-P7-43）分配设备 → 在 `PhysiologyModel` 建 `NightObservation` 处加 Apple 读数层（自己的流，仿 `DaytimeHeartModel`，不进 `NightDraws`）→ Apple 缺失模型（夜里充电、HRV 稀、腕温头几夜没有、SpO2 / 呼吸率稀）→ Apple 版 `RecordAssembler` → 报告加队列维度与预设。最省的成对做法：`DataVariant.appleWatch`，同一个人同一段生活分别用两种设备测。
  - 性别：女性皮温下限 0.3 °C 对**所有**女性生效（含避孕）；引擎分不出激素避孕（撤退性出血照样打 LUTEAL）——T12 与 R-P7-I4 解决。
- **Apple Watch 夜间 HealthKit 数据**（2026-09-26 外部调研；[H] = 读过 Apple 文档，[M] = 二手多源，[L] = 单一来源或推断）：
  - Apple 的 Readiness、Sleep Score、Health Age、Training Load **都不在 HealthKit** [H] → 只能用原始量自己算（本来也是这个设计）。
  - **HRV 是车道 I 的最大问题**：`heartRateVariabilitySDNN` 每夜只有几条，对胸带 MAPE 约 29% [M]；`heartRateVariabilityRMSSD`（「Recovery HRV」）是 iOS / watchOS 27 的类型 [H]，据报只有 **Series 12 与 Ultra 4** 写 [M]，而且要 **Xcode 27 SDK** 才编得进来（Mac 是 26.3）。坡度档（SWC 带）只读 ln rMSSD → 旧表的一眼画面靠不住，要 owner 定支持范围（车道 I 计划的开放问题）。
  - 睡眠：`sleepAnalysis` 分期自 watchOS 9；awake 只在睡眠样本之间；watchOS 11 起不写 inBed；≥ 1 小时的非计划睡眠也记（小睡）；用 `HKMetadataKeyTimeZone`；分期对 PSG 的一致性中等（κ 0.53）[H/M]。
  - 睡眠 RHR：不能用 `restingHeartRate`（白天静坐估计、会被替换）[H]；Series 12 前夜间心率采样间隔未公开（约 5 分钟？[L]），Series 12 每 5 秒 → 取睡眠区间内最低约 10% 心率的均值或后半夜中位。
  - 呼吸率：睡眠中自动写，未找到对 PSG 的验证 [L]。腕温 `appleSleepingWristTemperature`：Series 8+、Ultra、SE 3，**每夜一个绝对值**，要睡眠专注模式、约 4 小时睡眠 [H/M]；排卵回顾估计**不在** HealthKit，周期偏差（不规律等）可读 [H]。
  - SpO2：Series 6+（非 SE）；美国 2025-08 起改由 iPhone 计算，第三方能否读、来源是不是 iPhone **要实机核** [L]。
  - 负荷（strain 替代候选）：`activeEnergyBurned`（误差约 28%）、`appleExerciseTime`、`physicalEffort`（METs，watchOS 10+）、`estimatedWorkoutEffortScore`（iOS 18+，挂锻炼）[H]。
  - watchOS 27 支持 Series 9+、Ultra 2+、SE 3；更旧的留在 watchOS 26 但照样写旧类型 [M]。iOS 27 可只授权「有限历史」：`earliestAuthorizedSampleDate(for:)` 检测，基线要能从少量数据起步 [H]。
  - 生殖健康：`contraceptive` / `pregnancy` / `lactation` 自 iOS 14.3；iOS 27 新增 `menopausalState`、`bleedingAfterMenopause` [H]；没有按类型的用途说明，只要 `NSHealthShareUsageDescription` [H]；只在本机处理不算「收集」[H]。**指南 5.1.3：不得把个人健康信息存进 iCloud** [H] → 上架前核对加密备份 / 导出的去向。
  - 上架：没有条款禁止依赖第三方硬件，但审核要有硬件或演示模式（2.1），app 要能独立工作（4.2.3(i)，车道 I 正好满足），要有 WHOOP 的 API 许可（5.2.2），名称与关键词不能用 WHOOP 商标，画面不能像 Apple 的活动圆环（5.2.5）[H]。
