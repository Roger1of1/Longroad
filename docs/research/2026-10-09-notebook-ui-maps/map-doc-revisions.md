# Map: documents, copy and tests that change with the owner's 12 answers and the Field Notebook redesign

> Read-only survey of `/home/user/Longroad` at `6e8b368` (branch `claude/gifted-ride-wodtmy`, 2026-10-09).
> Inputs: `docs/plans/2026-10-09-ui-notebook-handoff.md`, `docs/specs/ui-design-decisions.md` (D-UI-8, D-UI-9),
> the owner's answers in `scratchpad/notebook/decisions.md` (referred to as **A1…A12** below; they override the mocks).
> Sibling maps cover overlapping ground. This file focuses on **where the text lives, what it says now, and what it should say**:
> `map-code-inventory.md` (views, IDs, guards), `map-ports-coverage.md` (readouts → ports, early-estimate port),
> `map-mock-*.md` (mock texts). Cross-references are given where a finding is shared.
>
> Line numbers are 1-based at the commit above. Proposed doc text is in Chinese because docs must be Chinese (CLAUDE.md).
> Proposed UI copy gives en + zh-Hans.

---

## 0. How to amend (conventions found in the repo)

- **Plans are records.** Don't rewrite a superseded ruling. Annotate it in place, as the phase-6 plan already does for R-P6-37
  (`docs/plans/2026-09-24-phase6-graybox-ui.md:1319` "**作废**：…"). Suggested form: append to the ruling's cell
  `**作废（D-UI-10 第 N 条，2026-10-09）**：<一句取代的做法>` or `**修订（…）**：…`.
- **Spec is the single source of truth** (CLAUDE.md). `ui-design-decisions.md` line 4 says newer D-UI entries win over the spec and the spec is synced
  at implementation time. So: (1) record the 12 answers as a new entry **D-UI-10** first; (2) sync the spec sections in the same commit as the code
  that implements each one (CLAUDE.md "每完成一步…更新 progress.md，与那一步的代码同一个提交").
- **Catalog edits only through `tools/strings.py`** (`add` / `remove`, then `format`). `UIStringCatalogTests` fails on dead keys, so a key must be
  removed in the same commit that deletes its last use.
- **`PrivacyPolicyContent` ≡ `docs/privacy-policy.md`**, checked word for word by `Tests/AppCoreTests/PrivacyPolicyContentTests.swift`. No change is needed
  for any of A1–A12 (see §6.1). If someone edits one, they must edit both.

---

## 1. Decision → what it touches (index)

| Ans. | Owner's answer (short) | Spec | Other docs | Copy keys / Sources copy | Tests |
|---|---|---|---|---|---|
| A1 | Only a Home **Start focus** button, kind chosen by current state (same as the widget button). No tap-to-read, no double-tap-to-exercise. Turns into **End focus** in place | §10.5 L872–879, L887; §10.6 L993, L996; §10.2 L750 (figure tap); §10.7 tour | handoff Q1; R-P6-9, R-P6-22, §3.3 L182; ui-scene-elements L71, L1513, L1642–1648, L2170–2209, L2254; store L47, L91 | `onboarding.tour.focus.title/body`, `scene.action.*`, `scene.pendingStart`, `focus.end`; new start-button key | GestureArbiterTests; SceneScreenModelTests ×4; SceneScreenFocusTests ×1; SceneChromeTests (if fuse goes); SceneScreenFrameTests ×2; FakeFocusPort; UI FocusSessionTests, PaywallRestoreTests |
| A2 | Focus timer shows **no digits**: reading = ruled lines fill a page, walk = moves the Today's road mark, progress only as words (Just started / Halfway through / Almost done). Amend D-UI-9 "timer in Reddit Mono" | §10.5 L885–886; §10.6 L929 | D-UI-9 L106; ui-scene-elements L1679–1700 | `focus.progress.*` become visible text; `focus.progress.remaining` wording | FocusPanelStateTests L23 (countsDown) — view-only if possible |
| A3 | Five rating figures for end-of-session, segment rating, check-in, Live Activity; mock-script figures now, artist later swaps assets only | §10.5 L919, L921; §10.6 L943, L995 | D-UI-9 L106 ("三个答案"); ui-scene-elements L2146–2168 | none (words already in `SceneVocabulary.rating`) | none new (IDs `focus.ratingFace.N`, `checkIn.feelOption.N` stay) |
| A4 | Home body age **hidden by default** (hatched, *Tap to show*); both settings toggles stay (`bodyAgeOptOut`; `hidesAgeLine` = show/hide the row on Home); detail range numbers only (35–39), no "About 2 yrs either way"; **no figure tap** | §6.4 L333, L342; §10.2 L750; §10.6 L947, L996, L1000, L1004 | D-UI-9 L108 待定; R-P6-4; ui-scene-elements L5, L15, L58, L547, L1808–1858, L2181, L2555; field-validation #46, #49; store L44, L91 | `settings.sceneFocus.footer`, `.hideAgeLine`, `onboarding.finale.later.body`, `scene.action.showAge`, `scene.figure`; MethodsContent ×3 paragraphs | SceneScreenModelTests L271; SceneScreenFrameTests L118; AgeLineSpeechTests L16; (widget tests only if widget tap also goes — open) |
| A5 | Rust #9A3A2A only for Delete All Data; dark has its own value | §10.6 colour table L975–988 (voided by D-UI-1) | D-UI-9 L102 (colour rules) | none | none |
| A6 | Locked card's Unlock opens the paywall first; locked Home draws only the sketch | §10.6 L993 (drop "单击场景开付费墙") | R-P6-9 L252, R-P6-22 table L171 | none | PaywallRestoreTests `testLockedTapOnSceneOpensPaywall` → replaced |
| A7 | "Sign in with WHOOP" in ink, no logo; detail pages show **"Data by WHOOP"** for WHOOP readings | §10.6 L998 (links move to detail pages) | progress.md §5 4 (`dataNotes` 来源形状) | new key "Data by WHOOP"; `onboarding.whoop.oneTap` text unchanged | none |
| A8 | Onboarding page counter without total | §10.7 (no counter text there) | phase-6 plan T5 file list L663 (`OnboardingProgressDots`) | `onboarding.progress %lld %lld` → `onboarding.progress %lld` | none (no test asserts the label) |
| A9 | Slope wording **resistance**; every slope-"effort" in English changes | §10.1 L675 already 阻力 | handoff Q9 L44 | **one key**: `onboarding.tour.slope.title` | none assert it |
| A10 | Calibration shows the **early estimate** (weekly `delta` + `interval` from `BaselineAgeEstimate`), labelled *Early estimate*, one confidence mark; detail lists the four gates and how many are met; figure stays a sketch | **§6.4 L336; §14 L1226, L1231**; §10.2 L723; §10.6 L967 | ui-scene-elements L15, L161, L547, L1811; MethodsContent L167; phase-7 plan L373 note | MethodsContent L167 (en+zh); new body-age keys | new pure-function tests (ports map §8a); InsightsTests stay |
| A11 | Backfill: one qualitative sentence + a thin line that fills with backfill progress (same shape as the focus timer), no numbers | §10.6 L993 | **R-P6-24 L267**; §3.3 table L176 | `scene.firstRun.fetchingHistory` text unchanged | SceneChromeTests L178 (if `firstRun` gains a fraction) |
| A12 | Dark-mode Start focus is outlined | — | — | none | none |

---

## 2. Spec `docs/specs/2026-09-12-dual-wearable-health-app-design.md`

### 2.1 §6.4 显示规则 and §14 冷启动时间线 — body age while calibrating (A10, A4)

| Line | Current text | Proposed change |
|---|---|---|
| 333 | 主数字为 Δ（比实际年龄 ±N）；格式"比实际 −3 岁 (35–39)"（英文 "Your age −3 yrs (35–39)"…） | Keep (it is the **stored** age-line form and the widget line). Append: `app 内（D-UI-8、D-UI-10）：首页身体年龄条目出整数年龄（如 37 yrs）与 Δ 的呈现类别句，详情页另给「Likely range 35–39 yrs」与实际年龄；区间只写数值，不写「About N yrs either way」（van der Bles 2020 同理）。首页条目默认斜线遮住、点一下才显示（本次显示，不改设置）。` |
| **336** | 冷启动显示"校准中"徽章而不是宽区间，解除条件：VO2 max ≥3 次合格估计、夜间 RHR/HRV ≥21 晚、SRI ≥4 个有效周、步速 ≥4 周。 | Rewrite: `冷启动（校准门未过）给「最可能的预测」，不留空白（D-UI-10 第 10 条，2026-10-09 修订原「校准中徽章」）：app 显示 AgeEngine 每周照算的中心值 Δ 与区间（BaselineAgeEstimate.delta / interval；校准期 displayedDelta = nil 不变），标「Early estimate / 早期估计」，置信只画一道刻痕；详情页列出四道门满足了几道——打分夜 ≥ 21；SRI ≥ 4 个有效周；VO2 max 近 8 周 ≥ 1 条且累计 ≥ 3 条；步速近 8 周 ≥ 4 周有样本；后两门自首个打分日满 8 周仍无样本即豁免（CalibrationGate）。不给「还要几周」：那是新规则。画面不变：小人仍是线稿、体型锁持平（第 10.2 节），组件年龄行仍是「校准中」。` (The gate text also fixes a pre-existing gap: the line omits the 8-week window and exemption that `Sources/AgeEngine/CalibrationGate.swift:5-10` implements.) |
| 342 | **可关闭**…设置里关掉身体年龄 → 年龄行隐藏、体型锁持平且不画年龄的线稿、日报 / 周报 / 导出不含身体年龄… | Add: `首页身体年龄条目与详情页也不出现`; and a new bullet: `「首页隐藏年龄行」（hidesAgeLine）只把首页的身体年龄条目拿掉，详情页与组件规则不变。` |
| 1226 | 第 1–4 周 \| 小人线稿（校准中）；位置从第 1 天起随步数走 \| … | `小人线稿（校准中）；身体年龄条目显示「Early estimate」（第一次周更之后）；位置从第 1 天起随步数走` |
| **1231** | HRV ≥21 夜、VO2 max ≥3 次、SRI ≥4 周、步速 ≥4 周 \| 基准年龄解除"校准中"；… | `打分夜 ≥ 21、SRI ≥ 4 个有效周、VO2 max 近 8 周有且累计 ≥ 3 次、步速近 8 周 ≥ 4 周（后两门 8 周豁免）\| 基准年龄解除校准：读数去掉「Early estimate」，按整数滞后显示；小人不再是线稿、体型开始推进；组件年龄行不再是「校准中」；…`（rest unchanged） |

Related (no change needed, but read together): §10.6 L967 线稿态表 "基准年龄校准中 | 小人线稿，体型锁持平；点小人显示"校准中"" → change only the last clause to `组件里点小人显示"校准中"；app 首页条目给早期估计（第 6.4 节）`.

Data-contract note (for the plan, not a spec edit): `DailyReport.bodyAge` is nil while calibrating
(`docs/plans/2026-09-25-phase7-algorithms-and-data.md:373` "// 关闭或校准中 nil"; `Sources/Insights/Report/BodyAgeSummary.swift:4`).
The early estimate must come through a **new port field** (ports map §8a), not by changing the Insights contract.

### 2.2 §10.2 小人 — figure tap and calibration

| Line | Current | Proposed |
|---|---|---|
| 722 | 关闭身体年龄：体型锁持平、不画年龄的线稿…、年龄行空。 | Keep; append `首页条目与详情页不出现`. |
| 723 | 校准中：体型锁在持平档，小人以线稿态呈现（10.6）。 | Keep; append `app 读数区同时给早期估计（第 6.4 节）`. |
| **750** | **点一下小人**（app 内与组件都可）：出一行精确的年龄差值与区间…三秒收回；校准中显示"校准中"。这是画面上唯一会出现年龄数字的地方，加 `.privacySensitive()`。组件里的点击走 `Button(intent:)`… | Rewrite: `**点一下小人**（只在组件里；app 内 2026-10-09 起取消，D-UI-10 第 4 条）：…（组件部分原样）。app 内的年龄数字在画面之外：首页身体年龄条目（默认斜线遮住、点一下显示）与「身体年龄」详情页，都加 .privacySensitive()。` **Open:** if the owner meant A4 to cover the widget too, this paragraph and §10.6 L937 drop the tap entirely (see §8 Q-B). |

### 2.3 §10.5 专注会话 (A1, A2, A3)

| Line | Current | Proposed |
|---|---|---|
| 874–878 | Start table rows: `组件按钮 … 单击 …`; `app 满屏小人 \| 单击场景（非小人） \| 读书会话（小人走向岩台坐下需 1.5 秒，其间再点一下即取消）`; `app 满屏小人 \| 双击 \| 运动会话（组件收不到双击）` | Keep the widget row. Replace the two app rows with one: `首页「Start focus」按钮 \| 单击 \| 与组件按钮同一选型：当前识别为运动（或 HealthKit 有进行中锻炼）→ 运动会话；否则读书会话。会话中按钮原地变「End focus」（D-UI-10 第 1 条；单击画面开读书、双击开运动 2026-10-09 取消）`. If the 1.5 s fuse stays (open, §8 Q-A), add `（读书开始前 1.5 秒按钮上烧一段引线，其间再点即取消）`. **Code gap to record**: today neither button checks an in-progress HealthKit workout; `FocusSessionService.performStart` uses only the recognizer (`map-code-inventory.md` §6.2). |
| 879 | Shortcuts row | Unchanged (explicit kinds stay; A1 is about in-app gestures). |
| 885 | 坐着时小人在岩台上翻书，倒计时连续走：用 `ProgressView(timerInterval:countsDown:)` 自定义样式画在岩台旁（书页翻过的比例），**不显示数字**。 | Keep for the widget/LA. Add: `app 内（D-UI-10 第 2 条）：会话是首页的一条记录，计时是形状——读段是横线随时间填满一页（正着填，不是倒计时缩短），走动段把「今天的路」上的标记挪向书，运动是一条没有终点记号的小径；进度只用词：Just started / Halfway through / Almost done（刚开始 / 过半 / 快结束了，旁白同词，ProgressBucket 三档）。任何地方都不出计时数字。` |
| 887 | …直到本人点一下结束（组件按钮在会话中变为"结束"；app 内单击场景）… | `…（组件按钮在会话中变为"结束"；app 内「Start focus」原地变「End focus」）…` |
| 919 | 分段自评…三处入口：app 内会话面板的自评条… | `app 内会话记录里的五个评分小人` (wording only). |
| 921 | **自评**：…五个小人表情从拖着腿到精神抖擞，点一个… | `…五个评分小人（同一个人物从拖着腿到精神抖擞：Dragging / A bit tired / Okay / Good / Full of energy），结束自评、分段自评、打卡、Live Activity 四处同一套（D-UI-10 第 3 条；先用样稿脚本生成的小人，画师人设出来后只换资产）…` This also settles the end-sheet vs Live Activity mismatch in words and symbols for tiers 3–5 (`docs/specs/ui-scene-elements.md:2168`). |

### 2.4 §10.6 组件与 app 屏

| Line | Current | Proposed |
|---|---|---|
| 927–929 | **无数字原则**…例外只有两处一次性出现的度量：点小人的年龄行（10.2，3 秒收回）、会话结束的成本句（10.5）。进度一律用形状（进度条、翻页比例），不用数字。 | Rewrite per D-UI-8 (not yet synced into the spec): `组件与 app 屏上的**画**不出度量数字；app 屏**画面之外**的读数区与详情页出数字（数据只取 DailyReport 等详情层契约，D-UI-8）。画上的例外：组件里点小人的年龄行（3 秒）、会话结束的成本句。进度一律用形状，配三档词（D-UI-10 第 2 条），不用数字。scene.* / widget.* 的固定文案仍不含度量数字，读数的数字只经占位符进来。` |
| 937 | systemSmall … 点小人出年龄行 | Keep unless Q-B. |
| 947 | `.privacySensitive()`：年龄行与字幕行。 | `…与字幕行；app 首页身体年龄条目与「身体年龄」详情页。` |
| 975–988 | Cartoon palette table (sky.clear #BFE6FF …) | Already voided by D-UI-1 (`ui-design-decisions.md:12`). Replace the table with a pointer: `app 外框令牌（纸、墨、钢笔蓝、杏、淡紫、灰蓝；锈红 #9A3A2A 只用于「删除全部数据」，深色另配同色相值，D-UI-10 第 5 条）在 App/Notebook/；画面配色归画师（D-UI-1…3）。` |
| 990 | **app 屏**（打开 app 只有这一屏，外加设置与方法两个静态页） | `**app 屏**（Field Notebook，D-UI-8、D-UI-9）：首页 = 贴在页首的画 + 今天一行 + 四条读数（坡度、天气、身体年龄、今天的路）+「Start focus」；四个详情页；打卡页；设置与方法页。` |
| 992 | 满屏小人，同一 `SceneParameters`… | `画（贴在首页页首，不再满屏），同一 SceneParameters…` (rest unchanged: R-P6-6 seam stays). |
| 993 | 叠层行（R-P6-22）：…> 锁定（线稿 + 锁定叠层，独占）> 待开始读书 > … > 首跑（回填中 / 等明早第一张，不点名设备）> 字幕行 > 空。锁定时单击场景开付费墙、不开会话；… | Keep the priority order. Edit: tier "待开始读书" → `（只在保留 1.5 秒引线时）`; first-run → `回填中：一句定性话 + 一条随回填进度填满的细横线（与专注计时同形，取回填现有进度记录，不出数字；D-UI-10 第 11 条）`; replace `锁定时单击场景开付费墙` with `锁定时首页只画线稿与一张锁定卡，卡上「解锁」先开付费墙（R-P6-8 单一购买路径，D-UI-10 第 6 条），没有 Start focus`. |
| 995 | **我的感觉**（灰盒，位置随 UI 定稿再定）：底部入口最前面多一个…现在感觉怎样（五档，与会话自评同一套形状与词）、精力（五档，可选）… | `位置：首页（样稿 focus-and-feeling）；感觉 = 五个评分小人，精力 = 五个印刷方格，身体不适一行勾选（D-UI-10 第 3 条）`. |
| **996** | 手势：单击小人 → 年龄行 3 秒；单击场景 → 开始读书会话（1.5 秒内再点取消）；双击 → 运动会话；会话中单击场景 → 结束（成本句 + 自评弹层）。 | Replace: `手势：无（2026-10-09 取消，D-UI-10 第 1、4 条）。开始与结束专注只经「Start focus / End focus」按钮；身体年龄经首页条目的「Tap to show」；读数点开详情页。` |
| 998 | 底部两个小入口："去 WHOOP 看"…、"去健康看"…只戴 Apple Watch 时只有"去健康看"（R-P6-36）。 | `深挖出口移到详情页的「数据来源」一节（Open WHOOP / Open Health，只戴 Apple Watch 时没有 WHOOP 行）；来自 WHOOP 的读数在详情页标一行「Data by WHOOP」（WHOOP 品牌规范，D-UI-10 第 7 条）。` |
| 1000 | 设置页（静态）：隐藏年龄行；… | `首页隐藏年龄行（hidesAgeLine：拿掉首页身体年龄条目）`. |
| 1002–1005 | 设置页（2026-10-07…）：…`NavigationStack` 分页…画面与专注（身体年龄开关 R-P7-33、隐藏年龄行、…） | Add `外观按 D-UI-9：页边图标 + 横线行，不用系统灰色分组列表`; `隐藏年龄行 = 首页身体年龄条目`. |

### 2.5 §10.7 首次启动 (A1, A4, A8, A9)

| Line | Current | Proposed |
|---|---|---|
| 1021 | 八步：价值说明（三页示例场景，角标「Example」）→ … | Append: `价值说明三页的说法：坡度 = 今天的阻力（resistance，D-UI-10 第 9 条）；天空 = 接下来几个小时；专注 = 按「Start focus」开始、到点起身走走（第 1 条）。页码只写第几步、不带总数（第 8 条：重复步数那一步是条件页）。收尾页的「之后几个月」不再说「点小人看年龄行」（第 4、10 条）。` |

### 2.6 §1, §3 — product-level statements that D-UI-8 already contradicts

| Line | Current | Proposed |
|---|---|---|
| 15 | …看一眼就懂，不出现任何数字；深挖数据去 WHOOP 和健康 app。 | `…看一眼就懂，画上不出现任何数字；app 在画面之外给每个元素一个读数与一页解释（D-UI-8）；更深的数据去 WHOOP 和健康 app。` |
| **41** | 不做日内实时更新的任何数字。 | **Conflict to put to the owner**: the approved Home mock's *Today's road* readout ("62% of today's road", "slept 7 h 20 min", steps chart) updates during the day. Proposed: `画与组件不做日内实时更新的数字；app 读数区的「今天的路」随步数更新（D-UI-8，owner 2026-10-09 认可样稿）。` |
| 46–48 | 不做数据深挖页…R-P7-1 修订：深挖**视图**不在第一版… | `2026-10-09 D-UI-8 再修订：第一版有四个详情页（坡度、天气、身体年龄、今天的路），各一张图与解释，数据只取 Insights 详情层；分解条形图、通知历史仍不做。` |

### 2.7 §11.8 本地化 (prefixes, no-digit rule)

| Line | Current | Proposed |
|---|---|---|
| 1176 | 语义键带车道前缀（`common.` `paywall.` … `methods.`）…`UIStringCatalogTests` 守门（…场景类前缀无数字）。 | Add the new readout/detail prefix(es) chosen by the plan (see §6.6) and: `读数区与详情页的前缀不在无数字区；数字只经占位符进来，常数（如「近 7 晚」「8 周」）取引擎常量作占位符，不写死。` |

### 2.8 Unchanged on purpose
- §10.1 L675 "坡度 | 身体今天的阻力" — already *resistance* in Chinese. §12 L1188 and §11.5 L1144 ("组件…校准中") — widget behaviour, unchanged.
- §10.6 L943 Live Activity row — still "收尾状态放成本句与五个自评按钮"; the five buttons become the five figures at the Live Activity step.

---

## 3. `docs/specs/ui-design-decisions.md` and the handoff

### 3.1 D-UI-9

| Line | Current | Proposed |
|---|---|---|
| **106** | `- 其他屏：专注 = 一张干净的方格纸，计时用 Reddit Mono Light，页边放打开的书；打卡 = 一条横线加三个答案；设置 = 页边图标加横线行，不用系统灰色分组列表；组件仍只放画。` | `- 其他屏：专注 = 一张干净的方格纸，页边放打开的书；**计时是形状、不出数字**（读书 = 横线随时间填满一页；走动段 = 「今天的路」上的标记挪向书；运动 = 没有终点记号的小径），进度只用词（Just started / Halfway through / Almost done，旁白同词）；打卡 = 五个评分小人（感觉）+ 五格精力 + 「身体不适」一行；设置 = 页边图标加横线行，不用系统灰色分组列表；组件仍只放画。（2026-10-09 Roger 答实施交接第 2、3 问修订：原「计时用 Reddit Mono Light」「一条横线加三个答案」作废；规格 10.5 / 10.6 本来就不出计时数字。）` |
| 101 | 字体：…Reddit Mono Light 所有量出来的数值… | Keep (timers are no longer numbers, so the rule needs no exception). |
| 102 | 颜色：…珊瑚只在画里的人身上，外框不用。令牌见样稿 `:root`。 | Append: `锈红 #9A3A2A 只用于「删除全部数据」，深色另配同色相、对比够的值（D-UI-10 第 5 条）。深色「Start focus」用描边（第 12 条）。` |
| 108 | 待定：深色版（样稿只有浅色）；身体年龄在首页默认隐藏（样稿做法）是否定稿；其余各屏按 A 的规则出样稿。 | `待定（2026-10-09 已结）：深色版见 ui-mocks/night-and-home-states.html；身体年龄首页默认隐藏已定（D-UI-10 第 4 条）；其余各屏样稿已出（ui-mocks/）。` |

### 3.2 New entry D-UI-10 (append after D-UI-9, before 附)

`## D-UI-10 实施前 12 个未决问题的回答（2026-10-09）` — one bullet per answer A1…A12 (text of `decisions.md`), then **影响**:
规格 6.4 / 14（A10）、10.2（A4）、10.5（A1、A2、A3）、10.6（A1、A4、A5、A6、A7、A11）、10.7（A1、A8、A9）；本文件 D-UI-9 第 106 行（A2、A3）；
阶段 6 计划 R-P6-4（修订）、R-P6-5（作废，交接已写）、R-P6-9（修订）、R-P6-22（修订）、R-P6-24（作废）、第 1 节大小写规则（见 §6.5，待 owner 确认）；
商店文案；方法页四段（AppCore 文案，见 §6.3）。Note which answers **differ from the handoff's recommended defaults**: Q1 (default kept tap-to-read; owner removed it), Q4 (default kept; owner also removed the figure tap), Q9 (default *effort*; owner chose *resistance*), Q10 (default "2 of 4 checks" only; owner wants the early estimate too), Q11 (default no progress; owner wants the fill line).

### 3.3 `docs/plans/2026-10-09-ui-notebook-handoff.md`

| Line | Current | Proposed |
|---|---|---|
| 30–47 | §3 "开工前要问 Roger 的未决问题（带推荐缺省）" table | Retitle `已答（2026-10-09，D-UI-10）`; add a column `Roger 的回答` with A1…A12; keep the default column for the record. Row 9 L44 `坡度的说法用 effort 还是 resistance \| 沿用已发布英文文案的 effort` → answer `resistance`. |
| 22 | …`AccessibilityID` 保留…阶段 6 计划 R-P6-5 的玻璃用量随之作废… | Keep. |
| 24 | …组件（Widget）画面不改；Live Activity 与灵动岛最后一步按样稿改。 | Add after A3/A4: `组件上点小人的年龄行是否随第 4 条一起取消：待 owner（见 D-UI-10）`. |
| 26 | 字体…只注册在 app target。 | **Risk:** the Live Activity mock ("a strip of the notebook") uses the Notebook look; ActivityKit views render in the widget extension, which then can't use app-only fonts. Either register fonts in the widget target too (license check is the same) or restyle the Live Activity with system faces. |
| 51 | 0. 计划：…问完第 3 节… | Mark the questions step done. |

---

## 4. Phase-6 plan `docs/plans/2026-09-24-phase6-graybox-ui.md` — rulings that become obsolete or change

| Line | Ruling / passage | Status after A1–A12 + D-UI-9 | Annotation to add |
|---|---|---|---|
| 11, 25, 113, 490, 510, 985, 1354 | Tech stack "Liquid Glass 只用系统件与两处浮动控件"; §1 "自定义玻璃只在两处（R-P6-5）"; `FloatingGlassControl`; "浮动控件…同一 `GlassEffectContainer`"; appendix note on glass APIs | **Obsolete** (handoff L22) | at L248 (R-P6-5) only; the others are task records. |
| **248** | **R-P6-5** Liquid Glass 用多少：系统件自带的全收；自定义只两处…`.glassProminent`、`.glass`… | **Obsolete** | `**作废（D-UI-9，2026-10-09）**：外框按 Field Notebook，按钮与浮动控件用 App/Notebook/ 的墨色组件；系统弹层（sheet、confirmationDialog、系统分享）照常带系统材质。` |
| 1267 | Checklist #23 "Liquid Glass 控件叠在场景上…可读" | Obsolete | Replace in field-validation #47 instead (§5.2). |
| **247** + 231–232 | **R-P6-4** 旁白不能读度量；例外与画面相同（Show Age 动作的年龄行公告 `AgeLineSpeech`、结束弹层的成本句）；进度读三档定性词 | **Keep the principle** ("读屏用户应得到与看图同样的信息"), amend the scope | `**修订（D-UI-8、D-UI-10 第 2、4 条）**：画的旁白仍不读度量数字（SceneVocabulary 不变）；读数区与详情页看得见的数字照读；首页身体年龄条目遮住时只读「为隐私遮住」与动作「显示」，不读数；「Show Age」动作与 AgeLineSpeech 公告随点小人一起取消；进度三档词现在也印在屏上。` Note L231 "体型不读…年龄只在「Show Age」动作里给" → `年龄只在身体年龄条目与详情页里给`. |
| **252** | **R-P6-9** …新专注会话不能开（场景单击 → 付费墙；…）；进行中的会话可结束、自评 | Change the parenthesis | `**修订（D-UI-10 第 1、6 条）**：锁定时首页没有 Start focus；锁定卡「解锁」先开付费墙。其余不变。` |
| **265** + §3.3 table L166–178 | **R-P6-22** 叠层表：L171 锁定"单击场景 → 付费墙"; L172 "2 \| 待开始读书（1.5 s 取消窗）\| 「Tap again to cancel」"; L176 "5 \| 首跑…\| 一句（无数字、无进度）" | **Revise** (pure-function order stays; `SceneChrome.resolve` keeps its tests) | `**修订（D-UI-10 第 1、6、11 条）**：第 1 档删「单击场景 → 付费墙」（锁定卡上的解锁开付费墙）；第 2 档只在保留按钮引线时存在，字印在按钮上；第 5 档回填中加一条随回填进度填满的细横线（不出数字）；第 6 档的字幕行即首页「今天一行」。` |
| **267** | **R-P6-24** 首跑状态：两句定性（回填中 / 等明早第一张），不给进度与数字 \| 无数字原则；回填只要几分钟，没必要进度条 | **Superseded** | `**作废（D-UI-10 第 11 条，2026-10-09）**：两句定性照旧，回填中另加一条随回填进度填满的细横线（与专注计时同形），仍不出数字；进度取回填现有进度记录（ScenePort 加分数字段，见端口地图 8b）。` |
| 1318 | R-P6-36 来源中立：首跑两句不点名 WHOOP（「Getting your history」/「…tomorrow morning's data」） | **Still valid — it overrides the mocks** | none; see §6.4 (mock "Getting your history from WHOOP", "After tomorrow morning's score" must not be copied). |
| 256 | R-P6-13 实验三态：只在方法页；显示「还在观察 (n/60)」 | Minor extension | The approved settings mock shows "Still watching (38/60)" on the Personal experiment row. Add `**修订（D-UI-9 样稿）**：设置「个人实验」一行的副标题也显示同一状态。` |
| 263 | R-P6-20 引导顺序 | Unchanged | — |
| 43 | inventory row 2 "手势：点小人年龄行 3 s、单击开读书（1.5 s 取消窗）、双击运动、会话中单击结束" | Historical | none needed. |
| 91 | "`AgeLineOverlay.swift`、`FigureHitArea.swift` **保留结构**" | Obsolete | (record only) these files are deleted with A4. |
| 114 | §1 无数字原则 "场景屏、组件、Live Activity 上不出现度量数字；例外只有点小人的年龄行…" | Revise by D-UI-8 | `**修订（D-UI-8）**：画与组件同上；场景屏画面之外的读数区出数字。` |
| **115** | §1 文案标准 "大小写按 HIG：标题、按钮、分节头 Title Case，正文、脚注、说明 sentence case" | **Conflicts with the mocks** (all sentence case) — see §6.5 | Needs an explicit owner nod; if adopted: `**修订（D-UI-9）**：一律 sentence case（样稿原文）`. |
| 133 | §2 键前缀 | Add the new prefix(es) (§6.6). |
| 153 | 引导 `tour` 第三页"点一下开始专注、起身走走" | `按「Start focus」开始专注、起身走走` |
| 160 | `finale` "前几周小人是线稿"… | Unchanged (A10 keeps the sketch). |
| 182 | **会话**：读书 = 单击场景（1.5 s 取消窗）…；运动 = 双击… 读书由本人点「End」或单击场景结束… | Historical for T10; superseded by spec §10.5 rewrite. |
| 195 | Scene & Focus：隐藏年龄行… | semantics now "首页身体年龄条目". |
| 226 | §4 第 6 条 no-digit prefixes | See §6.6. |
| 227 | 场景屏叠层行与面板上限 `.dynamicTypeSize(...accessibility2)`、字幕 `minimumScaleFactor(0.85)` | Re-decide per Notebook layout (`DynamicTypeSourceGuardTests` allowances, `map-code-inventory.md` §16). |
| 235 | 对比度：控件强调色 = `SceneTint`…玻璃在「降低透明度」下… | → Notebook tokens (ink ≥ 4.5:1 on paper, light and dark); glass sentence obsolete. |
| 236 | 审计排除项只有场景画布的对比度 | Keep (handoff L28: no new exclusions). |
| 644, 1001, 1002, 1006, 1079, 1221 | Test names `lockedTapOnSceneOpensPaywall`, "锁定时单击场景…", "未判定时单击、双击都是空操作", "隐藏年龄行时点小人不显示年龄行", `FocusSessionTests.tapSceneStartsReadingThenEndAndRate` | Task records; the tests themselves change (§7). |

---

## 5. Other documents

### 5.1 `docs/specs/ui-scene-elements.md` (the element inventory; sync when the code moves)

| Line | Current | Change |
|---|---|---|
| 5 | …点小人看到的年龄数字也属于这一层。 | `…首页身体年龄条目（默认遮住）与详情页的年龄数字也属于这一层；组件里点小人仍出 3 秒年龄行。` |
| 15 | 基准年龄 Δ… \| 校准中：年龄行「校准中」，体型锁持平，小人线稿 | `校准中：app 条目给早期估计（Early estimate + 一道刻痕），组件年龄行「校准中」，体型锁持平，小人线稿` |
| 58 | 年龄行 \| 点小人后 3 秒的一行字 \| … | mark `（只在组件；app 内 2026-10-09 取消）` |
| 71 | 专注按钮与入口 \| 组件上唯一的按钮；app 里单击或双击场景 | `组件按钮；app 首页「Start focus」按钮（同一选型），会话中原地变「End focus」` |
| 161, 547 | 校准门没过 → …年龄行显示「校准中」…；年龄校准中，点小人显示「校准中」 | add the early-estimate line (A10). |
| 1513 | 姿态·走路 "…或者是 app 里单击场景后那 1.5 秒「起身走向岩台」的交互预演" | `…按「Start focus」后的 1.5 秒（如保留引线）` or delete. |
| 1642–1648 | 岩台 "单击场景后，小人用 1.5 秒「走向岩台坐下」…GestureArbiter 判定窗内…"; code refs `GestureArbiter.swift:29`, `SceneScreenContent.swift:206` | update or delete with the fuse decision; drop GestureArbiter refs. |
| 1679–1700 | 读段倒计时细线 "线在缩短…app 屏另有会话面板：段名「在读书」+ 线性计时条 +「结束」"; "三档定性词…没有接到任何进度视图上" | app: page of lines filling (count-up), words printed and spoken. |
| 1808–1858 | #### 年龄行（点小人 3 秒）incl. L1835 "app 内用本地计时（SceneScreenModel.showAgeLine…）", L1838–1841 gesture rules | Keep the widget half; delete the app half; add the Home body-age entry. |
| 2146–2168 | #### 1–5 自评小人, "规格与代码不一致：app 弹层和 Live Activity 两个入口的符号和词不一致…" | Close with A3 (one set of five figures everywhere). |
| 2170–2209 | #### 专注按钮与会话入口 L2178–2181 "单击场景开读书…双击…单击场景也会结束…单击小人始终出年龄行"; L2209 "「走向岩台 · 再点一下取消」" | Rewrite for the button. |
| 2248–2277 | #### 场景屏外框 "左上角齿轮…底部两个小链接…会话面板…锁定时…单击场景打开付费墙" | Rewrite for the Notebook Home (header settings icon, entries, links on detail pages, locked card). |
| 2534, 2555 | 「字幕位置被多方抢用」; 「年龄数字只在一处出现：点小人 3 秒的年龄行」 | Update both. |

### 5.2 `docs/field-validation.md` (real-device checklist)

| Item / line | Current | Change |
|---|---|---|
| #46 L644 | 场景旁白读出坡度、天气、位置、精神头、姿态，不读度量数字（Show Age 动作与成本句例外，R-P6-4）：□ 是 | `画的旁白…不读度量数字；读数区与详情页读出看得见的数；身体年龄遮住时不读数：□ 是` |
| #46 L643 | 只用 VoiceOver 能走完引导…并开一次专注、结束、自评 | Keep (now via the Start focus button). |
| #47 L647–649 | ### 47. Liquid Glass 控件叠在场景上可读 … 否 → 两处浮动控件退回 `regularMaterial` | Replace: `### 47. Notebook 外框在深浅色、「降低透明度」「增强对比度」、AX5 下可读（墨色按钮、深色描边 Start focus、锈红只在删除全部数据）` |
| #49 L659 | 画面与专注 › 身体年龄关掉：点小人不再出年龄行、体型不变… | `…首页身体年龄条目与详情页消失、组件点小人不出年龄行、体型不变…`; add a line for `隐藏年龄行` (Home row gone, widget unchanged) and for *Tap to show* resetting (when it resets is an open plan item). |
| #15 L398 | 点小人：`ShowAgeLineIntent` 在 widget 进程写 App Group 标志后… | Keep unless Q-B removes the widget tap. |
| new | — | Add: Start focus picks exercise when the recognizer says exercising (and, if implemented, an in-progress HealthKit workout); fonts render and scale with Dynamic Type (app; widget/LA if registered there); backfill fill line moves and disappears on completion. |

### 5.3 `docs/release/app-store-submission.md` (store text, en-US)

| Line | Current | Proposed |
|---|---|---|
| **44** | `> • Shows trends, not scores. The scene has no numbers on it. Tap the figure to see how your fitness-based age compares with your calendar age.` | `> • Shows the numbers behind the picture. The picture itself has no numbers; beside it, each part has a readout that opens into a plain-language page. Your body age stays hidden until you tap to show it.` (A4, D-UI-8) |
| **47** | `> • Tap the scene to start a reading or work session with built-in walk breaks; double-tap for exercise.` | `> • Tap Start focus to begin a reading or work session with built-in walk breaks. If you're already working out, it starts an exercise session instead.` (A1) |
| 43 | …For the first few weeks the figure is drawn as a sketch while Longroad learns what is normal for you… | Keep (A10 keeps the sketch). Optional: add `Body age starts as an early estimate and firms up as data comes in.` |
| 39, 35 | "a gentle slope when you have plenty in reserve, a steeper climb…" | Keep (no *effort*). |
| 83 | first-run message ("Your first hillside arrives after tomorrow morning's data") | Keep (catalog value unchanged). |
| 91 | 演示视频：引导 → 场景 → 点小人看年龄 → 开一次专注 → 设置 → 付费墙 | `引导 → 首页 → 点开一条读数的详情页（身体年龄先 Tap to show）→ 按 Start focus 开一次专注 → 设置 → 付费墙` |
| 76 | 截图：挑引导第一页、场景（缓坡晴 / 陡坡雨）… | `首页（缓坡晴 / 陡坡雨）、一个详情页…` |

### 5.4 Smaller docs

| File:line | Current | Change |
|---|---|---|
| `docs/architecture.md:23` | `LongroadUITests` sources `UITests/`、`App/Chrome/AccessibilityID.swift` | path → `App/Notebook/AccessibilityID.swift` if moved (also `project.yml`). |
| `docs/architecture.md:115` | …`App/Screens`、`App/Onboarding`、`App/Settings` 等视图… | add `App/Notebook`; drop `App/Screens` once deleted. |
| `CONTRIBUTING.md:45–46` | prefix list `common.` … `methods.` (also misses `widget.`) | add `widget.` and the new prefix(es). |
| `README.md:67` | Gray-box UI … Done | add a row for the Field Notebook UI when merged. |
| `docs/progress.md` §3 (L57–82) | owner decisions table | add `2026-10-09 \| UI 实施前 12 问 \| 见 D-UI-10` row. |
| `docs/progress.md:97–98` | 下一步：…开工前先问完其中第 3 节的未决问题… | → questions answered; next = implementation plan for Roger. |
| `docs/progress.md:104–109` | 年龄 `dataNotes` 标来源的形状（随 UI） | partly settled by A7 ("Data by WHOOP"). |
| `docs/progress.md` §7 | "详情层还没有视图…视图接上时一并补这几处输入"; "Apple 用户的准备度解释…UI 定稿时标单位"; "没有结算时字幕沿用「等今晨数据」句" | these come due with the detail pages; keep as tasks in the plan. |
| `docs/plans/2026-09-25-phase7-algorithms-and-data.md:373` | `bodyAge: BodyAgeSummary? // 关闭或校准中 nil` | No change (contract); note in the plan that the early estimate goes through a new port field. |
| `docs/privacy-policy.md` | — | **No change** (see §6.1). |

---

## 6. Copy

### 6.1 Every "effort" in the repo (A9)

`grep -rni effort` outside `.git` — 25 hits in 15 files. Only **one** is the slope.

| File:line | Text | Meaning | Action |
|---|---|---|---|
| **`Shared/Localizable.xcstrings:1918`** (`onboarding.tour.slope.title`) | en **"The Slope Is Today's Effort"**; zh-Hans "坡度是今天的阻力" | **slope** | en → **"The slope is today's resistance"** (mock `first-launch.html:434`, sentence case) or "The Slope Is Today's Resistance" if Title Case stays. zh unchanged (already 阻力). |
| `App/Info.plist:84`, `App/InfoPlist.xcstrings:27` (`NSHealthShareUsageDescription`) | "…workouts with details such as **effort level** and weather…"; zh "…（如运动强度、天气）" | HealthKit workout effort score | keep. `XcodeCatalogTests` L84 requires the catalog en to equal the Info.plist string; touching one means touching both. |
| `Sources/AppCore/Settings/PrivacyPolicyContent.swift:41` ≡ `docs/privacy-policy.md:26` | "…workouts, with details such as **effort level** and weather…" | HealthKit | keep (identity test). |
| `Sources/AppCore/Settings/PrivacyPolicyContent.swift:45` ≡ `docs/privacy-policy.md:28` | "…active energy and **physical effort**…"; zh 体能消耗 | HealthKit `physicalEffort` (METs) | keep. |
| `Tests/AppCoreTests/PrivacyPolicyContentTests.swift:77`, `Tests/HealthKitSourceTests/HealthReadRegistryTests.swift:36` | "physical effort" | test expectations for the above | keep. |
| `Sources/HealthKitSource/*` (`physicalEffort` ×10) | identifiers | code | keep. |
| `docs/plans/2026-09-26-phase7-lane-i-apple-only.md:46,70,93,296`, `docs/research/2026-09-26-apple-watch-only.md:38` | `physicalEffort`, `estimatedWorkoutEffortScore` | HealthKit | keep. |
| `docs/plans/2026-10-09-ui-notebook-handoff.md:44` | "坡度的说法用 effort 还是 resistance \| 沿用已发布英文文案的 effort" | the question | mark answered (§3.3). |

Already *resistance* (no change): `Sources/AppCore/Settings/MethodsContent.swift:32` "The slope is how much resistance your body has today", `README.md:10`, `README.md:35`, both onboarding mocks (`docs/specs/ui-mocks/first-launch.html:434`, `src/onboarding/template.html:427`).
No *effort* in: `App/AppShortcuts.xcstrings`, App Intents sentence keys in `Shared/Localizable.xcstrings`, `Sources/WidgetCore/WidgetCopy.swift`, `Sources/SceneRendering/SceneVocabulary.swift`, ActionEngine / FocusSession / Insights copy, `docs/release/app-store-submission.md`, the other mocks.
Optional zh polish (A9 is English-only): `onboarding.tour.slope.body` zh "…陡坡说明今天要多费些力…" could become "…陡坡说明今天阻力大些…"; en body has no *effort*.

### 6.2 String Catalog keys to change, remove or add (`Shared/Localizable.xcstrings`)

| Key | Current en / zh | Proposed en / zh | Why |
|---|---|---|---|
| `onboarding.tour.slope.title` | The Slope Is Today's Effort / 坡度是今天的阻力 | The slope is today's resistance / (same) | A9 |
| `onboarding.tour.focus.title` | Tap to Focus, Then Take a Walk / 点一下开始专注，到点起身走走 | Start focus, then take a walk / 开始专注，到点起身走走 | A1 (mock "Tap to focus, then take a walk" must not be copied) |
| `onboarding.tour.focus.body` | Tap the hillside to start a reading session. When a stretch is done, Longroad reminds you to stand up and walk for a bit. / 点一下画面开始读书专注；一段读完，Longroad 会提醒你起身走一走。 | Tap Start focus to begin a reading session. When a stretch is done, Longroad reminds you to stand up and walk for a bit. / 点「开始专注」开始读书；一段读完，Longroad 会提醒你起身走一走。 | A1. The mock's pencil note "tap the hillside" + arrow to the hill (`first-launch.html:450`) teaches the removed gesture: needs a new note (e.g. "read, then walk", pointing at the rock); if kept as text it needs its own key under `onboarding.tour.` (no digits). |
| `onboarding.finale.later.body` | Once there's enough data, tapping the figure shows its age line. Slower changes come into view after that. / 数据攒够之后，点小人会显示年龄行；更慢的变化要再往后才看得出。 | Body age starts as an early estimate and firms up as data comes in. Slower changes come into view after that. / 身体年龄先给早期估计，数据攒够后慢慢定下来；更慢的变化要再往后才看得出。 | A4, A10 (mock's "Tap the figure to see its age line" must not be copied) |
| `onboarding.progress %lld %lld` | Step %1$lld of %2$lld / 第 %1$lld 步，共 %2$lld 步 | **remove**; add `onboarding.progress %lld` = Step %lld / 第 %lld 步 | A8 (`App/Onboarding/OnboardingProgressDots.swift:23`) |
| `settings.sceneFocus.footer` | With the age line hidden, tapping the figure no longer shows your age. Rating your focus sessions is how … so it helps to keep it on. / 隐藏年龄行后，点小人不再显示年龄。专注结束时的自评是…建议开着。 | Rating your focus sessions is how the energy forecast and your personal experiment learn what works for you. / 专注结束时的自评是精神预报与个人实验了解什么适合你的依据。 | A4; text = settings mock (`unlock-settings-methods.html:836`) |
| `settings.sceneFocus.hideAgeLine` | Hide Age Line / 隐藏年龄行 | Hide age line / 首页隐藏年龄行 (meaning: remove the body-age entry from Home) | A4 (mock label "Hide age line") |
| `scene.action.startReading`, `scene.action.startExercise`, `scene.action.showAge`, `scene.figure` | Start Reading Focus / Start Exercise Focus / Show Age / Figure | **remove** (VO actions and figure hit area go) | A1, A4 |
| `scene.action.endFocus` | End Focus / 结束专注 | reuse as the in-place button label "End focus", or remove in favour of a new key | A1 |
| `focus.end` | End / 结束 | **remove** (End focus replaces the panel's End) | A1 |
| `scene.pendingStart` | Tap again to cancel / 再点一下取消 | keep (printed on the button) **only if the fuse stays**; else remove | A1 / §8 Q-A |
| new start key (e.g. `scene.focus.start`) | — | Start focus / 开始专注; hint "Starts reading, or exercise if you're working out" / 开始读书；正在运动时开始运动专注 | A1 |
| `focus.progress.justStarted/midway/almostDone` | Just started / Halfway through / Almost done; 刚开始 / 过半 / 快结束了 | unchanged values; now visible text | A2 |
| `focus.progress.remaining` | Time left in this stretch / 这一段剩下的时间 | the reading line now fills up → e.g. "Reading progress" / 读段进度 (matches `WidgetCopy` "Reading progress") | A2 |
| `scene.firstRun.fetchingHistory` | Getting your history / 正在取回你的历史数据 | unchanged; add the fill line (no new text) | A11, R-P6-36 |
| `scene.firstRun.waitingForFirstScore` | Your first hillside arrives after tomorrow morning's data | unchanged (not the mock's "…score") | R-P6-36 |
| `scene.link.whoop`, `scene.link.health` | Open WHOOP / Open Health | move to detail-page source rows (reuse or re-key) | A7 / mock |
| new | — | Data by WHOOP / 数据来自 WHOOP | A7 |
| new (body age) | — | Hidden for privacy / 为隐私遮住; Tap to show / 点一下显示; updates Mondays / 每周一更新; Early estimate / 早期估计; Likely range / 可能区间; "%lld of %lld checks passed" / 四道门满足了 %lld 道 (or "%1$lld / %2$lld"); Scored nights / 打分夜; Sleep regularity / 睡眠规律性; Cardio fitness / 心肺适能; Walking speed / 步速; Hide on Home again / 首页重新遮住; the 8-week exemption sentence with the week count as a placeholder | A4, A10 |

Values that stay but whose words the plan must check against the mocks: every Title Case value (§6.5), `onboarding.tour.weather.title` ("The Sky Is the Next Few Hours" vs mock "The sky is the next 1–3 hours", §6.6).

### 6.3 `LocalizedCopy` in Sources that must change (all in AppCore → needs a copy-only exception to "AppCore stays as is")

`Sources/AppCore/Settings/MethodsContent.swift` (Methods page). `Tests/AppCoreTests/MethodsContentTests.swift:99` requires **the same numbers in en and zh** for each paragraph, so edit both together.

| Line | Current en (zh) | Proposed en / zh |
|---|---|---|
| 32 (33) | "The app has a single screen: a small figure on a hillside. The slope is how much resistance…" (打开 app 只有一个画面：一个小人在山坡上。坡度是身体今天的阻力…) | "Home is a picture of a small figure on a hillside, with a readout for each part of it. The slope is how much resistance…" / "首页是一幅画——一个小人在山坡上——画下是每一部分的读数。坡度是身体今天的阻力…" (D-UI-8) |
| 66 (67) | "…The screen only shows the difference from your actual age and its range, and only for three seconds after you tap the figure." (画面上只出现它相对实际年龄的差值与区间，而且只在点小人时出现三秒。) | "…Home shows your body age next to your actual age, hidden until you tap to show it; the Body age page adds the likely range." / "首页给出身体年龄与实际年龄的对比，默认遮住、点一下才显示；「身体年龄」页另给可能区间。" (A4) |
| 151 (152) | "When you tap the figure and see "Your age −3 yrs (35–39)," the parentheses hold the range: …" (点小人看到的「比实际 −3 岁 (35–39)」，括号里是区间：…) | "The likely range on the Body age page (for example 35–39) combines: …" / "「身体年龄」页上的可能区间（例如 35–39）合起来是：…" (A4; keeps 35–39 in both languages) |
| **167 (168)** | ""Calibrating" at the start: until there are 21 scored nights, …, tapping the figure only shows "Calibrating," the figure is a sketch, and its build is locked at the middle level. If there's still no VO2 max or walking speed sample 8 weeks after…" (冷启动「校准中」：…点小人只显示「校准中」，小人是线稿、体型锁在持平档。…) | "An early estimate at the start: until there are 21 scored nights, 4 valid weeks of SRI, VO2 max estimates in the last 8 weeks with at least 3 in total, and walking speed samples in at least 4 of the last 8 weeks, body age is marked "Early estimate" with one confidence mark, and the Body age page shows which of these four checks are met. The figure stays a sketch and its build is locked at the middle level. If there's still no VO2 max or walking speed sample 8 weeks after the first scored day, that item stops holding things up (its contribution is grayed out)." / "冷启动是「早期估计」：打分夜满 21 晚、SRI 满 4 个有效周、VO2 max 近 8 周有估计且累计 ≥3 条、步速近 8 周有 ≥4 周样本之前，身体年龄标「早期估计」、置信只画一道刻痕，「身体年龄」页列出这四道门满足了哪几道；小人仍是线稿、体型锁在持平档。首个打分日起满 8 周仍没有 VO2 max 或步速样本的，那一项不再拦着（贡献标灰）。" (A10) |
| 48 | "When the figure or the slope is drawn as an unfinished sketch, data is incomplete or still calibrating…" | keep |
| 297 | "…the app screen queries the last 15 minutes as soon as you open it…" | keep |

Not changing: `Sources/SceneRendering/SceneVocabulary.swift` (rating words already the five owner words; scene accessibility label reads no numbers — still right), `Sources/WidgetCore/WidgetCopy.swift` (`figure` "Figure", `showAgeLineHint` "Shows your age line for three seconds" stay unless Q-B), `Sources/AppCore/Scene/AgeLineSpeech.swift` copy (see §7.1 C), `Sources/Insights/Report/ReportCopy.swift:38` `hazeBodyAgeCalibrating` "Body age is still calibrating" (detail-layer haze reason; still true while the gates are open).

App Intents / Shortcuts / InfoPlist: **no change**. `Shared/Localizable.xcstrings` sentence keys "Start Reading Focus", "Start Exercise Focus", "End Focus", "Show Age Line" (widget intent), `App/AppShortcuts.xcstrings` phrases ("Start reading focus in ${applicationName}" …) keep: A1 only removes in-app gestures.

### 6.4 Mock texts that must NOT be copied (they conflict with A1–A12 or standing rulings)

| Mock text (file) | Conflicts with | Use instead |
|---|---|---|
| "Tap to focus, then take a walk" / "Tap the hillside to start a reading session" / note "tap the hillside" (`first-launch.html:450–452`) | A1 | §6.2 |
| "Tap the figure to see its age line. Slower changes…" (`first-launch.html:576`) | A4, A10 | §6.2 |
| "the figure itself opens its age line, so it is never circled" (design note, `first-launch.html:345`) | A4 | drop |
| "Started with a double tap on the painting" (`focus-and-feeling.html:581`) | A1 | n/a (caption only) |
| "Likely range 35–39 yrs **About 2 yrs either way**" (`field-notebook.html:574`, `night-and-home-states.html:782`) | A4 | "Likely range 35–39 yrs" |
| "Calibrating · about 3 more weeks", "~3 more weeks", "one more", "Walking speed sets the wait.", value "2 of 4" as the headline (`night-and-home-states.html:803–809, 963`) | A10 (early estimate is the headline; no remaining-time rule) | "Early estimate" + estimate + one mark; checklist "2 of 4 checks passed" |
| "No age line yet" chart placeholder (`night-and-home-states.html:811`) | A10 (weekly estimates exist during calibration) | decide in plan: chart early estimates, dashed |
| "3 yrs younger than 40" for Δ = −3 (`field-notebook.html:387, 571`) | R-P7-33 / spec §6.4 L341 presentation categories (\|Δ\| ≤ 4 = on par) | sentence from `BodyAgePresentation` (shared with `map-mock-home.md:523`) |
| "Getting your history from WHOOP", "52 of 90 days read", "From WHOOP 58 %" bars (`night-and-home-states.html:952`) | R-P6-36, A11 | "Getting your history" + fill line |
| "After tomorrow morning's score" / "…arrives after tomorrow morning's score" (`night-and-home-states.html:955`) | R-P6-36 (`OnboardingCatalogTests:49` enforces "data" for onboarding; same wording rule on Home) | "…tomorrow morning's data" |
| "The sky is the next 1–3 hours" + note "next 1–3 hours" (`first-launch.html:442–444`) | `UIStringCatalogTests.noDigitsInNoNumberAreas` (`onboarding.tour.*`) | keep "next few hours", or placeholders (owner/plan call; also `map-assets-fonts.md:607`) |
| D-UI-9 "timer in Reddit Mono Light" (`field-notebook.html:347`) | A2 | §3.1 |

### 6.5 Capitalisation: the mocks are sentence case, the catalog is Title Case

The phase-6 rule (`docs/plans/2026-09-24-phase6-graybox-ui.md:115`: titles, buttons and section headers in Title Case) produced **119 Title Case values**
in `Shared/Localizable.xcstrings` (e.g. `common.notNow` "Not Now", `paywall.action.startTrial` "Start Free Trial", `paywall.action.restore`
"Restore Purchases", `onboarding.finale.getStarted` "Get Started", `settings.data.deleteAll.button` "Delete All Data", `scene.checkIn.title` "How I Feel").
Every mock writes sentence case ("Not now", "Start free trial", "Restore purchases", "Get started", "Strain alerts", "Methods & disclaimer").
The handoff (L27) says en values come from the mock text, so adopting the mocks means a **catalog-wide case pass** and voiding the phase-6 rule.
No test checks case, so nothing goes red either way; but it must be one explicit decision (record it in D-UI-10), not drift screen by screen.
(Onboarding values are listed key by key in `map-mock-onboarding.md` §9 and the table near L528.)

### 6.6 The no-digit rule and the key prefixes

- `NO_DIGIT_PREFIXES = ("scene.", "focus.", "landing.", "widget.", "onboarding.tour.")` in `tools/strings.py:48`; the same list is
  `UIStringCatalogTests.noDigitPrefixes` (`Tests/VitalsCoreTests/UIStringCatalogTests.swift:25`), enforced by `noDigitsInNoNumberAreas` (L112).
- D-UI-8 readouts and detail pages carry numbers. Numbers that arrive through placeholders pass. Fixed numbers in copy fail under those prefixes:
  mock "Weeks with walking data, of the last 8", "If a watch reading still hasn't come in 8 weeks…", "We compare your last 7 nights of HRV with
  your own past 4 weeks", "Last 12 weeks". Two fixes: (a) a new prefix outside the no-digit list for readouts/detail pages, and (b) bind the
  numbers to engine constants through placeholders (keeps one source of truth; `map-mock-home.md:547` agrees).
- Any new prefix must be added in four places in one commit: `tools/strings.py:40` `PREFIXES`, `Tests/VitalsCoreTests/StringCatalogFile.swift:23`
  `prefixes` (also drives the key regex), `CONTRIBUTING.md:45`, spec §11.8 L1176 (and phase-6 plan §2 L133 for the record).

---

## 7. Tests that assert removed behaviour or text

### 7.1 Package tests (`swift test --no-parallel`; AppCore/AppPresentation run on the Mac only, VitalsCore guards also on Linux)

| Test (file:line) | What it asserts now | Change |
|---|---|---|
| **A. `Tests/AppCoreTests/GestureArbiterTests.swift`** — L10 `tapOnFigureShowsAgeLine`, L16 `cancelWindow`, L36 `doubleTapAndSessionTaps`, L44 `clockSkewCountsAsWithinWindow` | single tap on figure → age line; scene tap → pending reading start, 1.5 s cancel window; double tap → exercise; tap during session → end | **Delete** with `Sources/AppCore/Scene/GestureArbiter.swift` and `TapKind.swift` (no production caller left). This is a deletion inside AppCore: list it as an exception to the hard rule (the alternative is dead code, which the handoff forbids). L33 also pins `FocusConstants.sitDownCancelWindow == 1.5`; move that assertion if the fuse stays. |
| B. `Tests/AppCoreTests/SceneScreenFrameTests.swift:118` `ageLineVisibility` "年龄行：3 秒窗内显示；设置隐藏、无文案、过窗都不显示" | `SceneScreenFrame.showsAgeLine(visibleUntil:at:hidden:text:)` | **Delete** with that function (AppCore). |
| B'. same file L70 `pendingStartShowsWalking`, L102 (the "待开始读书的 1.5 秒起身走" part) | `pendingReadingStart:` → walking posture | Keep only if the fuse stays (§8 Q-A); else delete the parameter use and these asserts. |
| C. `Tests/AppCoreTests/AgeLineSpeechTests.swift:16` "公告：有年龄行读出它；设置里隐藏了、或还没有年龄行（结算前）如实说" | `AgeLineSpeech.announcement(ageLine:hidden:language:)` — only the app's Show Age action uses it | Delete with `announcement` (and its `ageLineSpeech.*` copy entries) if no new caller; L8 (`spoken`) can stay if the body-age readout reuses it for VoiceOver, else delete the whole type. AppCore exception again. |
| **D. `Tests/AppPresentationTests/SceneScreenModelTests.swift:79`** `lockedTapOpensPaywall` | locked: `tap(.single)`, `tap(.double)`, `tap(.single, onFigure: true)`, `start(.reading)` all → paywall; `ageLineVisibleUntil == nil`; `ageLineText.isEmpty` | Rewrite: locked → no Start focus offered; calling the button action → paywall (entry point rename `.sceneTap` → e.g. `.startButton`, helper `opensFromSceneTap`); keep the "never draws the last scene" asserts; drop tap/age-line asserts. |
| D. same, L131 `pendingEntitlementTapsAreNoOps` | while pending, single/double/figure taps and `start(.exercise)` do nothing; after unlock `tap(.double)` → `startFocus(exercise)` | Rewrite with the button: pending → no-op; after unlock the button starts with **no kind** (auto) → expect `startFocus(auto)` / the fake's new call string. |
| D. same, L271 `hiddenAgeLineIsNotShown` | figure tap with `hidesAgeLine` → no line; without → 3 s window | Delete; replace with tests of the new Home body-age entry: `hidesAgeLine` → no entry; default → hatched; reveal → shown for this visit; `bodyAgeOptOut` → no entry and no detail page; calibrating → early estimate (A10). |
| D. same, L320 `pendingStartCanBeCancelled`, L339 `pendingStartCommitsAfterWindow` | scene tap → `.pendingStart`, walking posture; second tap within 1.5 s cancels; after the window `startFocus(reading)` | Fuse kept: same flow on the button, commit with auto kind (not `.reading`). Fuse dropped: delete both. |
| E. `Tests/AppPresentationTests/SceneScreenFocusTests.swift:136` `lockedSessionCanEndAndRate` | …"单击场景仍开付费墙、不结束" via `tap(.single, onFigure: false)` | Drop the tap part; keep panel/segment-rating/end asserts (End through the in-place button). |
| F. `Tests/AppPresentationTests/SceneChromeTests.swift` L36–53 (helper tier `.pendingStart`), L100 "锁定压过一切（待开始…）", L120 "待开始 > 提示 > 设置 > …逐对表驱动" | `pendingStart` is chrome tier 2 | Fuse dropped → remove the tier from `SceneChromeState`/`SceneChromeInputs` and these rows. Fuse kept but printed on the button → still a state; keep. |
| F'. same, L178 "首跑：回填三个进行中阶段 → fetchingHistory…" | phase only | A11: if `FirstRunStatus.fetchingHistory` gains a fraction (port field `ScenePort.backfillPhase()` → phase + fraction), assert pass-through and clamping. |
| G. `Tests/AppPresentationTests/Fakes/FakeFocusPort.swift:28` `startFocus(_ kind: FocusKind)` → call string `startFocus(<kind>)`; used by D/E and `FakePortsTests` | non-optional kind | If `FocusPort.startFocus` takes `FocusKind?` (`map-code-inventory.md` §6.2), update the fake and the expected strings. |
| H. `Tests/AppPresentationTests/FocusPanelStateTests.swift:23` "读段显示计时（倒计时）…" (`progress.countsDown` true for reading) | model says reading counts down | A2/mock: the reading line fills up. Keep the model and let the view draw elapsed fraction (no test change), or flip the field and update this test. L96 `bucketFollowsTime` stays (words now visible). |
| I. `Tests/AppPresentationTests/SceneFocusSettingsModelTests.swift:11` "隐藏年龄行、自评开关各写对应偏好" | toggles write prefs | unchanged (A4 keeps both toggles). |
| J. `Tests/AppPresentationTests/OnboardingModelTests.swift:336` "价值说明：三页各有示例场景参数（坡度页陡坡、天气页下雨、专注页读书）" | example scenes | unchanged unless the focus page's example changes. |
| K. `Tests/VitalsCoreTests/OnboardingCatalogTests.swift:21` `tourPagesExist` | `onboarding.tour.{slope,weather,focus}.{title,body}`, `.focus.experiment`, `.example` exist | Keep the key names when rewording (A1, A9). L34 (no "WHOOP" outside the night/whoopWrites steps) and L49 (finale says "data", not "score") still apply. |
| L. `Tests/VitalsCoreTests/UIStringCatalogTests.swift` L93 dead keys, L112 no-digit areas, L134 initializer literals, L182 legacy list | — | L93 goes red until `scene.action.*`, `scene.figure`, `focus.end`, `onboarding.progress %lld %lld` (and `scene.pendingStart` if the fuse goes) are removed with their views; L112 per §6.6. Note: some `AccessibilityID` values equal catalog keys (`scene.trialEndingSoon`, `root.startupFailed`), so the dead-key scan counts the ID file as a use. |
| M. `Tests/AppCoreTests/MethodsContentTests.swift:99` "英文版与中文同一组事实：同样的数" | numbers match across languages | Applies to the four MethodsContent edits (§6.3). L16 (15 topics) unchanged. |
| N. `Tests/VitalsCoreTests/DynamicTypeSourceGuardTests.swift` | no `.custom(` in `App/`; allowances must be live | Every Notebook `Font.custom` fails it; see `map-code-inventory.md` §16. |
| O. `Tests/ActionEngineTests/ActionCopyTests.swift:243` `subtitleWidth`, `Tests/AppCoreTests/AppCopyLanguageTests.swift:32` `systemStateLines` (+ `Tests/TestSupport/SubtitleWidth.swift`) | subtitle ≤ width of 12 hanzi in **SF Pro Bold 11 pt** (the widget caption, R-P5-A1) | **Keep**: widget unchanged. The app's "today line" in Alegreya Sans wraps freely and needs no width test. Re-baseline only if the widget or Live Activity caption font changes. |
| P. Widget logic: `Tests/WidgetCoreTests/AgeLinePreferenceTests.swift:37`, `SceneWidgetEntryTests.swift:59`, `EntitlementAccessTests.swift:32`, `SessionWithoutSceneTests.swift:50` | widget figure tap / no tap when locked | Keep unless Q-B removes the widget tap (then also `ShowAgeLineIntent`, `AgeLineFlag`, catalog "Show Age Line", spec §10.2 L750, field-validation #15). |
| Q. `Tests/SceneRenderingTests/SceneFocusTimerTests.swift:33` "读段：整段倒计时，没有位移" | rendering package | Keep (SceneRendering untouched). |
| R. Insights: `Tests/InsightsTests/HazeMappingTests.swift:31`, `DailyReportBuilderTests.swift:51`, `ReportCopyTests.swift:63` (`bodyAgeCalibrating`) | haze partial while calibrating; report has no `bodyAge` | Keep. The early estimate gets its own pure-function tests in AppPresentation (ports map P4). |
| S. `Tests/AppCoreTests/PrivacyPolicyContentTests.swift` | policy ≡ doc | Keep; no edit needed. |

### 7.2 UI tests (`UITests/`, Mac only; locate by `AccessibilityID`, IDs are append-only)

| Test | Now | Change |
|---|---|---|
| **`UITests/FocusSessionTests.swift:8` `testTapSceneStartsReadingThenEndAndRate`** | taps `scene.canvas` at (0.5, 0.2) → `focus.panel` → `focus.endButton` → `focus.endSheet` → `focus.ratingFace.4` | Rename (e.g. `testStartFocusButtonStartsReadingThenEndAndRate`); tap a **new appended ID** for the Start state (e.g. `scene.startFocusButton`), wait out the fuse if kept, then `focus.endButton` (keep that ID on the in-place End state), end sheet, figure 4. |
| **`UITests/PaywallRestoreTests.swift:22` `testLockedTapOnSceneOpensPaywall`** | taps the canvas while locked → `paywall.sheet` | Replace with `testLockedUnlockOpensPaywall`: tap `locked.primaryButton` → `paywall.sheet`, `paywall.restoreButton`; assert no Start focus button while locked (A6). |
| `UITests/SmokeTests.swift` (3) | `onboarding.screen`, `onboarding.step.tour`, `scene.canvas`, `scene.settingsButton`, `locked.overlay` | Keep; the Notebook Home must carry `scene.canvas` (the taped picture) and `scene.settingsButton` (header icon) — R-P6-32. |
| `UITests/CheckInTests.swift:8` | `scene.checkInLink` | Keep the ID on the new check-in entry. |
| `UITests/OnboardingFlowTests.swift`, `DeleteAllDataTests.swift` | onboarding / settings IDs | unchanged (A8 only changes the progress label). |
| `UITests/AccessibilityAuditTests.swift` (10 cases; exclusions `scene.canvas`, `onboarding.tourExample` only, L81) | — | Keep the exclusion list as is (handoff L28); add cases for the detail pages and calibrating Home. |
| `UITests/Support/ScreenshotTour.swift` (stops L89–99) | gray-box screens | Add stops for detail pages, body age hidden/shown/early estimate, backfill line, dark Home (owner side-by-side review, handoff step 7). |

---

## 8. Open questions found while mapping (each blocks a doc or test edit above)

| # | Question | Where it bites | Recommended default |
|---|---|---|---|
| Q-A | Does the 1.5 s "walker heads for the rock" fuse stay on the **Start focus** button? The focus mock keeps it; A1 says "keep it minimal, fewer manual steps" and is silent. | spec §10.5 L877; R-P6-22 tier 2; `scene.pendingStart`; SceneChromeTests, SceneScreenModelTests L320/L339, SceneScreenFrameTests L70/L102, GestureArbiterTests L33 | Ask. If kept, the commit passes the auto kind, not `.reading`. |
| Q-B | Does A4's "remove the tap-figure age line" also cover the **widget** (handoff: widget unchanged)? | spec §10.2 L750, §10.6 L937; WidgetCore tests (§7.1 P); field-validation #15; App Intent "Show Age Line" | Keep the widget tap (handoff), confirm. |
| Q-C | Title Case → sentence case for all 119 values? | §6.5; phase-6 plan L115 | Follow the mocks (sentence case), recorded in D-UI-10. |
| Q-D | Spec §3 "不做日内实时更新的任何数字" vs the approved *Today's road* readout | spec L41 | Revise the spec per D-UI-8 (readout area may update intraday). |
| Q-E | When does *Tap to show* re-hide (each launch, each foreground, never until "Hide on Home again")? The mock state is volatile (`field-notebook.html:634`, `bodyShown: false`). | spec §6.4 addition; field-validation #49; model tests | Re-hide on each new launch/foreground; not persisted; `hidesAgeLine` default stays false. |
| Q-F | Hard-rule exceptions in AppCore: copy edits to `MethodsContent` (4 paragraphs) and deleting dead `GestureArbiter`/`TapKind`/`SceneScreenFrame.showsAgeLine`/`AgeLineSpeech.announcement` | §6.3, §7.1 A–C | List them in the plan for the owner's nod; copy-only and dead-code-only, no logic. |
| Q-G | Notebook fonts only in the app target vs a Notebook-styled Live Activity | handoff L26 | Register in the widget target too, or keep system faces on the Live Activity. |
