# 阶段 5 · B 线：一次性购买的权益与用户数据权利（purchase-rights）

> **2026-09-25 注（阶段 6 计划裁定 R-P6-33，产品改名 Longroad）**：本计划里的反向域名标识符已直接替换为改名后的值（`com.thinkspace.dualvitals…` → `com.longroad.app…`，App Group `group.com.longroad.app`）；其余文字是历史记录，原样保留。

**目标**：美区 App Store，$8.99 一次性解锁 + $0 的 14 天试用（非消耗型，规格指南 3.1.1 允许的非订阅 app 限时免费试用）；
试用到期、退款后锁定（呈现锁、WHOOP 拉取与引擎暂停）；解锁后自动补齐锁定期间的数据。数据权利：断开 WHOOP（撤销 + 删凭据 + 可选删
WHOOP 数据）、删除全部数据；两者都经代际闸先停流水线、可断点续做（墓碑）。

**依赖边界**：纯逻辑全在 AppCore（`Entitlement*`、`DataErasure*`），不 import StoreKit / UserNotifications / ActivityKit /
BackgroundTasks / WidgetKit；StoreKit 与系统清理的适配器在 app target（`App/Adapters/`）。WHOOP 撤销在 WhoopClient 新文件。
组件只读 App Group 里的访问缓存（WidgetCore 新文件）。共享文件只做接线级的小改（`PipelineGate`、`TriggerHub`、`AppEnvironment`、
`BackfillService` 各一处入口；`SettlementCoordinator` 不动）。

## 1. 权益状态机（`EntitlementPolicy`，纯函数）

输入：`[EntitlementTransaction]`（适配器把 `Transaction.all` 的每个 `VerificationResult` 映射成值：商品、购买时刻、撤销时刻、所有权、
**是否已验证**、签名时刻）+ 此刻 + 可信时间下限。输出 `EntitlementState`：

| 状态 | 条件（按优先级自上而下） | 流水线 |
|---|---|---|
| `.unlocked` | 有已验证、未撤销的解锁交易 | 放行 |
| `.trialActive(until:)` | 最早一笔已验证、本人购买的试用交易 `purchaseDate + 14×86 400 s` 之后，且有未撤销的试用交易 | 放行 |
| `.revoked(at:)` | 没有访问，但有已验证交易被撤销（退款、家庭共享移除） | 锁 |
| `.trialExpired(endedAt:)` | 用过试用、窗口已过 | 锁 |
| `.trialAvailable` | 什么都没有 | 锁 |

- 只有 `.verified` 算数：未验证的交易既不给权益、也不算撤销（R-P5-B4）。
- 试用时钟从**第一次**已验证的试用购买起算（跨重装：`Transaction.all` 里一直在；撤销后重买不重置）。
- 有效时刻 = max(设备时刻, 可信下限)（R-P5-B2）。

## 2. 裁定

| 编号 | 问题 | 裁定 | 理由 |
|---|---|---|---|
| R-P5-B1 | 家庭共享 | App Store Connect 里两件商品都**不开**家庭共享；代码对解锁接受 `.familyShared`（将来在 ASC 打开时不用改代码），试用只认 `.purchased` | ASC 的家庭共享一旦打开不能关，先关着可逆；WHOOP 审批前全 app 只有 10 名成员名额、全 app 共用每日 10 000 次请求，家庭成员各自消耗名额与请求却不带来收入。试用若可共享，组织者一点开始，全家的 14 天一起走完 |
| R-P5-B2 | 回拨设备时钟延长试用 | 防：有效时刻 = max(此刻, 本机见过的最晚时刻, 已验证交易的最晚签名时刻, `AppTransaction` 的签名时刻)；「最晚时刻」存 App Group（本机、不导出、删除全部数据时一并删） | 只影响试用（解锁与时间无关）。代价：把时钟往后拨过再拨回的人会少掉一段免费试用——同样的操作也会让 WHOOP 令牌过期、结算错位，不是正常使用路径 |
| R-P5-B3 | 哪些状态放行 | 只有 `.unlocked`、`.trialActive`。**`.trialAvailable` 也锁**：免费使用的唯一入口是显式开始试用（UI 阶段把「开始 14 天免费试用」放在引导最前面） | 不开试用就能用 = 试用形同虚设；锁定只停流水线，不挡引导里的授权与连接 WHOOP |
| R-P5-B4 | 退款 / 撤销 | `revocationDate != nil` 的交易不给权益；解锁被退款但试用还在窗口内 → 仍是 `.trialActive`（试用是独立的免费商品） | 按「当作没买过」处理最公平；退款不能用来延长试用（试用时钟不重置） |
| R-P5-B5 | 锁定时停什么 | 闸口统一在 `PipelineGate` 的**准入**（`installAdmission`）：触发 2 / 3、睡眠观察者的结算、触发 4、首次回填（含组合根里没有中枢时的那条回填路径，改为经闸）一律不跑；**HealthKit 驱动的场景刷新（步数 / 心率 / 锻炼观察者）也停**；HealthKit 观察者照样注册（完成回调照调，重新注册的代价大）；BG 刷新请求在锁定时取消、解锁时重新提交，锁定时的 BG 唤醒不再续链 | WHOOP 每日 10 000 次是全 app 共用；锁定用户不该消耗它、也不该继续囤 WHOOP 数据。HealthKit 读是本机的，但呈现已锁，算了也没人看，还耗电；恢复时有回填补 |
| R-P5-B6 | 锁定时的呈现 | App Group 键 `entitlement.access`（JSON：`access` = unlocked / trial / locked，`trialEndsAt`）；组件读到锁定给线稿占位并带 `isLocked = true`（不打开库、绝不显示上次的场景），试用中的时间线截到 `trialEndsAt`、那一刻换成锁定条目；app 屏读 `AppEnvironment.entitlement`；锁定转换时撤掉**未发出**的通知（结算不跑，不会有新的）；锁定时不能开始新的专注会话（组件按钮与快捷指令），进行中的可以结束、自评 | 画法留给 UI 阶段；标志只放在组件已经在读的路径上 |
| R-P5-B7 | 解锁后的补齐 | 锁定 ≥ 24 h 后转为放行：把**已完成**的首次回填重新打开（`BackfillService.rearm()`），窗口 = [min(now − 90 d, 库里最新周期开始 − 48 h), now)，下限 now − 93 d；回填未完成时不动它。之后是现成的机制：回填完成前挡住追赶、完成后全量重放并按 `.backfill` 重结算。锁定 < 24 h 走日常路径与追赶（与「某天没解锁手机」同一情形）。超过 90 天的缺口交给引擎的缺口与占位行 | 日常追赶只补 14 天内、每天 6 次的 recovery，补不齐更长的缺口；回填按范围拉 recovery（4 页 90 天）。窗口往前多拉到锁定开始时那个进行中周期的 48 小时之前：否则锁定整 90 天时那个周期永远停在「进行中」 |
| R-P5-B8 | 持久化 | StoreKit 是唯一真相；`entitlement.access`（组件用、冷启动的提示）、最晚时刻、`lockedSince` 都在 App Group，都能重算或只在本机有意义，**不进加密备份**（`AppStateBackup` 不列它们） | 规格 11.1：备份只带重放不出来的状态 |
| R-P5-B9 | 断开 WHOOP | 先经闸停流水线；有令牌时尽力调 `DELETE /v2/user/access`（WHOOP v2「Revoke User OAuth Access」，204，10 秒超时，失败只记日志）；再删 Keychain 令牌与 client ID / secret（已有）；两种模式 `keepHistory` / `deleteWhoopData`。设置页原来的「断开」= `keepHistory` | 撤销要用令牌，必须在删令牌之前；撤销失败不能挡住本机删除 |
| R-P5-B10 | `deleteWhoopData` 删什么 | 删：WHOOP 原始观测（cycle、sleep、recovery、whoopWorkout、遗留的 workout）；Apple 日聚合（键是 WHOOP 周期号、窗口由 WHOOP 睡眠定，重连后回填按 HealthKit 重聚合）；全部引擎状态行（快照、检查点、校准备忘、年龄与体型、假日表、回填进度、重授权标志）；全部结算；全部场景快照；journal 标签（WHOOP 导出的内容）；事件表除 `experimentLifecycle` 以外的全部事件；App Group 里由它们算出的缓存（精神预报个人参数、派生触发校准、本周周动作、预约中的周报、通知层、年龄行标志、HR_base 缓存）；未发出与已送达的通知（正文由 WHOOP 数据算出）。**留**：专注会话、实验单元（本人的活动与随机化日志，结局是 Apple Watch 心率与自评；里面冻结的当时的状态档不是「会被重算的派生状态」，改写它会破坏随机化日志的不可变性）、实验生命周期（已定案的因子）、档案项、偏好、引擎种子、WHOOP 请求计数、活动识别 | 按任务给的判据：WHOOP 来源 + 由它算出、以后会重算的状态全删；本人产生的记录与 HealthKit 的留 |
| R-P5-B11 | 删除全部数据 | 库里 8 张表逐行删（一次 `save`，原子）、App Group 整个 defaults 域、Keychain 全部三项、app 临时目录里导出过的 `.dvbackup`、未发出与已送达的通知、全部 Live Activity（立即撤下）、全部 BG 请求、组件 reload；然后组合根的内存状态回到首启（签发新的一代让旧中枢全部失效、档案 / 引擎 / 中枢清空、HealthKit 就绪闸复位、偏好重读 → 引导），下一次建引擎生成新种子。**不碰**：苹果健康里的数据、WHOOP 账户里的数据、Apple 那边的购买记录（恢复购买照样拿回解锁；试用不会重新可用）、系统层的 HealthKit / 通知授权（只能用户在系统设置里改）。加密导出是另一个显式动作，删除前不自动导出 | 库开着时不删文件（SwiftData 的容器在用），逐行删 + 覆盖同一条代码路径的崩溃续做 |
| R-P5-B12 | 崩溃安全 | 墓碑在 app 私有的 `UserDefaults.standard`（不在 App Group：删全部数据时不会把它自己一并删掉；删 app 时随之删除），**先写墓碑、再动任何东西**；墓碑在时准入一律拒绝；每一步幂等；下次启动组合根建好后先续做完再放行。流水线排空有上限（`handoverTimeout`）：没排空也照删，等在飞的做完再删一遍才清墓碑 | 被杀在任何一步之后，续做的结果与一次做完逐项相同（测试逐步模拟） |
| R-P5-B13 | 删 app 后的 Keychain | iOS 删 app 不删 Keychain 项：隐私政策「删除 app 即删除全部数据」对 WHOOP 凭据不成立。首启（App Group 里没有安装标记、且引导没走完）先把残留的 WHOOP Keychain 项删掉再写标记 | 残留凭据只有同一开发者的同一 app 读得到，但承诺要与代码一致；政策加一句说明（见第 4 节） |
| R-P5-B14 | 开发机 | DEBUG 构建不带 `-DVEntitlement storekit` 启动时按已解锁（Roger 的个人团队设备没有 App Store Connect 商品，锁住等于停掉真实数据核对）；DualVitals scheme 的运行参数带 `-DVEntitlement storekit`，从 Xcode 运行即走本地 StoreKit 配置的真流程；另有 `unlocked` / `locked` 两个值给 UI 阶段直达。Release 编译不进这段 | 只在 DEBUG；Release 永远只认 StoreKit |
| R-P5-B15 | 备份导入（与 journal 导入）与流水线、删除、权益锁定 | 解密之后的全部写入（表 → App Group 写回 → 组合根重建 → 整段重放）经闸的**本机维护**（`PipelineGate.performLocalMaintenance`，`BackupImport`）：**独占**——登记后不再发任何通行证（进入答 `.maintenance`，等交接的进入就地拒绝），先等全部在飞的通行证（每一代、含持有的限时任务）交还，上限 `handoverTimeout`，到时拒绝（`pipelinesBusy`）、绝不重叠；维护之间先来先办；删除的排空等它做完；墓碑在时拒绝（`erasurePending`；登记前、登记后、开跑前三次同步判定），一步不写。**权益锁定不拦**：维护有自己的准入（`installLocalMaintenanceAdmission`，组合根只装「没有删除在做」），流水线的准入一个字不改。维护交还之后组合根走一次触发 2（锁定时照旧被准入挡住）。解密（PBKDF2）在维护之外 | 导入是本人的本机操作、从不调 WHOOP。锁定时拒绝它只会让解锁那一刻引擎状态是旧的（种子、档案项、导入的观测都没重放）；允许它不产出呈现（结算、场景、通知都在准入之后），解锁后引擎状态与未锁定时导入的逐字节相同（测试）。独占而不是「拿一张本代通行证」：同一代的通行证互不排斥，挡不住后台结算、引擎续跑与导入交错写快照与检查点；导入中途写回档案项还会重建一代。维护期间来的触发不等而是不跑：导入之后的那次触发 2 补上 |
| R-P5-B16 | 不经闸的场景写入与删除（「断开 WHOOP 并删除数据」时结束会话） | 数据删除的写入栅栏 `ErasureWriteFence`（乐观并发）：场景服务每个会写的入口在读任何东西之前取票；场景快照的判定在 `VitalsStore` 的 actor 上紧挨着写（`saveSceneSnapshot(_:admittedBy:)`，与 purge 全序），HR_base 缓存的判定与写在栅栏的锁里（与删除开始互斥）；删数据的删除开始与结束各推进一次纪元，墓碑里有删数据的请求时一律拒绝。票失效 → 不写、不 reload（`AppCoreError.erasureFenced`），会话本身照常收尾。保留历史的断开不删行，不推进 | 全部写入路径（`SceneService.writeSnapshot` 的调用方）：经闸的——结算后刷新、触发 2 / 3 / 4、步数 / 心率 / 锻炼观察者、回填重结算、中枢里的会话兜底；**不经闸的**——专注会话开始 / 结束 / 自评 / 兜底（app 屏、快捷指令、Live Activity 与组件按钮）、组件按钮补写、调试页手动结算（DEBUG）。选栅栏，不选「每次写都拿通行证」：会话写入锁定时也要做（R-P5-B6），不能等代际交接（30 s）或导入；也不选「删除末尾再清一遍快照」：读了旧结算的那次写可以落在删除整个做完之后（没有令牌的 WHOOP 删除只要几毫秒），末尾清一遍挡不住。删除全部数据原由 `forgetFocusSession`（排在在飞的会话操作之后）兜住，栅栏对它同样生效 |
| R-P5-B17 | 系统日志里的标识符与健康数值 | 外部签发、与账户相连的标识符一律 `privacy: .private(mask: .hash)`（同一值在日志里可按哈希对照，读不出原值）：StoreKit 交易号（原始交易号、app account token 代码里没有读）、WHOOP 周期 / 睡眠 / 锻炼号、观测的外部 id、嵌着周期号的通知 id（`acute.<周期号>`）。WHOOP 用户号与令牌从不进日志（代码里没有读用户号的路径，令牌只在 Keychain 与令牌 actor 里）。权益转换只公开种类，带的时刻（试用到期、撤销）private。健康数值与细于日的健康时刻（HR_base、识别的运动结束时刻、周更 Δ、派生触发阈值、降级原因里的白天窗口）→ `.private`。本机随机生成的（会话 UUID、实验单元号、周序号、代号）、计数、时长、枚举、HTTP 状态保持 public | 与诊断报告（R-P5-C2：不含周期号、睡眠号、WHOOP 用户号、令牌）同一口径：用户分享的 sysdiagnose 与诊断报告一样离开手机。周期号本身不含健康数值，但它是 WHOOP 服务端与这名会员相连的记录键，属于可关联的假名标识符；哈希掩码保住排查时「这几行说的是同一个周期」的用处 |

## 3. 测试清单

- `EntitlementPolicyTests`：五个状态各自的判定；未验证的试用不起算（**变异 a**）、未验证的解锁不解锁、未验证的撤销不撤销；14 天边界（差 1 秒、正好到点）；试用从第一次购买起算；家庭共享：解锁认、试用不认；解锁被撤销时试用仍在窗口 → 试用中，窗外 → 已撤销；时钟回拨被下限挡住；优先级。
- `EntitlementServiceTests`：首次载入写缓存与最晚时刻；试用到点不经 StoreKit 事件也翻成锁定并通知转换；`lockedSince` 的记与清；购买 / 恢复 / 更新流之后重算；StoreKit 读失败时退回缓存、没有缓存就锁；DEBUG 覆盖。
- `EntitlementGateTests`：锁定时触发 2 / 3、睡眠观察者、触发 4、回填、步数 / 心率 / 锻炼观察者**一次 WHOOP 请求、一次结算都没有**（**变异 b**）；解锁后照常；转换回调（锁定 → 撤通知、取消 BG、reload；解锁 → 重开回填、重新提交 BG）。
- `PipelineGateTests` 追加：准入拒绝不占通行证；排空等在飞的通行证（含通行证持有的限时任务）；排空超时返回 false；等交接的进入醒来时再查一次准入。
- `LockGapCatchUpTests`（IngestionTests，真引擎）：锁定 N ∈ {1, 7, 30, 90} 天后解锁（重开回填 → 前台结算 → 回填 → `.backfill` 重结算）的引擎快照与天天在跑的设备**逐字节相同**；对照：不重开回填、N = 30 时不同（证明重开是必要的）。`BackfillRearmTests`：未完成 / 没判定过时不动；窗口覆盖锁定前那个进行中周期；带回修订版本号。
- `VitalsStorePurgeTests`（StorageTests）：WHOOP 清除只删该删的表与事件、保留会话 / 单元 / `experimentLifecycle`；全删后 8 张表都空；两次调用结果相同；重授权标志的记忆随之失效。
- `DataErasureTests`：两种断开的范围；撤销在删令牌之前；删除全部的全部副作用；**逐步模拟被杀**（在每一步之后停下，下次启动续做）结果与一次做完相同、墓碑清掉（**变异 c**）；墓碑在时准入拒绝；排空没排完时删两遍。
- `WhoopAccessRevokerTests`：`DELETE https://api.prod.whoop.com/developer/v2/user/access` 带 Bearer；204 成功；401 / 5xx / 超时只报告不抛；未连接不发请求。
- `EntitlementAccessTests`（WidgetCoreTests）：与 AppCore 写的是同一份 JSON；锁定时加载器不开库、给 `isLocked` 占位；试用中的时间线截到 `trialEndsAt`。
- `InstallMarkerTests`：首启删残留凭据、升级（引导已走完）不删、只做一次。

## 4. 隐私政策需要补的句子（提议稿，未发布；2026-09-25 按改名 Longroad 改了产品名，R-P6-33）

现有承诺逐条核对：无服务器 ✓（撤销请求直接发给 WHOOP，与数据拉取同一条路）；数据只在手机 ✓；只有本人主动操作才导出 ✓；设置里断开 WHOOP 删除手机上的 WHOOP 凭据 ✓（现在另外请 WHOOP 撤销授权）；删除 app 即删除全部数据——Keychain 例外，已由 R-P5-B13 补上。建议补：

> **Purchases and free trial.** Longroad is a one-time purchase. The 14-day free trial and the unlock are handled entirely by Apple through the App Store. We never see your payment details or Apple ID; the app only receives Apple's signed record of which of the two products you obtained and when, and it checks that record on your phone.
>
> **Disconnecting WHOOP.** When you disconnect WHOOP in Settings, the app asks WHOOP to revoke its access to your WHOOP account and deletes the WHOOP credentials from your phone. You can keep the WHOOP history already on your phone, or choose to delete it together with everything the app calculated from it. Your focus sessions and personal experiment records stay.
>
> **Deleting your data.** Settings › Delete All Data removes everything Longroad stored on your phone, including WHOOP credentials. It does not change data in Apple Health or in your WHOOP account, and it does not cancel your App Store purchase (you can restore it). Deleting the app also deletes its data; if any WHOOP credentials remain in the iOS Keychain after the app is deleted, the app removes them the next time it is installed.
>
> **When access ends.** If the trial ends or a purchase is refunded, the app stops fetching WHOOP data and stops analysis until you unlock it; the data already on your phone stays there until you delete it.

## 5. App Store Connect 要配的（owner；商品号与显示名已按改名 Longroad 更新，R-P6-33）

| Product ID | 类型 | 价格 | 参考名 / 显示名（en-US） | 家庭共享 |
|---|---|---|---|---|
| `com.longroad.app.unlock` | Non-Consumable | $8.99（Tier 对应美区 8.99） | Full Unlock / “Unlock Longroad” | 关（R-P5-B1） |
| `com.longroad.app.trial14` | Non-Consumable | Free（$0） | 14-Day Free Trial / “14-Day Free Trial” | 关（不可开） |

另：付费开发者账号（个人团队没有 App 内购买能力）；签署付费 app 协议与税务 / 银行；两件商品的审核截图与说明（试用说明写明「14 天后需 $8.99 一次性解锁，不自动扣费」，指南 3.1.1 / 3.1.2）；隐私营养标签「购买」一项（Apple 处理，不与身份关联）。

## 6. 实施记录（2026-09-24）

落点：AppCore `EntitlementProduct` / `EntitlementTransaction` / `EntitlementState` / `EntitlementPolicy` / `EntitlementService` /
`EntitlementAccessCache` / `EntitlementTransition` / `PurchaseStoreProviding`，`DataErasureService` / `ErasureRequest` / `ErasureStep` /
`ErasureTombstone` / `SystemDataClearing` / `InstallMarker`；`PipelineGate` 加准入（`installAdmission`、`admit`、`admits`、`perform`、`drain`），
`TriggerHub` 的场景入口问准入；Ingestion `BackfillService.rearm(lockedSince:)` + `BackfillPlanner.catchUpWindowStart` + 进度行 `catchUpFloor`；
Storage `VitalsStore.purgeWhoopData` / `deleteAllRows`；WhoopClient `WhoopAccessRevoker`；WidgetCore `EntitlementAccess` + 加载器与条目的
`isLocked`；app target 的 `StoreKitPurchaseStore`、`SystemDataCleaner`、`DebugEntitlementOverride`、设置页「删除数据」一节、组合根接线；
`App/StoreKit/DualVitals.storekit` 由 DualVitals scheme 的运行动作挂上。

变异验证：(a) 状态机把未验证的交易也算上 → `EntitlementPolicyTests` 4 处红；(b) 代际闸跳过准入 → `EntitlementGateTests` 至少 3 个测试红
（结算、回填、场景、reload 全部发生）；(c) 删除开始时先清墓碑 → `DataErasureTests.resumeAfterKillAtEveryStep` 红（停在某步之后墓碑没了、
续做不发生、Keychain 与数据留着）。另核：补齐窗口不往前扩（`catchUpMaxDays = 90`）时 N = 90 的快照不同——窗口扩展是必要的。

余量（记下、不在本线做）：
- 付费墙、引导里的「开始 14 天免费试用」、锁定画面、组件与 Live Activity 的锁画法：UI 阶段（标志都已在：`AppEnvironment.entitlement`、
  `SceneWidgetEntry.isLocked`、App Group 的 `entitlement.access`）。设置页新加的「删除数据」一节与断开说明是中文占位，英文本地化归 A 线。
- 实验单元服务的种子在删除全部数据之后、下次启动之前沿用旧值（见 `resetAfterErasure` 注释；与导入备份同一类）。
- 删除 WHOOP 数据时撤掉的未发出通知里也有与 WHOOP 无关的：进行中那场专注会话的「起身走走」提醒随之撤掉（下一场会话照常排）。
- 库在删除全部数据时逐行删、不删文件（容器开着）：SQLite 的空闲页里可能还有删掉的字节，直到被复用；文件本身受数据保护、不进 iCloud 备份，
  删 app 时随 App Group 删除。
- WHOOP 条款「终止时删除全部缓存」：`deleteWhoopData` 就是执行它的机制；若 WHOOP 终止本 app 的 API 访问，需要一个远程或版本触发的入口
  （本线不做，等 WHOOP 回信与架构决定，见市场文档第 4 节）。

实机待核（进 `docs/field-validation.md` 的下一版）：本地 StoreKit 配置里开始试用 → 14 天（StoreKit 测试的加速时钟）→ 锁定 → 买解锁 →
补齐；在 Xcode 的交易管理器里退款 → `Transaction.updates` 到达 → 锁定；恢复购买；重装后试用时钟不重置；个人团队设备从主屏幕启动开发版
不被锁（R-P5-B14）；断开时 WHOOP 撤销请求返回 204（真实 client）；删除全部数据后组件立即换成占位、Live Activity 消失、引导重新出现。

## 7. 收口闸修订（2026-09-24，分支 `p5-closing`）

- **R-P5-B12 补（准入 × 排空）**：`PipelineGate.admit` 拿到通行证（记进在飞）之后**总是**再问一次准入，拒绝即交还。原先只有等过交接的
  进入才再问：准入判定会挂起（跳到权益服务的 actor），删除在这段时间里写墓碑、排空——此刻没有在飞的通行证，排空报告排完，判定带着
  墓碑之前读到的「放行」回来照发通行证，流水线在「已排空」之后开跑、删完再写回。测试 `PipelineGateAdmissionTests.admissionInFlightDuringDrainIsRefused`。
- **R-P5-B5 / B12 补（只刷场景的观察者）**：步数 / 心率 / 锻炼观察者由「只问准入」改为**拿通行证**（`TriggerHub.healthObserverFired`）。
  它们写场景快照（由结算算出的画面），原先不算在飞：删除排空不等它们，读过结算的那次刷新删完库之后才写回快照，组件就把删掉的画面
  画出来，且没有结算之后不会再被覆盖。测试 `ErasureDrainTests`。
- **R-P5-B11 修订（安装标记）**：删除全部数据清掉 App Group 之后写回安装标记（`InstallMarker.markAfterErasure`；Keychain 已由删除本身
  清掉，墓碑续做兜底）。原先删除之后同一进程里重新走引导、连上 WHOOP，引导走完之前进程被回收，下次启动按「全新安装」把刚连上的凭据
  当残留删掉。App Group 域里删完只剩这一个键（值是删除那一刻）。测试 `DataErasureTests.deleteAllKeepsInstallMarker`。
- **B11 × C 线（内存里整份写回的状态）**：`WhoopTrafficGovernor` 的状态在内存、每次变动整份写回 App Group；删除全部数据时先
  `forgetAfterErasure()`（只留此刻还关着的闸：WHOOP 对整个 app 的要求，只在内存），再清域——原先下一次变动就把删除之前的轮询时刻、
  锻炼时刻、429 的日子与计数写回，删除之前的轮询记号还让重连后的第一次结算按「刚拉过」跳过。断开 WHOOP 不动它（B10：请求计数留着）。
  诊断存档（`DiagnosticsArchive`）被 `removeAll()` 连目录删掉之后，`store` 重建目录时照样设目录级排除 iCloud 备份（原先到下次启动
  之前的 MetricKit 载荷进备份）。测试 `DataErasureTests.deleteAllForgetsWhoopTraffic` 等三条、`DiagnosticsArchiveTests.recreatedDirectoryStaysExcludedFromBackup`。
- **备份裁定补齐**：`AppStateBackup` 的「不进备份」补上 `entitlement.access` / `entitlement.highWaterMark` / `entitlement.lockedSince`、
  `install.marker`（带进备份写回到新装机会让它跳过清残留），键表测试随之补上。


## 8. 收尾（2026-09-24，分支 `p5-tail`）

- **备份导入经闸（R-P5-B15）**：原先 `importEncryptedBackup` 写表、写回 App Group、`ImportReplay` 整段重放都在闸外——与同一代的后台结算 /
  引擎续跑交错写引擎快照与检查点，删除进行中照写、删除的排空不等它。现在解密之后的一切经 `BackupImport.run` 持有一张独占的本机维护
  通行证（`PipelineGate.performLocalMaintenance`）；journal 导入同样经它（`BackupImport.journal`：删除 WHOOP 数据会删 journal 标签）。
  设置页对 `PipelineMaintenanceRefusal` 两种拒绝各给一句（删完再导入 / 稍后再试）。`TriggerHub` 的进入多一种答复 `.maintenance`（不跑）。
  测试 `LocalMaintenanceTests`（插桩的编排器与引擎：导入与结算从不同时在里面、结算进出之间库的行数不变；导入期间的前台 / 解锁 / BG /
  观察者 / 回填一个都不跑；8 种先后的并发交错；在飞的挂住 → `pipelinesBusy` 一行不写；墓碑在 → `erasurePending` 库、App Group、
  引擎都没碰；导入在飞时开始删除 → 排空等它做完；导入等排空时开始删除 → 拒绝；锁定时导入、解锁后与未锁定时导入的引擎状态逐字节相同；
  两个维护先来先办；等交接的进入被维护拒掉）。
- **不经闸的场景写入（R-P5-B16）**：先复现——结束会话的场景写入读过结算后挂住，「断开 WHOOP 并删除数据」整个做完，再放开：删除之后
  库里有一行由删掉的结算算出的快照（没有栅栏时 `ErasureWriteFenceTests` 红）；同一处的 HR_base 缓存也会写回 App Group。修法见裁定。
  测试 `ErasureWriteFenceTests`（写入落在删除做完之后 / 删除进行中（库已删、墓碑在）都丢掉；保留历史的断开照写；删除全部数据时
  `forgetFocusSession` 与栅栏一起、库里一行不剩；HR_base 缓存不写回；票的语义）。
- **R-P5-B12 补（墓碑只清自己做完的）**：做的时候墓碑被合并成更强的请求（断开进行中又点了删除全部数据、启动续做与设置页同时），原先
  做完的那次无条件清墓碑，排在后面的那次读不到墓碑、什么也不做——设置页报「已删除」，库一行没删。改为只在墓碑仍是自己那个请求时清。
  测试 `DataErasureTests.upgradedTombstoneSurvivesTheWeakerRun`。
- **日志隐私（R-P5-B17）**：改动逐条——`StoreKitPurchaseStore` 更新流的交易号；`EntitlementService` 权益转换（种类公开、时刻 private）；
  `UserNotificationScheduler` 预约失败的通知 id；`NotificationCoordinator` 反馈的通知 id、急性通知 id ×2、最新结算周期、红夜周期 ×2、
  解不开的 engineRun 周期；`ActionService` 最新结算周期、今天的动作的周期、解不开的 engineRun 周期、派生触发阈值 θ₂ / m₃（→ private）；
  `ActionService+Adoption` 采纳的周期；`ActionEventLog` 三处解不开事件的周期；`ImportReplay` 重放到的周期；`EngineService` 不在库里的周期、
  全量重放 / 检查点续跑到的周期、补登换设备落在的周期；`SettlementCoordinator` 九处周期号、降级原因（含白天窗口 → private）；
  `VitalsStore` 三处观测外部 id；`SceneService` 识别的运动结束时刻与 HR_base 值（→ private）；`AgeService` 周更 Δ（→ private）。
  其余 `.public` 逐条核过：计数、时长、枚举、HTTP 状态、Keychain 账户名、BG 标识符、代号、会话 UUID 与实验单元号（本机随机）。

变异验证（每条单独打上、跑对应 suite、再还原）：(1) 维护不等在飞的通行证 → `LocalMaintenanceTests` 5 个测试红；(2) 进入不理会维护
（`takePass`、`admit` 的复查、等交接的唤醒、`admits` 四处一起去掉）→ 3 个红（只去掉 `takePass` 那一处时不红：`admit` 拿到通行证之后的
复查兜住，记为冗余防线）；(3) 维护不问删除 → 2 个红；(4) 维护也认权益 → 锁定导入的测试红；(5) 排空不等维护 → 1 个红；
(6) 场景快照不经栅栏（原先的行为）→ 删数据的断开那一例红（复现）；(7) HR_base 缓存不经栅栏 → 1 个红；(8) 删除结束不推进纪元 →
票的语义测试红；(9) 删除开始不推进纪元 → 「删除进行中落下」那一例红；(10) 无条件清墓碑 → 合并墓碑的测试红。

余量：调试页（DEBUG）的「手动结算」直接调编排器与场景服务、不经闸（只在调试构建；场景写入已受栅栏约束）。栅栏之外，不经闸的会话写入
在删除之后仍可能落一条 `focusSession` / `sceneReload` 事件（挂着删除之前的周期号字符串）：它们记的是此刻发生的事（会话结束、组件
reload），不是删掉的内容的写回；删除全部数据时由 `forgetFocusSession` 兜住。

## 9. Three tiers on StoreKit 2 (20 November 2026)

Roger's pricing baseline (CLAUDE.md, "Pricing baseline") replaces the two non-consumables of sections 1 and 5: a **yearly**
subscription (`com.longroad.app.yearly`, $39.99, Apple's introductory offer of two weeks free, renewing automatically), a
**monthly** subscription (`com.longroad.app.monthly`, $7.99) in the same group, and a **lifetime** non-consumable that keeps the
unlock's ID (`com.longroad.app.unlock`, $99.99, $59.99 early-bird for three months). `com.longroad.app.trial14` is retired; nobody
had bought either product, so nothing is migrated. What was built and checked:
[2026-11-20-pricing-storekit-implementation.md](2026-11-20-pricing-storekit-implementation.md); what to create in App Store
Connect: `docs/release/app-store-submission.md`, section 2. Section 1's table, section 5 and the product names in section 4 are
history from here on.

**The states now** (`EntitlementPolicy`, still a pure function with every time injected):

| State | Holds when (top down) | Pipelines |
|---|---|---|
| `.unlocked` | a verified, unrevoked lifetime purchase (and the purchase-free build) | admitted |
| `.subscribed(_)` | a verified, unrevoked yearly or monthly period whose end is after the effective time (its free trial or paid), or Apple's billing grace period from a verified status | admitted |
| `.revoked(at:)` | no access, and the latest refund is later than the end of the latest period | locked |
| `.expired(endedAt:wasTrial:)` | no access, and a period ended (the trial, or a paid period; billing retry after the grace period too) | locked |
| `.neverSubscribed` | nothing bought | locked |

**The rulings, as they stand now:**

- **R-P5-B1 (Family Sharing), revised:** off for all three products in App Store Connect, and **not honoured in code for any of
  them** (the lifetime no longer accepts `.familyShared`; before, the unlock did, the trial did not). Honouring it later is a
  policy line plus the App Store Connect switch, which cannot be turned off again.
- **R-P5-B2 (clock rollback):** unchanged, and now also guards subscription periods. The floor adds the verified renewal info's
  signed date.
- **R-P5-B3 (what admits):** `.unlocked` and `.subscribed`; `.neverSubscribed` locks as `.trialAvailable` did. The way in is the
  yearly plan's free trial (Apple's sheet) or any plan.
- **R-P5-B4 (refunds):** a refunded period or lifetime gives nothing; the reason shown is whichever came last, the refund or the
  end of a period. A transaction replaced by an upgrade (`isUpgraded`) is neither access nor a refund. The trial is Apple's
  introductory offer, so "refunds cannot extend the trial" is Apple's eligibility rule now (once per group per Apple Account).
- **New: billing grace period.** Turned on in App Store Connect; the app keeps access to the grace end that a verified
  `Product.SubscriptionInfo.Status` reports, then locks as expired.
- **New: crossing the end of a period.** Every judgement is still made afresh at the effective time, so a period that ends locks
  at the next ask without a StoreKit event. Because a subscription usually renews at that moment, the first ask after the end of
  the access last reported re-reads the store once (bounded) before judging, and locks only if no renewal is there.
- **R-P5-B6 (the widget), extended:** the access cache carries `access` (`unlocked` / `subscribed` / `locked`), `expiresAt` (the
  access end) and `renews`. The widget locks itself at `expiresAt` only for a plan that does not renew (auto-renew off, or in a
  billing grace period); a renewing plan stays drawn until the app, the next time it runs, rereads StoreKit and rewrites the cache.
  A cache written before the three tiers no longer decodes and counts as none.
- **R-P5-B7, B8 (catch-up, persistence):** unchanged; the lock start is the end of the period or the refund.
- **R-P5-B14 (DEBUG):** `-DVEntitlement locked` reports a trial that ended; `storekit` runs the local configuration, which now has
  the subscription group, the 2-week free introductory offer and the billing grace period on.

What the app can no longer promise and the copy no longer says: "no payment information is needed" and "nothing is charged
automatically". The trial renews into the yearly price, which onboarding, the paywall, the privacy policy and the support page say
before anyone starts it.
