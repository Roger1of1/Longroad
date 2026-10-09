# 阶段 5 C 线：运维加固（ops-hardening）设计（精简）

基于 main `cc1adbf`（2,237 个测试全绿，`xcodebuild` 0 警告），分支 `p5-ops-hardening`。产品转向**美国市场**。
与 A 线（英文文案，AppCore 文案文件、ActionEngine 渲染）、B 线（购买与数据删除，AppCore 新文件、TriggerHub 闸、AppEnvironment）并行：
本线对共享文件（`AppEnvironment`、`DualVitalsApp`、`AppStateBackup` 注释）只做接线级的最小改动，不碰 TriggerHub。

引擎版本纪律：本线**不改 ModelEngine**，健康数据上的引擎数值不变（第 1 项逐日对拍证明；第 3、4 项只动事件落库与网络调度）。

## 1. 美国联邦假日改为按规则生成（VitalsCore）

- 新 `HolidayRule`（`kind` + `version` + `firstYear`）与 `USFederalHolidays`（纯算术，Sakamoto 星期公式，不经 `Calendar`）：
  New Year's、MLK（1 月第 3 个周一，1986 起）、Washington's Birthday（2 月第 3 个周一）、Memorial（5 月最后一个周一）、Juneteenth
  （6-19，**2021 起**）、Independence（7-4）、Labor（9 月第 1 个周一）、Columbus（10 月第 2 个周一）、Veterans（11-11）、Thanksgiving
  （11 月第 4 个周四）、Christmas（12-25）。OPM observed 规则（5 U.S.C. 6103(b)、EO 11582）：周六 → 前一个周五，周日 → 后一个周一；
  New Year's 逢周六 → 前一年 12-31（记在前一年）。`firstYear = 1986`（MLK 首次放假；其余各项自 1971/1978 起即现行规则），更早的年份按
  表外处理（只判星期），实际不会出现。Inauguration Day 与总统令临时加的假（如 2024-12-24）不收，与旧表同口径。
- `HolidayCalendar` 加 `rule: HolidayRule?`（Codable 可选，静态表的编码字节不变）与 `covers(year:)`；`bundled(region: "US")` 返回规则日历，
  `Holidays.json` 删去 US 一段。CN / GB / JP 仍是静态表，一个字节不动。
- 证明：2024-01-01…2027-12-31 逐日 `dayKind` 与旧 OPM 表（测试里以字面量保留旧表）逐位相同；2021、2022、2023、2028–2030 与 OPM 各年页面
  抽查（测试注释给出处）；规则生成的 1986…2100 日期集合钉 SHA-256（改规则必须升 `version`）。
- **身份行（R4-C-1 修订，裁定 R-P5-C1）**：`HolidayTableIdentity` 加可选 `rule`（`"<kind>.v<version>"`），规则日历的摘要在静态两集合之后
  追加规则标识的字节；`coveredYears` 为空。静态表的身份 JSON 与摘要逐字节不变（CN / GB / JP 用户不重放）。US 用户升级后恰好重放一次
  （旧表身份 ≠ 规则身份），之后稳定；规则升版本 → 再恰好一次。规则日历无「表外年份」，`holiday.yearNotCovered` 对 US 消失。
  覆盖年份上的数值不变：建行对拍（`SyntheticHistory` 400 天全在 2026-09…2027-10）+ 引擎整段 replay 对拍 + 默认 / 慢测试全套。

## 2. 设备端诊断包（AppCore + app 薄适配）

- **MetricKit**：app target 的 `MetricKitAdapter`（`MXMetricManagerSubscriber`，`DualVitalsApp.init` 里装一行）只把
  `jsonRepresentation()` 交给 AppCore 的 `DiagnosticsArchive`：App Group 下 `Diagnostics/` 目录（目录级排除 iCloud 备份），每个载荷一个
  文件，**保留最近 30 个且不超过 60 天**（两者取严），不进加密导出。MetricKit 的崩溃 / 卡顿 / CPU / 磁盘诊断不含健康数据。
- **脱敏诊断报告**：`DiagnosticsReportBuilder`（纯函数）从 `DiagnosticsInputs` 出 Markdown 文本：app / build 版本、引擎 / 场景 / 年龄 /
  动作 / schema 版本、机型与系统、按 kind 的事件计数、降级 key 直方图、结算结果 × 触发计数、WHOOP 当日预算与限流统计、回填页数、
  后台刷新统计、代际闸交接、最近 MetricKit 载荷摘要（只有计数与异常码）。**只取白名单字段**：不含任何健康数值、不含细于「日」的时刻、
  不含任何标识符（周期号、睡眠号、WHOOP 用户号、令牌、游标）；降级只取 key、不取 reason。输出再过一遍 `DiagnosticsRedactor`
  （UUID、钟点、≥ 7 位数字串、长令牌样串、邮箱 → `[redacted]` 并计数）作纵深防御。只在用户显式操作时生成与分享（UI 阶段加按钮），
  本线不加任何网络代码。计数器（后台刷新、代际闸）在 App Group defaults / 进程内，不进备份。
- 测试：一个装满健康数值、周期号、睡眠号、令牌的夹具库出报告，扫描输出里一个都不出现。

## 3. `finding` 事件去重（裁定 R-P5-C3）

- 事实：重放路径的事件集合含「上次的最后一行」与同日重跑的目标，它们的 `finding` 每次重记一遍（`degraded` 已按 (周期, key) 去重，R-A28）。
- 消费方：周报（`NotificationCoordinator` → `WeeklyDigestPolicy`，按记录时刻窗取候选）、W 候选（`ActionService+Weekly`，按发现所在周期取集合）；
  `dv-inspect` / `InspectCore` 不读 `finding` 事件（自己重跑引擎）。
- 裁定：**不照搬 (周期, key)「留第一条」**——重放上次最后一行正是为了让它的白天字段（步速、VO2 max）第一次齐全；长期层 walkingSpeed 的
  第一版可能差一天观测，留第一条会把「第二版才过 MDC / MCID 门」的发现丢掉，对周报不安全。改为按 **(周期, 层, 特征键, 发现内容)** 去重：
  内容相同（忽略行下标 `dayIndex` / `evaluatedAtDay`——回填插入更早周期后下标整体平移）→ 不落；内容变了（精化）→ 照落。
  对每个消费方：完全相同的副本在 W（集合）与周报的同窗选择里本来就不改变结果；唯一的行为变化是副本不再把旧发现带进下一周的候选窗
  （规格 7.4「上次周报送达之后记录的」）——这是修正。读已记事件失败照落（多一条无害）。

## 4. WHOOP 限流与规模稳健（WhoopClient + Ingestion）

限额是**整个 app 共用**的 100 次 / 分、10,000 次 / 天（developer.whoop.com/docs/developing/rate-limiting：429；`X-RateLimit-Limit`
如 `100;window=60`、`X-RateLimit-Remaining`、`X-RateLimit-Reset` = 距重置的秒数；文档没提 `Retry-After`，两种形式照样认）。

- **审查发现**：(a) 429 只认 `X-RateLimit-Reset`，结算返回 `.rateLimited` 后下一个触发照发请求；(b) 主路径每个触发（前台、解锁、观察者）
  都发 3–4 次请求且不受预算约束——普通用户一天解锁几十次就是上百次请求，10,000 / 天只够几十个用户；(c) 失败的请求不计入预算；
  (d) 令牌端点的 429 被收敛成「被拒」；(e) 5xx 与离线同为「瞬时」，没有重试也没有退避。
- **WhoopClient**：`RateLimitHeaders`（`Retry-After` 秒数或 HTTP-date——HTTP-date 相对响应的 `Date` 头，不读时钟；`X-RateLimit-*`），
  429 的等待 = max(Retry-After, Reset)，夹在 [1 s, 24 h]，都没有按 60 s；`WhoopResponseObserving` 让组合根观察每个响应的限流头；
  令牌端点 429 → `rateLimited`（仍按瞬时故障保留令牌）。
- **Ingestion**：`WhoopReadError.serverError(status:)` 从「瞬时」里分出；`WhoopBackoff`（确定性抖动：盐 = SplitMix64(引擎种子 ⊕ 域常量)，
  不用系统随机源）；`WhoopTrafficGovernor`（App Group 持久化的闸：429 / 5xx 后 `gateUntil = now + max(服务端等待, 60 s·2^(n−1) 封顶 1 h)
  + 抖动`，响应头 `Remaining == 0` 时主动闭闸到 Reset；统计计数）；`WhoopPollPolicy`（主路径的轮询节制，见下）。
  结算：闸内不发请求、返回 `.rateLimited(retryAfter: 剩余)`；主路径 5xx 至多原地重试 1 次（1–1.5 s 抖动），**只在当日预算还有余量时**；
  追赶、锻炼、回填不原地重试（下一个触发 + 闸即是重试）；打到 WHOOP 的失败请求计入预算（离线、未连接不计）。
- **轮询节制（`WhoopPollPolicy`，只在注入了 governor 时生效；测试缺省不注入，行为与之前逐位相同）**：最新结算已定稿、没有更新的周期
  →「静默期」：距主睡眠结束 < 16 h 时至多每 4 h 一次更正检查（且当日还剩 ≥ 8 次），16–23 h 不拉，其余触发只做本地一步（按库里的记录
  重聚合上一周期的 Apple 白天，变了照 I1 重放引擎），返回 `.alreadySettled`；≥ 23 h 起每 45 min 一个**探针**（只拉周期那一页，1 个请求；
  有新周期或页里有变化才走完整路径）；睡眠观察者隔 5 min 完整地拉；等打分 ≥ 5 min；临时结算后 ≥ 60 min；当日预算用尽后任何状态
  ≥ 60 min（涓流，保证不会整天结算不出来）；锻炼至多 6 h 拉一次。回填之后的重结算不受节制。每 10 分钟一个触发的压力下两天各 ≤ 12 次。
- 回填：闸内暂停到闸开（`pausedUntil`），429 / 5xx 计入 `requestsUsed`，5xx 不计入连续被拒；成功页仍受 20 页上限。
- 测试：假 transport 的 429 / 503 序列（经真实 `WhoopAPI` + 适配器 + 编排器）、`Retry-After` 两种形式与 `Date` 头、预算余量为 0 时不重试、
  闸内零请求、抖动确定且按安装不同、一天 144 次触发的请求数 ≤ 12 且当天照常结算。

## 裁定

| # | 问题 | 裁定 |
|---|---|---|
| R-P5-C1 | 规则化的 US 表怎么进假日表身份（R4-C-1） | 身份加可选 `rule` 标识并进摘要；静态表身份逐字节不变；规则升版本即恰好一次 `holidayTableChanged` |
| R-P5-C2 | 诊断包进不进备份 | 不进：MetricKit 载荷与运维计数是本机的，带到新设备只会误导；目录级排除 iCloud 备份 |
| R-P5-C3 | `finding` 重复落库 | 按 (周期, 层, 特征键, 内容；忽略行下标) 去重，见第 3 节 |
| R-P5-C6 | 细化过的发现两版都进周报 / W 候选（合并时控制者补） | 读的一侧按 (周期, 层, 指标) 只留最后记录的一版（`LatestFindings.reduce`；同刻按写入顺序）。周报 `NotificationCoordinator.datedFindings` 与周动作 `ActionService+Weekly` 都走它；细化成「改善」的不再算恶化。测试 `LatestFindingsTests` 与 `refinedFindingSupersedesEarlierVersion`，变异（去掉分组）红 |
| R-P5-C4 | 主路径不受 12 次预算约束 | 轮询节制 + 预算用尽后涓流（≥ 60 min）；原地重试只在预算有余量时 |
| R-P5-C5 | 退避抖动的来源 | 引擎种子经 SplitMix64 派生的安装盐（确定、按安装不同），不读系统随机源 |
| R-P5-B17（交叉引用，p5-tail） | 系统日志里的标识符 | 与 C2 同口径：WHOOP 周期 / 睡眠 / 锻炼号、观测外部 id、嵌周期号的通知 id、StoreKit 交易号 → `.private(mask: .hash)`；健康数值与细于日的健康时刻 → `.private`；全文见购买与数据权利计划第 2 节 |

## 收口闸修订（2026-09-24，分支 `p5-closing`）

- **R-P5-C4 / C5 补（时钟拨回的底线）**：闸的截止（`WhoopTrafficState.gateUntil`）与回填的暂停（`BackfillProgress.pausedUntil`）都是持久化的
  绝对时刻。设备时钟拨快时被限流、之后拨回，原先照样按它关着——拨回多少天，WHOOP 拉取、追赶与回填就停多少天，引擎一天也结算不出来。
  任何一次关闸都不超过 `WhoopBackoff.maximumGateClosure`（服务端等待上限 24 h + 抖动上限 15 min）；截止离此刻比它还远 = 时钟拨回过，
  按此刻起再等满上限重锚并写回（闸宁可多等、不提前开；与轮询记号「时钟倒退当作隔了很久」同一思路）。回填每次运行先问闸（顺带重锚）。
  测试 `WhoopTrafficGovernorTests.gateSurvivesClockRollback` / `maximumGateClosureBoundsEveryGate`、`BackfillTrafficTests.pauseSurvivesClockRollback`。
- 删除全部数据与流量闸、诊断存档的衔接见购买与数据权利计划第 7 节。

## 收尾（2026-09-24，分支 `p5-tail`）

- **系统日志与诊断报告同一口径**（裁定见购买与数据权利计划 R-P5-B17）：诊断报告（R-P5-C2）不含周期号、睡眠号、WHOOP 用户号、令牌；
  系统日志原先把 WHOOP 周期号、观测外部 id、嵌周期号的通知 id、StoreKit 交易号按 `.public` 记——用户分享的 sysdiagnose 与诊断报告一样
  离开手机。本线的文件里改了：`SettlementCoordinator`（九处周期号 → `.private(mask: .hash)`，降级原因含白天窗口 → `.private`）、
  `EngineService`（四处）、`VitalsStore`（三处外部 id）。计数、时长、429 / 5xx 的闸关秒数照旧 public。
- 备份导入经代际闸（R-P5-B15）不碰本线的限流闸：导入从不调 WHOOP，维护期间来的触发不跑、也就不发请求。
