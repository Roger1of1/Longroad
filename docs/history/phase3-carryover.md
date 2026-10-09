# 阶段 3 承接清单

阶段 2 的三个审查闸口（地基、风险、收口）裁定「留到阶段 3」的发现。按后果排序。
阶段 2 结束时的状态：768 个测试通过，`xcodebuild build` 零 warning，19 个任务落地。

`docs/field-validation.md` 十三项实机验证**一项未做**。其中第 0 项（WHOOP 周期模型）是整个引擎的前提。

---

## 一、阶段 3 计划必须认领的（不做就会错）

1. **追赶与补拉路径。** 编排器只拉 `limit=2` 周期与目标周期的 recovery。某天没解锁手机 → 周期 N 永远 `end == nil` 或不存在 → strain 永远 nil、白天窗永远 nil、Apple 日聚合永远不聚 → N+1 夜协变量缺失。N−1 整日 PENDING 转临时结算后 recovery 再不拉 → 该夜永久 unscored。需要「从最后一个已闭合周期起分页追赶 + 补拉未打分 recovery」。
2. **导入后的首次运行会把全部历史事件再写一遍。** 库里无快照 → `.noSnapshot` 全量重放 → 每天都写 engineRun/finding/degraded，而这些刚从备份导入过。换机恢复后变化收件箱每条 finding 出现两次。导入接线时按 cycleID 已有 engineRun 的天不再写，或改按周期 upsert 的输出表。
   → 阶段 3 Task 11 落地（`noSnapshot` 时按 cycleID 去重）。**阶段 4 收口**（2026-09-24，备份覆盖面）：导入之后由 `AppCore.ImportReplay`
   当场 `forceReplay` 整段重放（有快照时事件集合按 R-17-2，不重写历史天）；没有引擎或重放失败才删快照，走上面的 `noSnapshot` 去重路径。
   原先导入后只走一次触发 2，当天已结算时引擎根本不跑，`importEnvelope` 文档里「调用方必须整段重放」的约定没有兑现。
3. **user_calibrating 的夜不进检测器**（规格 5.7）。`isCalibrating` 目前只用于噪声倍数；基线窗、CUSUM 喂入、R1–R4、SWC、校准残差都不看它。
4. **女性用户的急性层**（规格 7.1 皮温放宽下限 ±0.3 °C 的入口无消费方；更大的缺口是规格自身：黄体期 RHR +2.7–3.9 bpm 对卵泡期基线窗 z≈1.5 持续 10+ 夜 → CUSUM 每月一次红色；急性层按 5.4 不用 DLM 残差，相位项对它无效）。与「月经相位真实锚点」合成一条任务：基线按相位分层，或给黄体期一个 R0 式调阈标签。
5. **组合根构造 `UserProfile`**：HealthKit `biologicalSex`/`dateOfBirth` + 设置项。**`ageYears` 必须量化到整年或固定锚点**，否则逐日小数年龄让 `snapshot.profile != profile` 恒成立、增量路径永远走不到。`seed` 持久化一次。`EngineService.profile`/`seed` 是 `let`，改档案要重建。
   → **阶段 4 收口**（2026-09-24）：种子随加密备份走（`ExportEnvelope.AppState.engineSeed`），导入是唯一会替换它的路径——换回的是原装机的种子，
   写回后组合根重建引擎服务并整段重放（见第五节「加密备份覆盖面」）。
6. **并发 `settle` 合并**：前台 + HealthKit 观察者同时触发时 `settle` 与 `EngineService.run` 在 `await` 处交错，晚存的旧快照覆盖新的（次日自愈）。接触发时把并发调用合并成一次在飞任务。
7. **规格 11.4 触发 1 的两道过滤**（来源 `com.whoop.iphone` 且 endDate 在 12 小时内）：睡眠观察者仍是无谓词查询。Apple Watch 下午写小睡 → 白烧一轮结算；恢复备份批量写入 → 连续唤醒撞限流。
8. **规格 11.4 触发 3/4 的注册与三个常量**（最早开始时刻 = 14 天主睡眠结束中位数 + 20 分钟、网络超时 20 秒、末尾重新提交）无落点。
9. **长期层与行为层的空假设误报率回放**（规格 13）没有落点，只有单点门槛测试。开推送前必须做。
   → 2026-09-23 已落地：`EngineReplayLab` + `swift run -c release EngineReplayCLI`，结果与建议参数见 `docs/replay-results.md`
   （现行参数急性层与推送合计不达标，建议待裁定；用户真实冷启动 8 周数据的回放仍待做）。
10. **只读容器路径**（widget）：实测 `MigrationPlan.stages` 清空后 SwiftData 仍自动推断轻量迁移，「不传计划就不迁移」不成立；只读路径必须先读存储元数据比对版本。

## 二、裁定待补或明文接受

- **δ_level 第 12 周重选**（规格 5.1/14）：常量在、`logPredictiveDensity` 无消费方。要做则 `DLMSpec` 的折扣要从快照来，动快照布局并升版本。
- **warmup 先验中心**（规格 5.6 的 RHR 前 7 夜中位数、VO2max 前 3 次、步速前 4 周、呼吸率前 14 夜）：`prior(warmup:)` 已实现但永远传空，只有 lnRMSSD 在第 15 夜替换。后果小（三夜内被数据淹没），第一周 `levelInterval` 极宽。明文裁定「接受宽先验」或补。
  → **阶段 4 Task 2 裁定**（2026-09-24）：接受宽先验，不补。窗口末先验中心的系统权重至多约 1.5%（生产滤波器实测，线性近似 <1%），消费方门控覆盖窗口，斜率先验差到第 27 周已被数据冲掉；测试 `WarmupPriorRulingTests`、`CalibrationGateCoversWarmupTests`，规格 5.6「其他特征」表「实现」列。
- **`Degradation.missing` 对 11 个键任一 nil 都落事件**：vo2Max 几乎天天、白天字段天天各一条，正常缺失淹没 degraded 表。与 Task 16「佩戴不足是数据不落事件」相反。
- **引擎失败后 `labels = []` 进数据质量判定**：旅行日引擎失败判 `complete` 而规格要 `unavailable`。`engine.failed` 时质量上限 `partial`。
- **开放周期的 `updated_at` 是否随 strain 累积变化**：若变，每次触发都走 `targetChanged → forceReplay`，一天 4 次全量重放。加进实机第 0 项；若变，开放周期只看 `timezoneOffset`。
- **观测噪声「≥30 夜后用一阶差分方差的一半在线重估」**：DLM 已在线估计，是否还要独立重估再评。
- **`RobustBaseline.assess` 的皮温去趋势**在校准重算 0…t 时重复计算，是测试套 18 秒的主因；给 `assess` 加只算 RHR 的入口可省约 85%。
- **7 天升级限流归推送层，引擎只输出 `lastRedDay` 与 `cusumIsRed`**（规格 7.1「7 天内最多再报 1 次升级」）。引擎内 `lastRedDay` 只供行为层 14 天屏蔽，`DailyEngineOutput.cusumIsRed` 每夜照实给；接急性推送时由推送层读这两个量自己限流，引擎不压红（检测器输出逐夜照实，才能回放与复核）。

## 三、小项

- `menstrualCycleLengthDays` 为 ∞ 或 ≤ 0 时 Fourier 块与相位退化；在 `UserProfile.init` 归一为 nil。
- TRAINING 当夜用 `previousCycle.strain`（原始记录）与次夜用 `rows[t−2].strain` 在开放周期上不一致；让 `LabelInputs` 收 `rows[t−1].strain`。
- 公共假日：注释声称有、代码只判星期。改注释或补实现。
- `ingest(recovery:)` 的观测时刻用更新时刻、其它三类用开始时刻，语义仍混（阶段 2 用 `recoveries(forCycles:)` 绕开）。
- 每周跨源 RHR 一致性检查与「设备不一致 → 抑制通知」（规格 4.4）无落点，`AppleDailyRecord` 无日间 RHR 字段。
- `importEnvelope` 的 rollback 分支无独立测试。
- 硬件更换的触发（WHOOP body measurement 端点）。
  → **阶段 4 Task 4 落地**（2026-09-24，ModelEngine 2.5.0）：触发 = 用户登记的更换时刻（`ProfileSettings.whoopHardwareChanges`，
  自动检测不做：v2 body measurement 没有设备型号，「HRV 水平突变」与真实生理变化不可区分）。更换行当天五个 WHOOP 生理特征
  水平过程噪声 ×10 持续 14 天、急性检测器与 SWC 带重置；滞后基线（含皮温 60 日趋势）与 SWC 带只取更换行及之后的夜；
  换设备日期改了 `EngineService` 全量重放（`hardwareChangesChanged`）。测试 `HardwareChangeEngineTests`、`EngineServiceHardwareChangeTests`。
  补登**过去**的日期时，更换行是已处理过的旧天：语义性重放为它补落一条 `engine.hardwareChange` 降级事件（库里这个周期已有就不落；
  阶段 4 收尾，2026-09-24），原先 degraded 只按新天集合写、这条永远缺。
  ~~长期层 70 天内不评估睡眠 RHR~~ → **已裁定并撤掉**（控制者 R4-4-1，阶段 4 Task 5，ModelEngine 2.6.0）：×10 只加在先验的水平那一格
  （规格 5.7「水平项」字面），趋势斜率不再吸收设备阶跃，70 天静默期删除。合成验证：+8 / +12 / −8 bpm 阶跃更换后 120 天内不构成长期层
  发现；真实量级噪声下 −12 bpm 在 MCID 边缘（|Δ̂| 峰值 2.1），偏差 ≥ 14 bpm 仍可能在更换后第 38–70 天报一次。
  **还欠两处接线**：
  - **设置页需要「换设备日期」入口**（Roger 2026-09-24：先做算法、UI 以后做）。存的是时刻：只让选日期时存当地当天 12:00
    （夜锚点约定：当天凌晨入睡的那一夜仍归旧设备、当晚入睡的是新设备第一夜）；可登记多条、可删；改完走
    `AppEnvironment.updateProfileSettings`（重建引擎服务，下一次运行全量重放）。文案提示：更换后约 17 夜急性提醒暂停、
    约 29 夜皮温通道恢复、SWC 带 14 个合格夜后重建。
  - `lr-inspect` 与回放实验室建行时不读 `ProfileSettings`（与 Task 3 的假日区域同一条收口项）：库里登记过更换的用户，
    Mac 上的全量重放与手机不同。
    → **阶段 4 收口落地**（2026-09-24）：`tools/pull-device-store.sh` 一并拷 App Group 的 `group.com.longroad.app.plist`，
    `lr-inspect` 读它（`InspectSettings`），建行与手机同源（`HolidayRegion.calendar(settings:locale:)`、`whoopHardwareChanges`），
    报告头列出假日区域、换设备日期与设置来源；没有 plist 时按默认并警示。设置页没选区域时手机跟随设备地区，Mac 读不到：
    默认取这台 Mac 的地区，`--region` 可指定。回放实验室的合成用户故意取默认（只判星期、不换设备），见 `UserReplay.rows` 注释。
- 夜班用户的睡眠中点折返点、方法页文案；SRI 与 SBP 的长期层通道。

## 四、已裁定、阶段 3 不要再提

- 风险闸带走的四条规格字面行为：缺失夜清零 streak；热夜清零 streak；R3 带内双侧；R1b 要求次夜有观测。等 7.4 的 PPV 数据再调。
- 校准残差按当前 relabels 重算，与运行时喂入在未确认 R1 夜上有微小不一致。
- `labels` 的 JSON 数组顺序随进程变——只要求往返 `==`，不做字节比较。
- ingest 之后引擎之前抛错丢一次重放信号——次日 N−1 闭合必 `.replaced`，自愈 ≤ 1 天。
- 一个文件多个顶层类型的模式（阶段 1 已裁定接受）。
- **Whoop 时间戳解析保留旧解析器**（`WhoopClient` 的 `.iso8601WithFractionalSeconds`，内部用 `ISO8601DateFormatter`）：`ISO8601FormatStyle` 与 `ISO8601DateFormatter` 对 `.203Z` 这类毫秒解出的 `Double` 差 1 ulp，换了之后新拉的时刻与已落库的逐位对不上。若将来要换，需一次性全量重放。

## 五、阶段 4 收口留下的（2026-09-24）

- **CN 2027 调休安排发布后发版更新 `Holidays.json`**。内置表 CN 只覆盖 2024–2026（GB / JP 到 2027；**US 自阶段 5 起按 OPM 规则生成**，
  `USFederalHolidays`，1986 年起每一年都覆盖、不再过期，裁定 R-P5-C1——US 用户升级后恰好全量重放一次）；国务院办公厅通常 10–11 月
  发布次年安排（2023-10-25、2024-11-12、2025-11-04）。不发版的话，从夜锚点日 2026-12-01 起引擎落 `holiday.yearNotCovered`
  （reason `CN:2027`，每个 (区域, 年) 一条），2027 年的夜只判星期（WEEKEND 与工作日二值项退回周五、周六夜的旧规则，调休上班日
  算周末）。发版后表身份变了，手机上下一次引擎运行全量重放一次（裁定 R4-C-1，`EngineReplayReason.holidayTableChanged`），
  已处理过的 12 月与 2027 年的行按新表重算，不必另做迁移。GB / JP 同理要在 2027 年 12 月之前补上 2028（夜锚点日 2027-12-01 起落
  `holiday.yearNotCovered`，reason `GB:2028` / `JP:2028`）。
- **UI 待做**（算法与组合根接线都已就绪，只差界面）——**2026-10-07 阶段 6 已全部做进界面（待 Mac 测试）**：换设备日期 = 设置 › 档案 ›
  WHOOP Device Changes（T6）；通知 readiness = 设置 › 通知 › Alert Layers (Advanced)（T7，R-P6-10）；分段自评 = app 内自评条、走动提醒通知动作、
  Live Activity 按钮三处（T10，R-P6-11）；分享诊断 = 设置 › 数据 › 运行报告先预览后分享（T8）；横竖屏 = `UISupportedInterfaceOrientations~ipad`
  （T1，R-P6-26：`UIRequiresFullScreen` 在 iOS 26 SDK 弃用）。原文如下：
  - **设置页「换设备日期」入口**：见第三节「硬件更换」一条（`ProfileSettings.whoopHardwareChanges`，只让选日期时存当地当天 12:00，
    可多条、可删，改完走 `AppEnvironment.updateProfileSettings`，下一次运行全量重放）。
  - **通知 readiness 切换**（阶段 4 Task 12 规则 D）：三层（急性 / 长期 / 行为）各自能否推送，存 App Group `"notification.readiness"`
    （`NotificationReadiness.load / save`，没存过即三层全开）。规格 13 的「用户自身 8 周回放」由 `lr-inspect` 出报告，某层不达标时
    在调试页关掉它——这个开关还没有界面。
  - **分段自评**（起身时一键自评）：`AppEnvironment.experiments.segmentRated(sessionID:readingIndex:rating:at:)`，首击为准，
    写进该读段的实验单元（`RatingSource.segmentPrompt`，延迟 = 自评时刻 − 读段实际终点），同时落一条精神预报标签（参考时刻 = 读段终点）。
    入口可以放在走动提醒通知的动作或 Live Activity 上。
  - **分享诊断**（阶段 5 C 线）：设置页「分享诊断」按钮 → `AppEnvironment.diagnosticsReport()`（脱敏的 Markdown 文本：版本、机型、
    事件与降级计数、结算结果、WHOOP 预算与限流统计、回填、后台刷新、代际闸、最近 MetricKit 摘要；不含健康数值、标识符与细于「日」的
    时刻）→ 系统分享面板。只在用户点按时生成，本 app 不上传。
  - **横竖屏声明**（2026-09-24 真机构建唯一一条警告：「All interface orientations must be supported unless the app requires full screen」；
    模拟器构建没有）。app 只做 iPhone（`TARGETED_DEVICE_FAMILY: "1"`）、只竖屏：UI 阶段在 `App/Info.plist` 定横竖屏支持，只竖屏就加
    `UIRequiresFullScreen`，真机构建回到零警告。
- **阶段 5 C 线留给 B 线与上架的**（2026-09-24）：
  - **删除全部数据**要一并删 MetricKit 存档（`DiagnosticsArchive.removeAll()`，App Group 下 `Diagnostics/`）与 App Group 里的
    `whoop.traffic`、`diagnostics.backgroundRefresh` 两个键（都不进加密备份，裁定 R-P5-C2）。
  - **向 WHOOP 申请提高限额**：限额是整个 app 共用的 10,000 次 / 天；轮询节制之后每台装机每天约 8–12 次（R-P5-C4），即日活上限约
    800–1,200 台。上架前在 developer-dashboard 申请提高（需要 Roger 的账号）。被限流时 app 按 `Retry-After` / `X-RateLimit-Reset`
    关闸退避（带按安装的确定性抖动），不会越限越打。
- **加密备份覆盖面**（2026-09-24 落地）：阶段 3/4 存在 App Group 的持久状态原先不在加密导出里，卸载重装再导入会丢。`ExportEnvelope` 加可选段
  `appState`（`Storage/ExportEnvelope+AppState.swift`，原样字节），取与还在 `AppCore.AppStateBackup`（逐键裁定与理由写在它的类型注释里；规格 11.1
  「备份」一条列了导出内容）。进备份：`engine.seed`、`profile.settings`（六个字段全带）、`experiment.lifecycle`、`forecast.calibration`、
  `notification.readiness`、`app.preferences` 的五项（节奏覆盖、实验开关、自评开关、隐藏年龄行、急性交给 WHOOP）。不进：`app.preferences` 的
  `onboardingCompleted` / `notificationChoice`、`whoop.requestBudget`、`notification.acuteBudget`、`notification.weeklyPending`、
  `app.ratingPromptDismissals`、`weeklyJobs.lastWeek.*`（写回了对应状态时反而清掉，让作业下一次结算就按恢复的状态判到期）、`scene.*` 四个缓存、
  `widget.ageLineUntil`；阶段 4b 的 `action.triggerCalibration`（照导出的 `actionTriggerCalibration` 事件恢复，收口闸 R-A25）与 `action.weeklyCache`
  （本周缓存）。导入：先表后 App Group → 设置的内存副本跟上、种子或档案项变了重建引擎一侧 → `ImportReplay` 整段重放。
  旧备份（无该段）照样导入，阶段 1 的黄金向量期望未动；新增 `GoldenVectorAppState`（七张表 + App Group 段）。测试 `AppStateBackupTests`
  （含导出 → 新容器与新 UserDefaults 导入逐字段相等）、`ImportReplayTests`（写回后重放的引擎快照与源设备逐字节相同）。余下四点：
  - **`EngineService` 判增量的前置条件里没有「种子相同」**（增量路径按快照里的种子推进）。导入路径已由 `ImportReplay` 兜住；建议在 Ingestion 里
    再加一道 `snapshot.seed == seed`（不同即全量重放，与档案变化同级），把「写回种子之前就在飞、之后才存快照的旧引擎运行」这类竞态也挡住。
    这一步不在本任务范围（Ingestion 有别的代理在改），留给引擎一侧。
  - `EngineSeed` 的注释「此后永不改变」需要补一句「导入备份时换回原装机的种子」（同上，Ingestion 文件，未改）。
  - 实验单元服务只建一次、持有启动时的种子：导入后到下次启动之前的会话仍按旧种子随机化。不影响有效性（臂在开会话时抽定并写进单元，分析只读单元里的臂）。
  - 同一台设备导入**更早**的备份：档案项、精神预报参数、通知层开关按备份写回（导入即恢复；设置页看得见、改得了），只有实验生命周期在同一场实验
    本地更新时保留本地。
- **实验自评结局的选择偏倚**（方法页要写明）：没有分段自评 UI 之前，自评只来自会话结束时那一次点击，而它只归属**结束所在的读段**
  （`RatingAttribution`：结束落在读段 k 内且已读 ≥ 10 分钟 → k；落在走动段内 → 前一个读段；兜底收尾与运动会话不归属）。于是有自评的
  单元只是「每场的最后一段」，不是随机的一段：最后一段往往是读累了、被打断或正要收工的那一段，而且停在第几段本身受处理影响
  （走动长短、读段长短改变人在哪一段停下）。周分析只用有自评的单元，自评结局的效应估计可能带这层选择偏倚；心率抬升结局每个读段都有，
  不受影响。分段自评 UI 上线、每段都能自评之后偏倚才消失；在那之前，自评结局的结论按「会话最后一段的感受」解读。

## 六、阶段 4 收尾的五条遗留（2026-09-24，分支 `p4-residuals`）

- **饮酒调节项**：journal 配不到答案的单元（没戴 WHOOP 的占位日、导入时段之外）原先按「没喝」计；改为不进 alcohol 调节项的拟合
  （`AnalysisInputs.alcoholAnswers`，主效应逐位不变）。
- **占位日的 TRAVEL**（裁定 R4-C-4）：旅行倒计时还没走完、或空洞两端时区偏移变化足以触发 TRAVEL 的占位行，实验单元按 TRAVEL 排除
  （`Ingestion.PlaceholderTravel`，与标签序列器共用 `TravelCountdown`；引擎的标签表不变，指纹与黄金向量不动）。规格 9.2。
- **追补换设备日期的降级事件**：见第三节「硬件更换」。
- **年龄输入与「校准中」**（裁定 R4-C-5）：不改。重新初始化只可能在滤波器第一周，年龄最早第 28 天才解除校准中，其后重新起步的滤波器与
  没坏的在年龄分辨率上分不开（`AgeRecalibrationRulingTests`）。规格 12。
- **影子滤波器的周回退**（裁定 R4-C-6）：不加。坏影子每步被拒、贡献步数停住，选定日该键按 `insufficient` 保持 0.97、不换入，
  主滤波器与其余键逐位不变（`ShadowCorruptionTests`）；非有限数进不了落盘的快照。规格 12。
