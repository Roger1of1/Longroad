# 进度与交接

> **接手先读这里。** 本文件只写现状：做完一步（提交、合入、跑完回放、owner 做出裁定、发现阻断）就更新对应的节，**与那一步的代码放在同一个提交里**。
> 历史不留在这里：按阶段的摘要在 [CHANGELOG.md](../CHANGELOG.md)，逐任务的结论在各阶段计划，逐轮记录在 git 历史
> （2026-10-09 之前的完整版：`git show 14299a3:docs/progress.md`）。
>
> Last updated: 14 October 2026. The baseline implementation status below is historical unless amended by the research handoff.

## New research handoff for Claude (14 October 2026)

- **Read first:** [State and Energy Algorithms](plans/2026-10-14-state-energy-research-handoff.md), on `codex/state-energy-research-2026-10-14`.
- **Completed:** English scientific foundations, industry comparison, candidate F0-F4 ranking, a prospective validation protocol, and an archived nap-aware prototype with 1,201 passed structural checks across 20 nap scenarios. The handoff now also records prelaunch priorities LP1-LP6 and concrete acceptance criteria at Roger's request.
- **Pending:** production implementation, real-user future-energy evaluation, ordinal personal calibration, wearable residual comparison, and separate scene-axis mappings. The prototype is not a production change.
- **Owner intent:** comfortable presentation and coherent combinations of body, slope, spirit, and future sky; state/energy forecasting only, excluding disease prediction.
- **Next:** use the handoff's [prelaunch priorities and acceptance criteria](plans/2026-10-14-state-energy-research-handoff.md#prelaunch-priorities-and-acceptance-criteria): LP1-LP3 first, LP4 next, LP5 integration verification, and LP6 as a bounded calibration trial. Implementation remains pending; use Roger's latest instructions to determine its authorized scope.
- **Current working rules:** team/GitHub-facing content is English; explanations to Roger are plain Chinese. GitHub publication requires explicit authorization for the action. This research branch publication is authorized; a merge into `main` is not. Older Chinese-writing instructions and standing merge authorization are superseded.


## 1. 现状

- **全部合入 `main`**：阶段 1–7、4b、车道 I（只戴 Apple Watch）、阶段 6 灰盒 UI（T1–T14）、2026-10-08 的后端补完（`14299a3`），
  以及 2026-10-09 的清理与重整（文档目录分层与新文档、四个大包按功能分子目录、三条清理车道去掉死代码与重复，引擎输出不变）。
- **最近一次全量验证**（owner 的 Mac 第十二轮，工作分支 `0f06c27`，结果 `be6613d`）：`DV_SLOW_TESTS=1` 全量 3,576 条全过（比第十轮少的 10 条
  是清理时随死代码删掉的测试）、app 与 widget 零警告、UI 测试 24 条全过。第十一轮没编过：一处静态审查之后的小改误删了 `HealthKitQuerying.swift`
  的 `import os`（`OSAllocatedUnfairLock` 在 os 里，Linux 上这个文件跳过、查不出），补回后第十二轮一次全绿。
- **引擎**：ModelEngine 2.19.0、AgeEngine 3.6.0、SceneEngine 3.6.0、ActionEngine 1.2.0、Experiment 1.2.0、Insights 1.2.0。全部采纳都有预注册、
  Linux 预览与 macOS 正式回放，两者至今逐数相同；终版全量回放第 37 节两组种子硬预算全过。
- **Baseline phase work is complete.** The 14 October research handoff identifies additional state/energy forecast gaps and proposed improvements; these have not been adopted or implemented. UI decisions and release manual work remain active.

## 2. 阶段 7 与车道 I：任务结果

结论、裁定与数字在[阶段 7 计划](plans/2026-09-25-phase7-algorithms-and-data.md)与[车道 I 计划](plans/2026-09-26-phase7-lane-i-apple-only.md)的各任务节；
回放节在 [replay-results.md](replay-results.md)。

| 任务 | 结果 | 合入 | 回放节 |
|---|---|---|---|
| T1–T3 地基 | 回放实验室 A / B、Insights 包契约（R-P7-2） | `b4f744b` | 16 |
| T4 HealthKit 新读项 | 步行心率、心率恢复、轮椅、锻炼元数据、白天零步心率；只落库 | `ba91508` | — |
| T5 跨源 RHR | 个人偏移（R-P7-G10…G14）；预注册「+6 bpm 阶跃 21 天内 ≥ 80%」结构上达不到，停在收口闸（G13） | `ad0f963` | 17 |
| T6–T7 SRI、身体年龄 | 睡眠日栅格、剂量曲线；非步数活动与轮椅 | `9242bc8` | 18 |
| T8–T9 实验 | 提示与 MCAR 分析集、有效性门、四态、臂依赖停止（Experiment 1.2.0） | `3252a45` | — |
| T10–T11 急性刻度（A3） | 采纳 4-01（ModelEngine 2.15.0）；男性回到预算内，提醒精度 32.7% → 37.9% | `2bf5bc0` | 20 |
| T12 月经周期（A4） | 两次预注册都没有可行格 → 不采纳，生产留 `.legacy`（R-P7-M12、M13）；部件在 main | `881a32f`、`f81b28b` | 21、21.Q |
| T13 白天零步心率 | X2 调参不过 → 不采纳；白天辅助 z 只输出 | `f81b28b` | 33 |
| T14 协变量边缘化 | ModelEngine 2.12.0 | `f268d9f` | 19 |
| T15 标签 | 采纳 T15₀（打 CLOCK_SHIFT、FEELING_UNWELL，ModelEngine 2.17.0）；ALTITUDE 不采纳 | `11e455b` | 31 |
| T16 坡度档滞回 | m = 0.1、n = 1（ModelEngine 2.13.0） | `9dea04c` | 22 |
| T17 长期层推断 | HAC / GLS 约束全不过 → 保留 C0 | `f81b28b` | 32 |
| T18 心肺通道 | 步行心率、心率恢复进长期层与周报（ModelEngine 2.18.0） | `11e455b` | 34 |
| T19★ T22 T23 数据产品 | `DailyReport` 单一真相、感觉打卡与一致率、图表序列与样式契约 | `3825b19` | — |
| T20 准备度解释 | 按偏离排的至多三个因素（R-P7-E40…E44） | `881a32f` | — |
| T21 有点不对劲 | 第二次口径采纳 θ 2.75 · 任意通道 · 门不算（Insights 1.1.0，R-P7-E46）；possible 只让画面变阴 | `f81b28b` | 30、30b |
| T24–T25 周报 v2、导出、行为关联 | 行为关联 q ≤ 0.05（R-P7-E34） | `881a32f` | 28 |
| T26 精神预报 | 两过程预报与命中率记分卡（SceneEngine 3.5.0，R-P7-F1…F6） | `881a32f` | — |
| T27 动作引擎 1.2.0 | A 采纳对照 28 天基线、C 改提前上床、W 新来源 | `11e455b` | — |
| T28 收口 | 终版回放两组种子硬预算全过（R-P7-H12）；十二周端到端 6 条；规格附录 A 与实机清单同步 | `dff2112`、`dc39d56` | 37 |
| T29–T32 Apple 夜 | 实验室测量层、Apple 夜组装、HealthKit 夜间读项、夜间来源（R-P7-I10） | `421be57`、`d2971c1`、`6eff311`、`6bb034a`、`1565e9a` | 23 |
| T33a–d Apple 引擎结构 | 2.14.0 按设备的结构（R-P7-I21）；消融诊断：差距在测量层；呼吸率门维持现行；L1 负荷列（2.19.0，R-P7-I24） | `6476169`、`1afb242`、`a1b52b8` | 24–26、36 |
| T34 生殖健康读取 | 只在月经锚定规则下生效：生产 `.legacy` 时不申请、不读（R-P7-I4） | `f81b28b` | — |
| T35 来源中立 | 报告、睡眠需求、图表与 HRV 质量按夜间来源；年龄 `dataNotes` 标来源随 UI 定 | `6476169` 起 | — |
| T36 没有结算也画 | 线稿态 | `6476169` | — |
| T37 Apple 复验 | 两部分都过：两种来源共用 T11 之后的全部采纳值（R-P7-I23） | `2bf5bc0`、`a1b52b8` | 27、35 |
| T38 旧表 SDNN 坡度 | f 0.20 · g 1（ModelEngine 2.16.0） | `f81b28b` | 29 |

## 3. 仍有效的 owner 裁定

计划里的裁定表（R-P7-1…、R-P7-I9…I18 等）照旧有效；下面是只记在这里的。

| # | 问题 | 裁定 |
|---|---|---|
| R-P7-I1 | 支持只戴 Apple Watch 的用户吗 | **支持**（车道 I）。已预注册的任务不改预注册，由车道 I 在 Apple 人群上复验，过不了预算的参数按来源分设 |
| R-P7-I2 | 单持用户夜里不戴表 | 要求戴表睡觉（引导页讲明）；没戴的夜按缺失；白天项照常 |
| R-P7-I3 | 健康 app 性别没填或选「其他」 | 维持现状：不建档案，提示去健康 app 设置 |
| R-P7-I4 | 妊娠、哺乳、激素避孕 | 读 HealthKit 生殖健康三类：只在本机、不落库（只进引擎快照）、不进导出与诊断、只对女性档案请求 |
| R-P7-I5 | 男女差异的误报预算 | 已预注册的不改；按性别的约束只进车道 I 的预注册；其余回放按性别分开报告 |
| R-P7-I6 | 旧款手表缺传感器 | 缺哪个就只关哪个通道 |
| R-P7-I7 | Historical permission to publish merges into `main` | **Superseded on 14 October 2026:** GitHub publication and merges require Roger's explicit authorization for the action. |
| R-P7-I8 | macOS 才能编的包与回放数字怎么验证 | 原为 GitHub Actions macOS；2026-10-02 起 runner 不可用，**改由 owner 的 Mac 跑 `tools/mac-close-out.sh`**（B6） |
| R-P7-I19 | 车道 I 开放问题 Q-I1…Q-I3 | 按推荐缺省：旧表 SDNN 先在实验室验、过预注册才用；一个档案一个夜间来源、不按夜混；对外描述为「Apple Watch 即可，WHOOP 可选」 |
| R-P7-I20 | T33 的按性别约束碰上 WHOOP 口径自己已超预算 | 对 Apple 的那一项约束改为「不高于同性别 WHOOP 值」，其余照硬预算（WHOOP 男性超额已由 T11 解决） |
| R-P7-I21 | T33a 健全性检查 (ii) 差 1 个百分点 | 事后修订、如实记录：加 (ii′)「入滤波的夜 ÷ 戴表的夜 ≥ 85%」，(ii) 或 (ii′) 过即可；预算与留出不动 |
| R-P7-I22 | 产品取向（UI 不要严密的数字，要趋势预测与大体提醒） | ① 推送精度与检出延迟是产品指标，触发推送的选参加精度护栏（不低于现行）；② 只推高把握的，低把握的只让画面变阴；③ 优先预报记分卡、准备度解释、行为归因与周报；④ T38 提前；⑤ 只影响画面的参数放宽预注册（写明依据、留出照跑），触发推送或通知的参数照旧先预注册；⑥ 负荷列、长期层细调排后 |
| R-P7-I23 | T37 第二部分怎么复验 | 车道 I 计划 T37「第二部分」：按性别硬预算、T16 生产 (m, n) 对 Apple、T21 生产设置的 possible 与 likely；两组种子都过则共用 |
| R-P7-I24 | T33b 执行口径 | 车道 I 计划 T33「T33b 执行口径」：活动能量进 `aw-` 行的 strain 槽、Apple 回归块三列、L∅ / L0 / L1 判定 |
| R-P7-I25 | Apple 夜的 HRV 质量 | 当夜 RMSSD 样本 < 3 → reduced；读不到样本数不降；WHOOP 的夜不看（Insights 1.2.0） |
| R-P7-H12 | T28 终版回放怎么判 | 阶段 7 计划 T28「执行口径」：`--final` 四段写第 37 节，硬预算逐条勾，不选参 |
| 2026-10-07 | WHOOP API 条款（B4） | WHOOP 书面许可（选项 A）；书面答复由 owner 存档，审核问到时附上。架构不改。选项记录在 [history/b4-whoop-terms-decision.md](history/b4-whoop-terms-decision.md) |
| 2026-10-07 | UI 设计 | 另开会话与 owner 讨论 UI（只讨论与记录、不写代码），决定记在分支 `claude/ui-design-discussion` 的 `docs/specs/ui-design-decisions.md`（D-UI-1…9）；全屏样稿 `docs/specs/ui-mocks/`，实施交接 `docs/plans/2026-10-09-ui-notebook-handoff.md`。动 UI 前先读 |
| 2026-10-08 | 第三方 SDK | **不接任何第三方统计、崩溃收集、广告或外部 SDK**：隐私标签一直是「不收集数据」。崩溃与耗电只用系统自带的（Organizer、MetricKit 只存本机）。守门 `ThirdPartyDependencyGuardTests` |
| 2026-10-08 | 最低系统 | 留 iOS 26，升 Xcode 27 也不改；iOS 27 的功能按系统版本开关 |
| 2026-10-08 | WHOOP 总开关 | 要一个彻底关掉 WHOOP 的开关以防变卦，排在后面（草案见第 5 节） |

## 4. 阻断与风险

| # | 项 | 状态 |
|---|---|---|
| B1 | Mac 上中断的车道未推送 | 已解除（2026-09-26 推送、全部接续合入） |
| B2 | 云端没有 Swift 工具链 | 有替代：`tools/linux-check/`（mirror.gcr.io 的官方镜像层）。Linux 上能编、跑的范围见 [architecture.md](architecture.md) 第 7 节；最近一次全量 2,108 条，只红已知的约 16 条按位指纹 |
| B3 | 回放数字的平台差异 | 已定：Linux 与 macOS 的数学库末位可能不同，写进 `replay-results.md` 的数字与合入验证一律在 macOS 上跑；Linux 只做预览 |
| B4 | WHOOP API 条款（缓存期限） | 已解除（2026-10-07，书面许可） |
| B5 | WHOOP 应用审批（10 人上限） | 已解除（2026-10-08） |
| B6 | GitHub Actions 的 macOS runner 起不来 | 2026-10-02 起（run #53、#54 都没分到 runner，多半是花费上限）。**现行流程是 owner 的 Mac**（第 6 节）。owner 有空可在 GitHub Settings → Billing and plans 看 Actions 用量；恢复后 `macos-verify.yml` 照旧可用 |

## 5. 下一步

1. **State/energy research follow-up:** read the [new handoff](plans/2026-10-14-state-energy-research-handoff.md). Research and structural prototype are complete; implementation and real-user validation remain pending. Preserve the separate UI work below.
2. **UI 定稿**（UI 会话）：美术（人手绘，替换占位渲染器，接缝 R-P6-6 不变）与版式；D-UI-8 修订了规格 10.6「无数字原则」的适用范围；D-UI-9 定了 app 外框的 Field Notebook 风格，全屏样稿已出（`docs/specs/ui-mocks/`）。
   下一步：另开实施会话按交接说明（`docs/plans/2026-10-09-ui-notebook-handoff.md`）把灰盒 UI 整体替换，开工前先问完其中第 3 节的未决问题；「我的感觉」入口位置随定稿；折叠屏（iPhone Duo，内屏约 1.4:1）画布与安全区在画师动笔前定。
3. **上架的人工项**（[release/app-store-submission.md](release/app-store-submission.md) 第 8 节）：隐私政策托管并填 `AppCoreConstants.Links.privacyPolicy`、
   App Store Connect、实机清单第 43–54 项（第 52 项上架前必过）、演示视频、上架截图、出口合规。
4. **owner 待定**：
   - 首发版本号：`VERSION` 现在是 3.0.0，文档都按 1.0 写；要上 1.0.0 就在上架前改 `VERSION`（会改设置页 About 显示的版本）。
   - 跨源「偏移不寻常」要不要在设置里提示（现在只在 shifted 时提示）。
   - WHOOP 一键登录：等 WHOOP 答 PKCE 公共客户端还是登录中继（R-P6-7）。
   - WHOOP 总开关的做法（草案：编译期常量，不做远程开关；关掉的那一版首启迁移——夜间来源改 Apple Watch、按条款删 WHOOP 原始记录、
     引导与设置不出 WHOOP、给本人一句说明；做之前再与 owner 过一遍）。
   - 年龄 `dataNotes` 标来源的形状（随 UI）。
   - Apple 开发者会员怎么用（TestFlight、Xcode Cloud、技术支持与 App Review 预约）。
   - 远端旧分支：`mac/*` 里已合入的 17 条可删；`mac/br/p7-menstrual-on-212`（被取代）与 `mac/wt/main`（Mac 的 SDD 账本快照）先打 tag 再删或留着。
5. **Xcode 27 升级**：[release/xcode27-upgrade-and-energy.md](release/xcode27-upgrade-and-energy.md)（升完全量跑一遍；两段 iOS 27 代码第一次被编译器编到）。
6. **候选（要新预注册才做）**：急性层「近 2 夜合并 z ≥ 2」（第 26 节：三项略好、检出只多 0.9 点，平局线内未采纳）。

## 6. Mac 验证

```sh
cd ~/Longroad && git pull && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

- 合入 `main` 前带 `--slow`（全量约 15 分钟）；要回放时去掉 `--skip-replay`（终版四段约 30–40 分钟）。整轮约 40 分钟。
- 结果作为一条提交推回工作分支：测试摘要、失败行、编译错误与警告在提交信息里，截图在 `docs/ui-screenshots/`（每轮换掉上一轮的）。
- 链接失败时脚本留下链接器原话、`swift package clean` 后重编一次（第八、九轮：增量构建留下了引用旧初始化器的产物）。
- 无障碍审计的规则与豁免写在 `UITests/AccessibilityAuditTests.swift` 的类型注释里；文字对比度报失败时按元素截图的实测像素复核。
- owner 的 Mac：Mac mini、macOS 15.7、Xcode 26.3。

## 7. 有意的偏差与已知的小缺口（别当成 bug）

- **夜间来源**：`AppleNightlyReader` 直接实现 `WhoopReading` / `WhoopBackfillReading`，结算、回填、引擎服务不分来源（WHOOP 路径逐位不变）；
  夜间来源现算、不落盘（R-P7-I10）。已有 Apple 历史的人再连 WHOOP 不会自动换来源（有意），要在设置里换。
- **Apple 用户的准备度解释**：「昨天的负荷」是活动能量千卡数（无单位、按人的范围比），UI 定稿时标单位。
- **没有结算时**字幕沿用「等今晨数据」句，没有专门的「第一晚」文案（UI 定）。
- **详情层（图表与报告详情）还没有视图**，读口 `InsightsPort` 已接好；视图接上时一并补这几处输入（2026-10-09 清理时查到，都不影响场景屏与推送）：
  生产的 `SeriesInputs` 没填 `activityEquivalents`、`userTagged`、`reproductivePauses`、`experimentLocks`、`appleDeviceChanges`（图表少这几类标注）；
  `vo2SampleSD` 恒为常数 1.2、不是个人的 SD；`DataNoteKind.vo2HeatExcluded` 与 `.zeroStepHeartRateUnavailable` 没有产出方；
  SpO₂ 图表的带仍用 Insights 自己的滞后 MAD 规则，不是 T11 引擎的辅助基线。
- **回放 CLI 的坑**：`--preset smoke --output docs/replay-results.md` 会写进冻结的第 22 节、`--preset rf3 --output` 会覆盖冻结的第 15 节、
  `--acute-grid` 把 `--preset holdout` 当 full——写正式数字时只用各节节首写着的命令。
