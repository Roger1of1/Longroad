# 画面元素总表：含义与背后的算法

> 2026-10-08 整理：四路读代码与规格、每路一名核查员逐条对代码，再汇总（云端设计会话的工作流产出）。全部定义取自 app 已有的代码与规格，本文**没有新增定义**；要新加的定义以后记在 `ui-design-decisions.md`，标「新增」。

> **2 December 2026 (SceneEngine 3.14.0, SceneRendering 3.31.0; Roger: "那个路的坡度要有下坡、平地、上坡和很陡坡", D-UI-24):** four kinds of slope. Go draws a **downhill** (−6°, descending from the upper left to the lower right, the way the figure walks), Steady **flat ground** (0°), Care an **uphill** (11°), Recover a **very steep** slope (18°); a missing tier draws Steady's flat ground, dashed. Until then Go was flat (0°) and Steady a gentle slope (5°). The tier each morning gets is unchanged, and so are the stored values (`SlopeTier`'s raw values "flat", "gentle", "uphill", "steep"; its cases are named `go`, `steady`, `care`, `recover` since then). The line's low end stands on the same ground line on every tier: the left end on an uphill, the right end on a downhill. Words: "Downhill / Flat / Uphill / Very steep" (下坡 / 平地 / 上坡 / 很陡的坡). The 坡度 section below is updated; elsewhere in this document "平地" for Go and "缓坡" for Steady or for a missing tier describe the drawing before that day (Go is now the downhill, Steady and the dashed ground flat), and "陡坡" is Recover's very steep slope.

> **10 November 2026 (SceneEngine 3.11.0, LP4 Step C, Roger's go in `docs/plans/2026-11-10-picture-combinations-plan.md` §3):** the figure's spirit follows the person's energy **now** (an answer to "How do you feel?" for up to 3 hours, else the body's estimate from the sky's forecast, else unknown), no longer the morning's slope tier; on an acute yellow or red day it is never above steady. It changes during the day, on time in the widgets. The 精神头 section and the overview row below say how; "一天的状态看坡度和小人的精神头" in the next paragraph now holds for the slope only.

> **10–11 November 2026 (the figure's daily age: rule A adopted 10 November, drawn since phase 2 on 11 November; SceneEngine 3.12.0, SceneRendering 3.16.0–3.18.0):** which painting of the person's figure family is drawn (a child, a grown-up, an old-timer) is today's age against the person's own recent days, set each morning (the section "日尺度：the figure's age" below). It replaces body age's build as the picture's choice of figure, so "**几个月**的变化看小人的体型" in the next paragraph and the 体型 section describe the earlier rule. What the code still takes from body age's smoothed Δ (checked 12 November 2026): the rig's walk reads κ (the spine's lean) and σ (the stride's length) from `SceneParameters.body` (`RigPoseSource.parameters(for:)`); ρ (the backpack) and the cane at Δ ≥ +5 have no carrier (the older man's cane is his own painting's).

> **9 November 2026 (SceneEngine 3.10.0, Roger's decision after TestFlight 1567.2: "只要有当天的数据，小人就用彩色画……只有新装第一天、还完全没有数据的时候，才用灰色线稿"; spec 10.6).** The figure sketch (`figureSketch`) now has one source: the picture has none of today's data (no main sleep this morning, no step sample today, no scored settlement; `SceneComposer.hasTodayData`), plus the all-sketch pictures with no snapshot, locked or entitlement pending. Body-age calibration (also in every unsettled snapshot) only locks the body (`lockedBody`): the figure is in color, walks a focus session's walking segments, and VoiceOver reads its position. Low watch wear yesterday changes nothing in the picture (the report's partial haze still says it in the details); without step samples the figure is in color at u = 0 with no projection. Wherever this document says calibration or low wear sketches the figure, freezes Δu or silences the position word (the overview rows, sections 小人线稿与体型锁, 位置 u, 虚线投影, 专注会话, 旁白, and open item 8 below), read it with this rule; open item 8 and LP5 audit gap G6 are closed. The sketch keeps the 0.55 layer opacity and still sits at the start.

> **25 December 2026 (D-UI-25, the clear first minute): what a person reads.** Nothing hides body age any more, and no screen shows its range, a checklist or "on par"
> (持平): one number and one sentence against the real age, "Early" beside a first number, no number without a recent cardio fitness reading (28 days with
> AgeEngine 3.7.1, 90 with 3.8.0) or under seven scored nights. Where a row below says 遮住, 区间, 校准中 or Early estimate about what is *shown*, this note wins; the interval is still computed and stored.
> The older widget's three-second line reads "Body age −3 yrs" (身体年龄 −3 岁), and Settings has one switch, "Show body age"
> ([plan of 24 December](../plans/2026-12-24-clear-first-minute.md), sections 3.5 and 3.9; the section 年龄行 below).
> The screens call the slope Recovery (Good, Normal, Low, Very low for Go, Steady, Care, Recover), the weather Energy (High, Medium, Low), the daily figure Last night (its page: You today)
> and the pulled-up sheet Details. The names in this table are the code's.

画面是一面山坡：一面坡、坡上一个小人、天上的天气、最下面一行字。每个元素只表达一种时间尺度。**几个月**的变化看小人的体型和虚实，年龄数字也属于这一层（组件里点小人出 3 秒年龄行；app 里在画面之外的首页身体年龄条目与详情页，2026-10-09 起，A4；2026-12-25 起不再遮住，D-UI-25）。**一天**的状态看坡度和小人的精神头，早上结算后当天不变，字幕行里的日动作也在这一层。**几个小时**的变化看天气（晴、多云、雨）、小人在坡上的位置和他前方的虚线投影。**此刻**看小人的姿态和专注计时。数据不够时，画面画成「没画完」的样子，表示「还不知道」：坡画成虚线，天空留白，小人画成线稿。画面绝不拿旧值冒充今天。画面上只有三种数字或字（app 的读数区在画面之外出数字，D-UI-8，不算在这里）：组件里点小人后出现 3 秒的年龄行、「走 N 分钟」这类动作参数、Live Activity 上的钟点。

本文的常量都对照 2026-10-08 的代码核对过（ModelEngine 2.19.0、AgeEngine 3.6.0、Insights 1.2.0、SceneEngine 3.5.0）。现在的渲染全是占位（SF Symbol 和色块）。最终美术按 D-UI-1/2/3 手绘，只保留数据映射。

两个标记：「复算」指按代码公式独立重算，没有测试钉住；「推断」指从代码读出，没有经过测试或实机验证。

## 总览表

| 元素 | 画面上是什么 | 代表什么 | 多久变 | 缺数据时 |
|---|---|---|---|---|
| 基准年龄 Δ 与区间（底层） | 不直接画；驱动体型、不透明度、年龄行 | 按慢指标折算，比同龄同性别典型人年轻或老几岁 | 每周 | 不足 7 个有分的夜、或近 90 天没有心肺适能读数：不给数；之后先给早期的数，旁边标 Early / 初步（D-UI-25）。体型锁持平 |
| The figure's age (since 11 November 2026, the daily age's phase 2) | Which painting of the person's figure family is drawn: a child, a grown-up or an old-timer (the reference on a child's day, the grown-up on a grown-up's day, the older man on an old-timer's day: all three painted since 11 November 2026) | Today against the person's own recent days: last night's heart and sleep, yesterday's steps | Set once each morning at settlement, fixed for the day | No record (no level that morning, a stale or pending picture) or the no-data sketch: the reference figure; body age off: a grown-up every day |
| 体型 | 脊柱前倾、步幅、背包、拄杖 | 几个月尺度上身体偏年轻还是偏老（since 10 November 2026 the figure's age above chooses the painting; the rig's walk still takes κ's lean and σ's stride from it, ρ and the cane have no carrier） | 每周挪一小步，约 3 个月看得出 | 持平档 |
| 不透明度 α | 小人从略虚到全实（0.7–1.0） | 身体年龄估计的把握 | 每周 | 线稿时改用 0.55 |
| 坡度 | 坡角 −6° / 0° / 11° / 18° (downhill, flat, uphill, very steep; since 2 December 2026, D-UI-24) | 今天身体的阻力，和自己最近 4 周比 | 每天结算一次，上屏后当天不变 | Steady's flat ground (0°) + 虚线 |
| 精神头 | 眼睛高光、抬头或低头、抬脚高度、步频 | The person's energy now (since LP4 Step C, 10 November 2026; until then the slope's tier): the latest answer to "How do you feel?" while valid, else the body's estimate | At an answer, at its end (3 h, a recorded sleep, 04:00) and at each predicted change; on time in the widgets | The Steady vector; text says "not known yet" |
| 线稿态总览 | 四个标志：坡面虚线、天空空白、小人线稿、体型锁 | 今天哪部分还不知道 | 随结算和场景刷新 | 本身就是缺数据的画法 |
| 坡面虚线 | 细、淡、不填色的虚线地面 (flat, 0°, since 2 December 2026; a 5° slope before) | 今天的坡还没判断 | 随快照 | — |
| 小人线稿与体型锁 | 半透明、下半身淡出的小人；体型固定持平 | 小人身上的数据暂时不可信 | 随快照 | — |
| 陈旧、待打分、组件过期 | 退回虚线坡、空天空、线稿小人，字幕换成系统句 | 画面上的判断不是今天的 | 36 h、新周期、当地 04:00 | — |
| 「有点不对劲」 | 无独立画面；possible caps Go's downhill at Steady's flat ground，likely 画很陡的坡 (Recover) | 夜间几项指标偏离你的平常范围 | 每次结算 | 缺的通道不计 |
| 急性黄 / 红 | 无独立画面；陡坡 + 静坐画歇着; the spirit follows current energy but never above steady (LP4 Step C, plan row R3)；红色另发推送 | 像身体在对抗感染一类的负荷 | 每晚 | 7 日窗不足时是虚线，不是陡坡 |
| 置信 | 无独立画面；只有 low 会把 Go's downhill and Care's uphill 收成 Steady's flat ground | 今天的判断有多大把握 | 每次结算 | haze 为全时没有置信 |
| 当日冻结与修订 | 无独立画面 | 已上屏的坡当天不改，修订只记在详情层 | 每次重算 | — |
| 晴 | 右上角一枚固定的太阳 | 接下来至少 90 分钟头脑清醒 | 按时刻表在 5 分钟格上换 | 天空空白 |
| 多云 | 云遮住半个太阳 | 低谷 90 分钟内会来，或正在线附近 | 同上 | 同上 |
| 雨 | 云加雨丝，坡面略沉 | 正在低谷里，该起身活动 | 同上 | 同上 |
| 天空底色 | 随天气变的渐变（只在全彩时） | 天气的氛围，不承载额外信息 | 同天气 | 纸色平涂 |
| 雨天坡面略沉 | 下雨时坡面填色变暗 | 雨的辅助信号 | 同天气 | 不变暗 |
| 天空空白 | 不画任何天气 | 今天的精神预报算不出 | 每次场景刷新 | 本身就是缺数据的画法 |
| 当日天气时刻表 | 无图形；到点自动换天气 | 今天几点转晴、转多云、转雨 | 每次场景刷新整条重算 | 天空空白时整天不生效 |
| 总阻力 R(t) | 不上屏 | 头脑发沉程度的估计 | 每 5 分钟一格 | — |
| S 睡眠压力 | 不上屏 | 醒得越久越困 | 每次刷新 | 按稳态取 0.09 |
| C 昼夜节律 | 不上屏 | 生物钟的起伏 | 每次刷新 | 回退到习惯起床时刻 |
| W 睡眠惯性 | 不上屏 | 刚睡醒的迷糊 | 起床后半小时内 | — |
| E 运动后回落 | 不上屏；长或高强度运动后天空变沉 | 运动后的疲惫 | 运动结束时 | E = 0 |
| κ·D 睡眠债 | 不上屏 | 近两周欠下的觉 | 每天一次 | D = 0 |
| 个人校准 | 无画面；几个月后天气逐渐贴合你的评分 | 用你的评分调预报参数 | 每 4 周至多一次 | 用初值 |
| 预报记分卡 | 设计在方法页；现在没有上屏 | 天气预报到底准不准 | 每 4 周 | 不到 21 条评分不出 |
| 位置 u | 小人在坡上的位置 | 昨晚睡眠加今天步数，折算成「今天走到哪了」 | 每次写快照 | 线稿停在坡脚 |
| 虚线投影 û | 小人前方一段淡虚线 | 照现在的节奏，睡前能走到哪 | 每次写快照 | 不画 |
| 活动识别（底层） | 不画；决定用哪个姿态 | 你此刻在做什么 | 每次场景刷新，按 5 分钟桶 | 未知 → 站着 |
| 站着看路 | 站立 | 不知道你在做什么，或刚坐下 | 写快照时 | 本身就是缺数据的姿态 |
| 走路 | 走路骨架 | 你在走，或专注的走动段 | 写快照时 | — |
| 坐着读书 | 坐着，手里一本书 | 专注读段，或已静坐 ≥ 10 分钟 | 写快照时 | — |
| 戴头巾跑 | 跑步骨架 | 正在运动，或运动专注 | 写快照时 | — |
| 歇着 | 弯腰歇息 | 坐着，而且该歇了 | 写快照时 | 条件按不成立处理 |
| 专注会话的姿态覆盖 | 按预排表换姿态 | 专注的安排 | 会话开始时排好 | — |
| 岩台 | 规格有，代码里没有 | 专注读书的座位 | — | — |
| 走动节奏表 | 不直接画；决定读和走各多久 | 坡越陡，坐得越短、走得越久 | 会话开始时 | 按 Steady |
| 读段倒计时细线 | 坡线下一条逐渐变短的细线（组件；app 里是首页会话记录的一页横线，随时间正着填满，A2） | 这段读书还剩多少 | 秒级，由系统驱动 | 不画 |
| 走动段计时与位移 | 细线变长，小人往前走 | 起身走几分钟 | app 内每秒；组件只在段末 | 不动 |
| Live Activity / 灵动岛 | 姿态小人、段名、计时、「15:30 转雨」、五张评分的脸 | 专注进行到哪一段；3 小时内天气会不会变 | 内容更新时 | 不显示天气 |
| 锁屏一行 accessoryInline | 天气符号 + 坡度词，或「坡还没定」 | 坡和天气的一行文字版 | 随组件时间线条目 | 只有占位句 |
| 年龄行 | 组件里点小人后 3 秒的一行字（app 内 2026-10-09 取消，A4；只有 App Store 版的主屏幕组件还有它） | 身体年龄和实际年龄差几岁（2026-12-25 起不带区间，D-UI-25） | 文字每次结算重写，数字每周变 | 「还在了解你的身体年龄」，或点了没反应 |
| 字幕行（总则） | 底部一行字，多数日子是空的 | 今天的一件小事，或一条系统提示 | 每次结算决定 | 空 |
| 字幕 A | 「今天走 N 分钟」 | 最近走得少 | 每天 | N = 25 |
| 字幕 B | 「今晚 X 前躺下」 | 昨晚睡得太晚 | 每天，20:00 换晚间句 | 不出 |
| 字幕 C | 「今晚提前 M 分钟上床」 | 昨晚欠了觉 | 同 B | 不评估 |
| 字幕 D | 「今天轻松点」 | 恢复没跟上，或连续两天高负荷 | 每天 | 对应来源不可评估 |
| 字幕 E | 巩固句或空行 | 昨天的建议做到了，或今天没什么要做 | 每天 | 不说巩固句 |
| 动作 W | 只在周日 20:00 的周通知里 | 心肺能力长期在变差 | 每周 | — |
| 中性观察句 | 第一版不出现 | 预留 | — | — |
| 系统状态句 | 「需要重新连接 WHOOP」「等待 WHOOP 打分」「等待昨晚的数据」「今晚戴着表睡」 | 今天的判断还没出来，或 WHOOP 需要重连 | 随快照 | — |
| 「起身走走」通知与分段自评 | 本地通知，带五个自评动作 | 提醒起身，顺手给上一段读书打分 | 会话开始时预约 | 没有通知权限就不出 |
| 结束句 (the cost sentence, 成本句, until 25 December 2026, D-UI-28) | 专注结束时的一句话 | 这一场有多长 | 收尾时算一次 | 不到一分钟就没有 |
| 1–5 自评 | 五张脸（结束、分段自评、打卡、Live Activity 同一套，A3） | 你觉得这一段过得怎么样 | 每场一次 | 不点就不记 |
| 专注按钮与入口 | 组件上唯一的按钮；app 首页页脚的「Focus 40 min」(the day's own minutes; 「Start focus」 while a workout is recognised) /「End focus」（A1; D-UI-25 item 7） | 开始或结束专注 | 即时 | 按「没有会话」画 |
| app 屏叠层行 | 首页画下方「今天」一行的优先级 | 先放你要处理的事，再放今天的建议 | 即时 | 空 |
| 通知落点卡片 | 首页上的一张索引卡（Field Notebook 第 3 步） | 在 app 里再看一眼通知并反馈 | — | — |
| 场景屏外框 | 页眉的设置按钮、会话条目（专注时）、锁定卡 | 出口和此刻在专注的哪一段 | 会话中每秒重画 | 没有会话就没有会话条目 |
| 场景旁白 | 读屏时读出的文字 | 和看图同样多的信息 | 随画面 | 读「坡还没定」这类词 |
| systemSmall | 整张场景 + 字幕 + 按钮 | 一眼看全 | 时间线条目 | 占位线稿 |
| systemMedium | 横向更宽的同一张场景 | 同 systemSmall | 同上 | 同上 |
| StandBy | 沿用 systemSmall | 同 systemSmall | 同上 | 同上 |
| accessoryRectangular | 单色的坡 + 小人 + 天气 | 在锁屏上看坡、姿态、天气 | 同上 | 线稿 +「打开 Longroad」 |
| accessoryCircular | 单色的小人 + 天气，没有坡 | 在锁屏上看精神头和天气 | 同上 | 线稿 |
| 组件占位线稿与锁定 | 一张全线稿 +「打开 Longroad」 | 今天还画不出来 | 按具体情形 | 本身就是缺数据的画法 |

## 逐项说明

### 日尺度：the figure's age (the daily age, phase 2, 11 November 2026)

**On the picture**: the figure is the person's figure family painted at today's age, a child, a grown-up or an old-timer
(`SceneParameters.figureAge`, resolved by `SceneFigureBody.resolved(family:level:)`; the family is `AppPreferences.figureFamily`,
default the illustrator's first figure). Painted so far (11 November 2026): the reference (the child of Roger's words), the grown-up in his
long coat (`middle`) and the older man with his cane (`old`), one for each level, so a child's day draws the reference, a
grown-up's day the grown-up and an old-timer's day the older man. A level with no painting of its own in a family draws the
nearest painted age (the younger of two as near). The widgets draw the same body from the stored snapshot (every family, the Lock Screen's in one ink); the
onboarding example keeps the reference.

**In words** (since 25 December 2026, D-UI-25): "Like a kid today", "Your usual self today", "Looking old today", never an age; "a child's day" and its
two neighbours are gone. The card "Last night" in Details gives what the night was; the page You today, which opens at a touch on the person, has the reason, last
night's hours, bedtime and sleeping heart rate and the day before's steps beside the usual, the last seven days as heads, each with its day and its
reason, and one method sentence. VoiceOver adds "like a kid" (像个小孩) after the spirit.

**What it stands for**: today against the person's own recent days, never their birthday, body age or other people (design note
`docs/plans/2026-11-10-figure-daily-age-design.md`, rule A; spec §10.2).

**How often**: once each morning, at the cycle's first settlement with a level, recorded (`figureAgeShadow`) and never changed
after; nothing moves it during the day. The week strip's first need records, once, the last seven settled cycles that had none.

**Without data**: no record for the current cycle (no level that morning, a stale or pending picture) or the no-data sketch: the
reference figure. Body age off: a grown-up's day every day, and no age in Notes or the summary line.

**Beta builds only**: Settings' "How you look (beta)" ("Figure preview (beta)" until 25 December 2026) draws another age for the rest of the day (Home and widgets), never
recorded; the public Release build has none of it.

### 月尺度：小人的身板与虚实

#### 基准年龄 Δ 与区间（底层，不直接上画面）

**画面上**：不直接出现。三个元素读它，读法各不相同：
- 体型读平滑后的连续 Δ。
- 年龄行读防抖后的整数 Δ 和区间。
- 不透明度读区间的半宽。

线稿态里的「校准中」也由它的校准门决定。详情层（日报、周报、导出）给出呈现类别和具体数值。

**代表什么**：风险等效年龄差。拿你和同龄同性别人群的中位数比，按几项慢指标的死亡风险折算，看你相当于年轻几岁还是老几岁。Δ = 0 表示和典型同龄人一样。

**白话算法**：
- 看四项慢指标：心肺适能 VO2 max、睡眠时的静息心率、睡眠规律性、步行速度（50 岁以下不计分）。Blood pressure is not part of it (AgeEngine 3.7.0, 2 November 2026; cuff readings counted from 2026-10-08 to 3.6.0).
- 每项和同龄同性别的典型值比，好就算年轻一些，差就算老一些。
- 各项先打折、去掉彼此重叠的部分，再相加。年纪越大，总数再按比例缩小一点。总数最多 ±10 岁。
- 每周算一次。
- 显示的整数有防抖：要连续两周越过半岁的边界，或者某项指标变化足够大，才会改。

**精确算法**：
- **中心值**：Δ = clamp(s(age) × Σᵢ rᵢ · wᵢ · ln(HRᵢ)/b · devᵢ, ±10)。
  - b = 0.09；算区间时取 0.085 和 0.10 两端。
  - s(age)：< 45 岁为 1.0，45–54 岁为 0.9，55–64 岁为 0.8，≥ 65 岁为 0.7。它乘在总和上。
- **VO2 max**：
  - 取近 60 日内、数值在 15–80 之间的 Apple 估计。范围外的样本直接丢掉。
  - 剔除这样的样本：锻炼气温 ≥ 30 °C，且样本时刻落在该锻炼结束前后 2 h 内。
  - 剩下的取均值，加上校准偏置，再截断到 15–80。校准偏置 = 实验室值 − 60 日均值；有实验室值但没存偏置时，当场计算。
  - 参照 HUNT 常模。男 25/35/45/55/65/75 岁 = 54.4/49.1/47.2/42.6/39.2/35.3，女 = 43.0/40.0/38.4/34.4/31.1/28.3。锚点之间线性插值，两端取端值。
  - 每 +1 MET（3.5 mL/kg/min）HR 为 0.87，相当于 −1.547 岁/MET。w = 0.6，r = 0.90（0.85–1.0）。
  - 剔除之后近 28 天没有样本 → 标灰。
  - 后验 SD = 个体单样本 SD / √n。个体 SD 用近 180 天的样本估计：≥ 8 个样本才估，结果夹在 [1.2, 3.0]；不足 8 个时取 1.2。
- **睡眠 RHR**：
  - 取 DLM 水平。参照值男 60、女 64 bpm（设置里可改）。
  - 每 +10 bpm HR 为 1.12，相当于 +0.126 岁/bpm。w = 0.6，r = 0.75（0.65–1.0）。截断到 40–90。
  - 从没观测过 → 不出现。最近 28 行里没有观测 → 标灰。
- **SRI（睡眠规律性）**：
  - 取近 35 天的 5 个周值。睡眠日按当地正午到次日正午切分；一周里两天都覆盖的相邻日对 ≥ 4 个，才给这周的周值。
  - 取最近 4 个周值的均值，截断到 [60, 95]。
  - 剂量曲线是 Windred 2024 的分段对数线性：五分位节点 65.10 / 75.62 / 80.99 / 85.22 / 89.80 对应 HR 1 / 0.80 / 0.75 / 0.72 / 0.70，两端平坦，参照值 81。w = 0.5，r = 0.85（0.80–0.90）。
  - 有效周不足 4 个 → 不出现。
  - 例（复算）：70 分为 +0.87 岁，88 分为 −0.27 岁，≥ 89.8 分为 −0.33 岁。
- **步速**：
  - 取 DLM 水平，参照值 1.3 m/s。每 +0.1 m/s HR 为 0.88，相当于 −1.42 岁。
  - w：< 50 岁为 0，50–64 岁为 0.3，≥ 65 岁为 0.5。r = 0.55（0.50–0.70）。截断到 0.8–1.6。
  - 近 8 周里有样本的周不足 4 个 → 标灰。
- **Blood pressure**: not read since AgeEngine 3.7.0 (2 November 2026), neither systolic cuff readings nor Apple Watch's hypertension notifications.
- **区间**：lower = sys.lower − stat − bias，upper = sys.upper + stat + bias（3.7.0 removed the hypertension term, +2 at the upper end）。
  - 系统项 sys：b 取 {0.085, 0.10}，每个 rᵢ 按它的贡献符号逐项取端（盒子极值）；SRI 再加上处理方式平移 ±5 分。收缩、截断之后，在两个 b 上取 [min, max]。
  - 统计项 stat = s × √Σ(hw_HRCI² + hw_post²)。
    - hw_HRCI：HR 置信区间两端对应的年数与中心年数之差，取较大的一侧。SRI 用 Table 2 置信区间上下沿连成的曲线。
    - hw_post = 1.96 × 后验 SD × |r · w · 斜率|。SRI 一项改用有限差分。
  - 偏置 bias：VO2 有值、不 stale、且没有校准偏置时为 2.6，否则为 0。
  - 标灰的项不进区间。
- **整数防抖（滞后）**：
  - 候选 C = round(Δ)，取整方式为 half away from zero。第一次直接显示。
  - 之后 C ≠ 当前显示值 D 时，满足下面任一条才改成 C：
    - 上一周的候选也越出了带，并且和 C 在 D 的同一侧；
    - 任一指标水平自上次改显示以来，变化超过 MDC95（VO2 3.3、RHR 4.7、SRI 5、步速 0.22、SBP 5）。
  - 同一周里的重复调用不算一次周更。
- **校准门**（只判首次解除）：
  - 四道门：打分夜 ≥ 21；SRI 有效周 ≥ 4；VO2 max 近 8 周 ≥ 1 条且累计 ≥ 3 条；步速近 8 周里 ≥ 4 周有样本。
  - VO2 门和步速门只在一种情况下豁免：近 8 周 0 样本，且首个打分日起已满 56 天。
  - 不在豁免范围内的人会一直停在校准中。例如窗内只有 1–3 周步速样本，或 VO2 窗内有样本但累计不足 3 条。
  - 步速门不看年龄。50 岁以下的人步速不计分，但仍要过这道门。
  - 一旦解除就锁存，不再回到校准中。
- **周更节拍**：
  - 周序号 = 自 2020-01-06（周一）起的完整周数。当地周一 00:00 换周。
  - 只有已存估计的周序号小于本周、且本次引擎输出不缺，才重算；引擎输出缺失时沿用上次估计。
  - AgeEngine 升版（当前 3.6.0）会让本周估计过期并重算，显示整数和体型状态保留。

**更新节奏**：每周一次，在周一换周后第一次「引擎输出不缺」的结算时推进。同一周的其余结算复用这份估计。只有年龄行括号里的状态项每次结算都重算。

**缺数据**：
- 缺失的指标不出现，不进中心值，也不进区间。stale 的项 years = 0，同样不进区间。
- 全部缺失时 Δ = 0，区间为 [0, 0]。
- 校准门没过 → displayedDelta = nil，isCalibrating = true。年龄行显示「校准中」，体型锁持平，小人画线稿，整数防抖不推进。app 首页条目照样给最可能的预测：每周照算的中心值与区间，标「Early estimate」、置信一道刻痕；详情页列四道门满足了几道（D-UI-10 第 10 条，规格 6.4）。

**代码位置**：`Sources/AgeEngine/BaselineAgeCalculator.swift:55`、`:77`、`:95`、`:137`；`Sources/AgeEngine/AgeParameters.swift:19`、`:31`、`:43`；`Sources/AgeEngine/AgeParameters+Metrics.swift:29`、`:59`、`:101`、`:159`、`:192`；`Sources/AgeEngine/AgeParameters+Norms.swift:20`；`Sources/AgeEngine/SleepRegularityDose.swift:53`；`Sources/AgeEngine/SleepRegularityIndex.swift:56`；`Sources/AgeEngine/AgeIntervalPropagator.swift:33`、`:56`、`:96`、`:123`、`:145`；`Sources/AgeEngine/AgeInterval.swift:41`；`Sources/AgeEngine/IntegerLag.swift:22`；`Sources/AgeEngine/AgeParameters+Display.swift:25`、`:43`；`Sources/AgeEngine/CalibrationGate.swift:18`、`:41`；`Sources/AgeEngine/WeeklyAgeUpdater.swift:14`、`:23`；`Sources/Ingestion/AgeInputsBuilder.swift:125`、`:167`、`:169`、`:200`、`:238`、`:276`；`Sources/Ingestion/AgeInputsBuilder+VO2.swift:70`、`:87`；`Sources/Ingestion/AgeService.swift:101`；`Sources/Ingestion/WeekIndex.swift:18`；`Sources/AgeEngine/AgeEngine.swift:42`

**规格与代码不一致**：
1. 规格 6.3 的 VO2 max 行写「主要使用个体内 60 日均值相对首 8 周基线的变化量」。代码用 60 日均值的绝对值去比 HUNT 常模（加可选的校准偏置），没有「首 8 周基线」的逻辑。
2. 规格 6.3 列了血压一行，还有「高血压提示事件 → 区间上界 +2」。代码不接 SBP，提示事件恒为 false。(Settled on 2 November 2026: spec 6.3 no longer has either row, AgeEngine 3.7.0.)
3. 规格 6.4 只写了四道门的数值。代码另有三条裁定（计划附录 B 第 6 条、AgeEngine 3.2.0），规格正文没写：VO2 门是「近 8 周 ≥ 1 条且累计 ≥ 3 条」；满 56 天零样本时豁免；解除后锁存。结果是，没有 iPhone 步速或 VO2 来源的人至少要 8 周才可能解除，和第 14 节「第 1–4 周小人线稿」的印象不符；有零星步速样本的人可能更久。

#### 体型（脊柱 κ、步幅 σ、背包 ρ、拄杖）

> The rule below is the picture's axis one before 10 November 2026. Since the figure's daily age (adopted 10 November, drawn since 11 November) the day's age chooses the painted figure; κ and σ still shape the rig's walk (see the note at the top), ρ and the cane are not drawn.

**画面上**：小人的身板，由四个量决定：
- 脊柱前倾 κ：脊柱三个关节的累计前倾角 = κ × 40°。
- 步幅 σ：只乘在走路和跑步骨架的步长上。
- 背包 ρ：决定背包大小和肩带下垂。
- 拄杖：有或没有，身前一根杖。

规格 10.8 的资产形式是「5 姿态 × 5 体型」的分层手绘，相邻两档之间交叉淡入。代码给出的是连续权重，可以直接当淡入比例用。

占位画法：
- 整体前倾 = κ × 40° × 0.5，偏老二级为 10°。同一个倾斜角里还减去了精神头仰角 × 0.5，两个轴在占位里混在了一起。
- 走路和跑步时，横向拉伸 × σ。
- 背包边长 = 小人高 × 0.34 × (0.6 + 0.4ρ)。
- 拄杖是一根细线。

哪里画体型：app 屏、systemSmall、systemMedium、StandBy、accessoryRectangular、accessoryCircular 都画。Live Activity 和灵动岛的小人固定画持平体型，不透明度 1。佩戴不足造成的线稿小人仍带体型；校准中的线稿锁持平。

体型只表达差值，不表达绝对年龄：70 岁 Δ = −3 和 30 岁 Δ = −3 画的是同一个身板。

**代表什么**：几个月的尺度上，你的身体比同龄同性别的典型人年轻还是老。身板直、步子大、背包轻表示偏年轻；弓背、步子碎、背包重、拄杖表示偏老。它和每天的精神头、此刻的姿态互相独立。

**白话算法**：
- 每周拿到一个 Δ，做很慢的平均：每次最多挪一小步，大约 3 个月才看得出变化。
- 在五个身板之间连续过渡，不按档跳。
- 平滑后的 Δ 到 +5 岁以上才拄杖，回到 +4.5 岁以下才收起。
- 校准期间和关闭身体年龄时，一律画中间那个「持平」身板。

**精确算法**：
- **输入**：每次周更的中心 Δ（连续值，b = 0.09，r 取 mid，已乘收缩系数并截断到 ±10）。用的不是防抖后的显示整数。
- **平滑**：
  - smoothed ← smoothed + α(Δ − smoothed)，α = 1 − 2^(−1/4) = 0.15910，即半衰期 4 周。
  - 平均「年龄」为 (1 − α)/α ≈ 5.29 周，约等于 11.6 周的等权窗口，也就是「约 3 个月」（裁定 R-P7-33）。
  - 第一次推进（刚解除校准的那一周）直接取 smoothed = Δ。
  - weekIndex 相同或更早的调用会被忽略；Δ 不是有限数时也忽略。
  - 只在生效的「校准中」为假时推进（`Sources/Ingestion/AgeService.swift:119`）。
- **插值**：
  - 档中心节点 Δ = [−5, −2.5, 0, +2.5, +5]，依次是年轻二级、年轻一级、持平、偏老一级、偏老二级。
  - κ = [0, 0.05, 0.15, 0.35, 0.50]
  - σ = [1.15, 1.05, 1.00, 0.85, 0.70]
  - ρ = [0.3, 0.5, 0.7, 0.9, 1.0]
  - blend(Δ) 返回下档下标和上档权重（0 到 1）。相邻节点之间线性插值，不跳档。
  - Δ ≤ −5 封在年轻二级，Δ ≥ +5 封在偏老二级。
- **拄杖的滞回**（只在周更时推进，独立于插值，只看平滑后的 Δ）：没拄杖时，平滑 Δ ≥ 5 就拄杖；已经拄杖时，平滑 Δ < 4.5 才收杖。
- **锁定**：
  - 校准中 → 体型锁持平，同时小人画线稿（figureSketch + lockedBody）。
  - 关闭身体年龄 → 体型锁持平，不画年龄线稿（关闭优先于校准中），不透明度全实。关闭期间后台照常推进平滑，重新打开后直接显示平滑后的体型。

**更新节奏**：每周一次。当地周一 00:00 换周后，第一次满足「已存估计的 weekIndex 小于本周、且本次引擎输出不缺」的结算会推进。
- 同一周重复结算是空操作。引擎输出缺失的结算不推进，同一周后面的结算会补上。
- AgeEngine 升版会重算本周估计，但 `_bodyShape` 对同一周是空操作。
- 每次写场景快照时读取持久化的 `_bodyShape`。肉眼能看出的变化要几个月。

**缺数据**：
- 校准中，或从没周更过（smoothedDelta 为 nil）→ 持平档：κ 0.15、σ 1.00、ρ 0.7、不拄杖。
- 某周引擎输出缺失 → 体型不推进；如果从来没有过估计，就当场计算。
- 状态行解不开 → 按初值（持平）画。
- 关闭身体年龄 → 持平，但不画线稿。
- 佩戴不足或步数读不到造成的线稿 → 体型照常按平滑值画。

**代码位置**：`Sources/SceneEngine/BodyShapeSmoother.swift:11`、`:26`、`:35`、`:66`；`Sources/SceneEngine/BodyShape.swift:22`；`Sources/SceneEngine/BodyShapeState.swift:11`；`Sources/SceneEngine/SceneConstants+Scene.swift:39`、`:41`、`:43`、`:45`、`:48`、`:50`、`:60`；`Sources/SceneEngine/SceneComposer.swift:63`、`:68`；`Sources/Ingestion/AgeService.swift:101`、`:119`；`Sources/Ingestion/WeekIndex.swift:18`；`Sources/AppCore/SceneService.swift:705`；`Sources/SceneRendering/PlaceholderFigureStyle.swift:50`、`:52`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:73`、`:75`、`:84`；`Sources/WidgetCore/FocusActivityPresentation.swift:90`

**规格与代码不一致**：
1. 规格 10.2 自相矛盾。表头写「显示整数 Δ（第 6.4 节滞后后）」，并给了整数区间（≤ −4 / −3…−2 / −1…+1 / +2…+3 / ≥ +4）；同一节的「平滑」又写「按后验均值 Δ 的连续值线性插值（档中心为节点）」。代码采用后者：对连续 Δ 做指数平滑，节点取裁定值 −5 / −2.5 / 0 / +2.5 / +5，整数区间只当档名用。
2. BodyShapeState.caneOn 的注释还是旧阈值（平滑 Δ ≥ +4 拄杖、< +3.5 收杖），实际常量是 5 和 4.5。
3. 体型档和 6.4 的呈现类别口径不同。Δ = +2.5 已经是偏老一级（κ 0.35，明显弓背），而 |显示 Δ| ≤ 4 的人在呈现类别里仍叫「与同龄人持平」。只有拄杖和「偏老」用的是同一个阈值；但拄杖看平滑后的连续 Δ，类别看防抖后的整数 Δ，两者可能差几周。
4. 先后次序（影响很小）：规格写先插值、再平滑；代码先平滑 Δ、再插值。平滑后的 Δ 跨过节点时，两种次序的结果略有不同。

#### 不透明度 α（区间宽时小人略虚）

**画面上**：整个小人图层的不透明度。区间窄时全实（1.0），区间宽时略虚（最低 0.7）。
- 只要小人是线稿（佩戴不足、步数读不到、校准中三种来源都算），就不用 α，改用线稿固定的 0.55，下半身再乘 0.45。
- 关闭身体年龄时恒为 1.0。
- Live Activity 的姿态小人固定为 1。占位线稿仍按 0.55 画。

**代表什么**：这个身体年龄估计有多确定。小人越虚，越不确定。

**白话算法**：把年龄区间的半宽（± 几岁）换成透明度。±1.5 岁以内全实，±3 岁及以上最虚（70%），中间线性过渡。

**精确算法**：
- hw = (结算行 baselineAgeUpper − baselineAgeLower) / 2，下限 0。它就是周更 Δ 区间的半宽，不含当日状态项。
- α = clamp(1 − 0.3 × (hw − 1.5) / 1.5, 0.7, 1.0)。
  - 系数 0.3 是 2026-09-19 的裁定。规格原值 0.2 在 hw = 3 时给出 0.8，和「≥ 3 岁取 0.7」矛盾。
  - hw 不是有限数时，α = 1。
- 例（AgeIntervalPropagatorTests 的夹具：40 岁男，VO2 55、RHR 52、SRI 88、步速 1.4（w = 0）、SBP 112）：
  - 已做 VO2 校准：hw ≈ 2.067 → α ≈ 0.887。
  - 同一组输入、未做 VO2 max 实验室校准（偏置 +2.6）：hw ≈ 4.667 → α = 0.7。
  - 这个夹具带了 SBP，而生产代码不接 SBP，所以真实用户的数字会略有不同。

**更新节奏**：半宽每周变一次；AgeEngine 升版会让本周重算。每次写场景快照时从最新结算行读取。

**缺数据**：
- 线稿时 α 照算，但渲染用 0.55 代替。
- 还没有结算：hw = 0，α = 1；但这时小人本来就是校准中的线稿。关闭了身体年龄时例外，画 α = 1 的实线小人。
- 关闭身体年龄：α = 1。
- 缺失或 stale 的指标不进区间。所以数据越少，区间越窄，小人反而越实。全部缺失时区间为 [0, 0]，α = 1。
- 只有 VO2 max 有值且不 stale 时，才会加 ±2.6 的偏置。

**代码位置**：`Sources/SceneEngine/SceneComposer.swift:92`、`:119`；`Sources/SceneEngine/SceneConstants+Scene.swift:82`、`:84`、`:86`、`:90`；`Sources/AppCore/SceneInputsBuilder.swift:48`、`:94`；`Sources/Ingestion/SettlementCoordinator.swift:734`；`Sources/AgeEngine/AgeInterval.swift:25`、`:41`；`Sources/AgeEngine/AgeIntervalPropagator.swift:145`；`Sources/SceneRendering/PlaceholderFigureStyle.swift:59`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:100`、`:106`；`Tests/AgeEngineTests/AgeIntervalPropagatorTests.swift:202`、`:221`

**规格与代码不一致**：
1. 口径说明，不算偏离。规格 10.2 写明 α 的半宽「来自第 6.4 节的区间」，代码一致，用的是纯周区间。规格 6.5 没说状态项是否进 α，代码只把状态项用在年龄行括号的一侧。
2. 规格 6.4 说典型区间是 ±2–3 岁。但没做 VO2 max 实验室校准的典型用户，±2.6 的偏置会线性加上去，半宽约 4.7，α 落在下限 0.7。按公式这是正确行为，但「最虚」因此成了大多数用户的常态。(Since AgeEngine 3.7.0, 2 November 2026, spec 6.4 says about ±1–2 years with a calibration and about ±4 without one; ±4 still puts α at 0.7.)

### 日尺度：今晨状态

#### 坡度（坡角与坡面）

**画面上**：画面主对角线上的一面坡，有四档屏幕视角下的角度。Since 2 December 2026 (Roger: "那个路的坡度要有下坡、平地、上坡和很陡坡",
D-UI-24; SceneEngine 3.14.0) the four kinds of slope:

| 档 | 坡 | 角度 |
|---|---|---|
| Go | Downhill (下坡) | −6° |
| Steady | Flat (平地) | 0° |
| Care | Uphill (上坡) | 11° |
| Recover | Very steep (很陡的坡) | 18° |

Until then Go was flat (平地, 0°) and Steady a gentle slope (缓坡, 5°). 这些角度是初值，置信低，不是物理坡度。A downhill descends from
the upper left to the lower right, the way the figure faces and walks; u = 0 is still the left end, so on a Go day the figure starts at
the top and walks down. The road's low end stands on the composition's ground line on every tier (the left end on an uphill, the right
end on a downhill: `PlaceholderLayout`), so what stands under the road (the Notebook's handle) keeps its room.

Since 25 December 2026 (D-UI-26) the ground is **one straight line from the picture's left edge to its right edge**, at the slope's own
angle, through the road he walks (`PlaceholderLayout.groundY(at:)`), in every picture with a ground: no level piece beside the road, no
corner. Its lowest point is therefore at the edge of the picture, a little under the road's low end. The sky's piece keeps 0.95 of its
size and 4 pt from the line, at right angles to it, and moves along the sky where the line would come nearer (on the very steep hill
of the medium and the flat Lock Screen widget). The flat Lock Screen widget (accessoryRectangular) draws the four slopes at 0.55 of
their angle, where 18° from edge to edge would cross most of its height.

哪里画坡：
- app 满屏、systemSmall、systemMedium、StandBy（沿用 systemSmall）、锁屏 accessoryRectangular（单色 vibrant）都画。
- accessoryCircular 不画坡（PlaceholderLayout.showsGround 为假）。
- accessoryInline 改用坡度词。

画法规则：
- 占位渲染按真实的屏幕角度画坡线；画布放不下时缩短小人走的那段路，角度不变 (the line itself runs on to both edges).
- 单色和着色模式只靠角度读出档位，不靠颜色。
- 按 D-UI-3，最终美术由程序把同一块手绘草坡纹理按 −6 / 0 / 11 / 18° 裁出来，不分别画四张（the hill's wash is masked by the ground line, whatever its angle）。
- 拿不到档时画 Steady 的平地（0°; a 5° gentle slope until 2 December 2026），并改成虚线（见「坡面虚线」）。

**代表什么**：身体今天的「阻力」。
- Downhill (下坡, Go)：状态好，可以冲。
- Flat (平地, Steady)：平常。
- Uphill (上坡, Care)：比你最近 4 周的常态差，放慢。
- Very steep (很陡的坡, Recover)：身体可能正在对抗什么（急性预警期），该休息。

比较对象只是你自己最近 4 周，不和别人比。

**白话算法**：
- 把最近 7 晚的夜间心率变异性（HRV）取平均，和你自己过去 4 周的正常范围比。明显高于范围给 Go（下坡），在范围内给 Steady（平地），明显低于范围给 Care（上坡）。
- 急性层亮了黄灯，或最近 7 天里有过一次确认的红色预警，直接给 Recover（很陡的坡）。前提是今天这个「7 晚平均 vs 4 周范围」本身算得出来；算不出来就画虚线。
- 为了不来回跳，要越过范围边沿再多一点才换档。
- 数据把握不够，或者「有点不对劲」时，只会往 Steady（平地）那边收。

**精确算法**：
- **① 每晚的输入**：FeatureRow.swcHRV = lnRMSSD ?? lnSDNN。
  - WHOOP：ln rMSSD。
  - 只戴 Apple Watch：主睡眠区间内 RMSSD 样本的中位数。
  - 「只有 SDNN 的表」：按 watchProductType 判断，这台表在所有夜里从没写过 RMSSD 样本。代码注释列的机型是 Series 8–11、Ultra 1–3、SE。这类表在打分夜、且 SDNN 样本 ≥ 1 时取 ln SDNN。
- **② 合格夜**：同时满足下面几条。
  - isDetectorEligible：已打分，且不是校准夜。
  - 当夜有值。
  - 有效标签和 {EXOGENOUS, TRAVEL, TRANSIENT_IMMUNE, ALTITUDE, FEELING_UNWELL} 不相交。有效标签 = 行标签 ∪ 急性层的事后改标 ∪ 当夜 R1 判定的临时 EXOGENOUS。ALTITUDE 在生产里不打（`LabelSettings.swift:24`）。
  - 行下标不早于往回 28 行内最近一次 hardwareChanged 的行。

  TRAINING、LATE、WEEKEND、LUTEAL、CLOCK_SHIFT 这几类夜照常参与。
- **③ SWC 带**（ModelEngine 2.19.0）：
  - 激活条件：到昨夜为止，累计打分夜（含校准夜）≥ 28。没激活时不建带，也没有 7 日均值。
  - 从行下标 t ≥ 28 起，用 rows[t−28..<t]（不含当夜）建带。建好后每天用同样的 28 行窗重算（裁定 R-F1）。
  - 窗内合格夜 ≥ 14 才更新；不够就保留旧带，第二天再试。
  - 中心 C = 合格值的均值。半宽 w = max(0.5 × 样本 SD, 0.06)。窗里有任一合格的 SDNN 夜时，半宽下限改为 0.20。
- **④ 7 日均值 m7**：
  - m7 = rows[max(0, t−6)…t]（含当夜）合格值的均值。
  - 合格夜数要够：t < 56 时 ≥ 5，t ≥ 56 时 ≥ 3。不够则当天不可评估。
  - 逐日的带位置（m7 > C + w 为带上，< C − w 为带下）照样输出，但只给动作 D 和审计用，不进坡度。
- **⑤ 持续带的滞回**：m = 0.1，n = 1（裁定 R-P7-26 / H7，从预注册网格 m ∈ {0, 0.1, 0.2, 0.3} × n ∈ {1, 2, 3} 里选定）。
  - 当前在带内：m7 > C + 1.1w 变带上，m7 < C − 1.1w 变带下。
  - 当前在带下：m7 ≥ C − 0.9w 才回带内；同一天 m7 > C + 1.1w 时直接到带上。
  - 当前在带上：对称处理。m7 ≤ C + 0.9w 回带内；同一天 m7 < C − 1.1w 时直接到带下。
  - n = 1 的意思是满足一天就换。不可评估的日子不推进，也不清零。
- **⑥ 重置**：
  - 硬件更换：来源是设置里登记的 WHOOP 更换，或 Apple 按主睡眠心率样本的 productType 自动识别的换表（`HardwareChanges.swift:10`）。更换的那一行执行 swc = SWCState()（`EngineSnapshot.swift:212`），带和持续带都回到初值（带内）。要攒够更换后 ≥ 14 个合格夜才重建。
  - 连续缺失 > 60 天：按冷启动处理（`EngineSnapshot.swift:224`、`:231`）。清掉带，打分夜计数归零，要重新攒 28 个打分夜，SWC 层才再激活。
  - 连续缺失 15–60 天：只重置急性检测器，不重置带（`EngineSnapshot.swift:188`，R-14-1）。回来后，7 日窗先要凑够 3 个合格夜；28 行窗凑够 14 个合格夜之前，沿用缺失前的旧带。
- **⑦ 持续档**（AgeEngine 3.6.0，StatusItem.tier），按下面的顺序判定：
  1. 未打分、当夜 TRAVEL、或持续带不可评估 → 无档。
  2. 当夜急性黄（R2）或确认红 → Recover，不经滞回。
  3. 带下 → Care；带上 → Go；带内 → Steady。

  所以黄灯或红色的夜里，如果 7 日窗不足或带还没建立，结果仍然是无档（虚线），不是陡坡。
- **⑧ 显示档**（Insights 1.2.0，ReadinessPolicy.displayTier）：只在 haze 不为全、且持续档不为 nil 时才算（`DailyReportBuilder.swift:112`）。按顺序：
  1. 「有点不对劲」为 likely → Recover。
  2. 否则置信为 low → Go 和 Care 都收成 Steady；Recover、Steady 不动。
  3. 否则为 possible 且持续档是 Go → Steady。
  4. 其余情况 = 持续档。

  haze 为全时没有显示档。
- **⑨ 粘性**：同一周期第一次上屏的显示档会粘住，见「当日冻结与修订」。
- **⑩ 映射到场景**（SceneEngine 3.5.0）：
  - SettlementFacts.statusTier = 报告的显示档。没有报告的旧周期退回结算列的值。
  - effectiveStatusTier 在临时、未打分或 TRAVEL 时为 nil。这里用的是新鲜度改写之后的事实位。
  - SlopeTier (SceneEngine 3.14.0, 2 December 2026)：go → downhill −6°；steady 或 nil → flat 0°；care → uphill 11°；recover → very steep 18°。nil 时另外置 dashedGround。(Until then go → 平地 0°, steady 或 nil → 缓坡 5°. The raw values the snapshots store, "flat", "gentle", "uphill", "steep", did not change.)
- **只戴 Apple Watch（没有 WHOOP）的差异**：
  - 夜由 HealthKit 合成，周期号以 aw- 开头。
  - 手表没同步到起床之后 = PENDING（虚线）；已同步但算不出睡眠 RHR = UNSCORABLE（`AppleNightScoring.swift:15`）。
  - 只有 SDNN 的表走 ln SDNN，半宽下限 0.20。它只进坡度，不进主滤波、急性层和 Kiviniemi。T38 之前这类表没有坡度档。
  - 校准夜 = 从第一条 Apple 夜起、以及每次换表后的前 4 个打分夜。
  - 自动识别到换表按硬件更换处理，带重建。
  - 把夜间来源从 WHOOP 换到 Apple（或反过来）按更换处理，这一条代码还没做（`docs/progress.md` 第 122 行，T32 缺口 ②）。

**更新节奏**：每个周期结算时算一次。
- WHOOP：在 recovery 变成 SCORED 之后结算。重试以睡眠结束为起点：前 60 分钟每 5 分钟一次，60–240 分钟每 15 分钟一次，之后每小时一次。到当地 14:00 仍未打分，就转为临时结算（画虚线）；如果睡眠结束本身晚于 14:00，立即截止。打分之后再正式结算。
- 只戴 Apple Watch：手表同步到起床之后结算，同样以 14:00 截止。
- 首次上屏后当天冻结。同一快照展开出的组件时间线条目里，坡度不变；变的只有天气、位置、姿态和字幕。
- 以下情况回到虚线：app 的库里出现比结算更新的周期（WHOOP 一入睡就开新周期，同步到手机后就会出现）；或者结算超过 36 h。
- 组件快照过了生成后第一个当地 04:00，先回到占位线稿，等新的结算。

**缺数据**：拿不到档 → 画 Steady 的平地（0°; a 5° gentle slope until 2 December 2026）加坡面虚线，绝不拿昨天的档冒充；锁屏单行写「坡还没定」。触发情形：
- 等待打分或临时结算；无法评分。
- 跨时区出行（TRAVEL）：时区偏移变化 ≥ 2 h；向东每个时区算 1 天，向西 0.5 天，上限 7 天。
- 7 日窗的合格夜不足，包括急性黄灯、红色的夜。
- 带还没建立：前 28 个打分夜；硬件更换后再攒 14 个合格夜；缺失 > 60 天后重新攒 28 个打分夜。
- 库里已有今晨的新周期，但还没结算。
- 结算超过 36 h。

另外两点：
- 结算路径里恒有主睡眠。「没有睡眠记录」实际都来自新鲜度改写。
- 被判 EXOGENOUS（单夜饮酒一类）、TRAVEL、FEELING_UNWELL 的夜，不进带，也不进 7 日均值。

**代码位置**：`Sources/ModelEngine/FeatureRow.swift:370`、`:375`；`Sources/VitalsCore/AppleNightPhysiology.swift:25`；`Sources/Ingestion/AppleNightAssembler.swift:30`、`:41`、`:57`；`Sources/ModelEngine/ModelEngine.swift:183`；`Sources/ModelEngine/SWCBand.swift:26`、`:55`、`:78`、`:89`、`:97`、`:110`、`:123`、`:178`；`Sources/ModelEngine/EngineParameters.swift:169`、`:171`、`:174`、`:180`、`:187`、`:191`、`:193`、`:195`、`:202`；`Sources/ModelEngine/EngineParameters+SWC.swift:11`；`Sources/ModelEngine/SustainedBandState.swift:41`、`:82`；`Sources/ModelEngine/EngineParameters+SustainedBand.swift:14`、`:16`；`Sources/ModelEngine/ColdStartGate.swift:20`；`Sources/ModelEngine/EngineRunner.swift:153`、`:171`、`:405`；`Sources/ModelEngine/EngineSnapshot.swift:188`、`:212`、`:224`、`:231`；`Sources/Ingestion/LabelSettings.swift:24`；`Sources/AgeEngine/StatusItem.swift:18`、`:42`；`Sources/AgeEngine/AgeParameters+Status.swift:68`；`Sources/Insights/DailyReportBuilder.swift:112`；`Sources/Insights/ReadinessPolicy.swift:17`；`Sources/Ingestion/SettlementCoordinator.swift:773`；`Sources/Ingestion/AppleNightScoring.swift:9`、`:15`；`Sources/Ingestion/HardwareChanges.swift:10`；`Sources/AppCore/SceneInputsBuilder.swift:87`；`Sources/SceneEngine/SettlementFacts.swift:94`；`Sources/SceneEngine/SceneComposer.swift:26`；`Sources/SceneEngine/SlopeTier.swift:25`；`Sources/SceneEngine/SceneConstants+Scene.swift:16`；`Sources/SceneRendering/PlaceholderLayout.swift:28`、`:39`、`:53`；`Sources/VitalsCore/RetrySchedule.swift:18`、`:57`；`Sources/VitalsCore/ContextLabeler.swift:52`、`:71`

**规格与代码不一致**：
1. 规格 10.1（第 676–677 行）写「置信 low = 基线暂定或 haze 为部分 → 向 Steady 收一档」。代码按裁定 R-P7-E4，只有「累计有效 HRV 夜 < 21」才算 low；部分 haze 不压低置信，也不改坡度（readinessPartialReasons 为空，DailyReportBuilder.readinessHaze 把部分原因剔掉了）。规格正文没同步。
2. 规格 6.5（第 348 行）「急性层 R2 激活时固定为最低档」和 10.6「7 日窗 < 3 夜或带未建立 → 虚线」同时成立时，谁优先，规格没写。代码让无档优先：黄灯或红色的夜，如果 7 日窗不足或带未建立，画虚线而不是陡坡；likely 也不能把无档变成 Recover。
3. 规格 5.7（第 285 行）和第 58 行写「换夜间来源（WHOOP↔Apple）同样按更换处理（R-P7-I10）」，代码没实现（`docs/progress.md` 第 122 行，T32 缺口 ②）。现在没有设置入口；两种周期并存时，引擎读全部周期。
4. `Sources/VitalsCore/StatusTier.swift:11` 的注释把「7 日均值落在带下」写进了 Recover，实际带下是 Care。只是注释错了。
5. 规格 5.5 第一条原文「此后 60 日滚动或每 4 周重算」，已经被同一节的 R-F1 子条改成每天用 28 行重算，代码按 R-F1 实现。这不算冲突，只是原文还留着。

#### 精神头（眼睛亮度 ε、头部仰角、抬脚高度、步频）

**画面上**：小人身上的四个参数，按显示档四选一 (since LP4 Step C, 10 November 2026, the band comes from the current-energy reading, not the morning's display tier; the four vectors are unchanged)：

| 档 | 眼睛亮度 ε | 仰角 | 抬脚 | 步频 |
|---|---|---|---|---|
| Go | 1.0 | +8° | 1.0 | 1.10 |
| Steady | 0.8 | +3° | 0.85 | 1.00 |
| Care | 0.6 | −3° | 0.6 | 0.90 |
| Recover | 0.4 | −8° | 0.4（拖着腿） | 0.80 |

- ε 是眼睛高光的不透明度。仰角作用在颈关节上，正值为抬头。抬脚乘在骨架默认的抬脚高度上。步频只乘在 app 满屏的肢体动画上。
- 组件只画静帧：ε、仰角、抬脚看得出来，步频不起作用。accessoryCircular 没有坡，要靠小人的精神头读出状态。
- 占位渲染的近似画法：
  - ε → 头旁一颗星的不透明度。
  - 仰角 → 整体倾斜 −pitch × 0.5，即 +8° 后仰 4°、−8° 前倾 4°，叠加在体型前倾 κ × 40° × 0.5 之上。
  - 抬脚 → 身高 0.88 + 0.12 × 抬脚。app 内走或跑时起伏 |sin 2πφ| × 0.05 × 抬脚；站、坐、歇时改为呼吸缩放 1 + 0.02 sin 2πφ。
  - 步频 → 关键帧相位的速度。
- 按 D-UI-3，最终美术由程序转动手绘切件来表达四档，不画多套。

**代表什么** (LP4 Step C, SceneEngine 3.11.0, 10 November 2026): how much energy the person has **now**. Until then it was the slope's tier (原文：「它和坡度来自同一档……合起来读作『路很陡，他也确实累了』」). The slope is this week against the person's month; the spirit is this hour, so "a steep road, and a second wind this afternoon" can be drawn, and so can "a flat road, and a heavy evening".

**白话算法**: if the person answered the energy question of "How do you feel?" in the last 3 hours (and has not slept since, and it is not past 4 AM), the figure shows that answer: 1 drained, 2 low, 3 steady, 4–5 high. Otherwise it shows an estimate from the body, from the same forecast as the sky: low or drained exactly when it rains, high when it is clear. With neither (no sleep record this morning, so no forecast) it is unknown and draws the steady vector. On an acute yellow or red day it is never above steady. Head up, bright eyes and light steps for high; head down, dull eyes and dragging feet for drained.

**精确算法**：
- `SceneComposer.compose` under `SpiritPolicy.currentEnergy` (the composition root's since Step C): `spirit` = `CurrentEnergyInputs.drawnReading(at: now).spirit`, the reading of `CurrentEnergyPolicy.reading` (newest valid answer, `validity` 3 h, cut by `knownSleepStarts` and `spiritHorizon`, corrections within 5 min; else the predicted timeline `CurrentEnergyPolicy.predictedTimeline` gated by `facts.hasSleepRecord`; else unknown) capped by `SpiritReading.capped(at:)` at `SceneConstants.Scene.CurrentEnergy.strainCeiling` (`.steady`) when `facts.isAcuteStrain`. `SceneParameters.spiritReading` carries the drawn reading (source reported / predicted / unknown, band, value, times, `uncappedBand` when capped). The slope's tier is never read. `SpiritBand.spirit` maps the band to the four vectors; unknown draws Steady.
- The expansion (`SceneTimelineBuilder`) takes the reading at every entry from `SceneSnapshot.currentEnergyInputs` and adds `CurrentEnergyInputs.changeTimes` (answers' ends and availability, predicted changes, the horizon) as entry times, so widgets change the spirit on time.
- The rollback `SpiritPolicy.morningTier` keeps `SpiritMapper.spirit(for: effectiveStatusTier)` (nil → Steady) bit for bit as SceneEngine 3.10.0, with `spiritReading == nil` (`MorningTierGoldenTests`).
- 四档数值在 SceneConstants.Scene.SpiritByTier 里，是初值，属于产品判断，置信低。
- 步频只进 KeyframeClock：
  - 相位 φ = (t × cadenceScale × 基准频率) mod 1，t = timeIntervalSinceReferenceDate。
  - 基准频率：走路 1.0 Hz，跑步 1.5 Hz，翻书 0.25 Hz，站和歇的呼吸 0.2 Hz。
  - 不是有限数时 φ = 0。
- app 屏最短帧间隔 1/30 s。组件里 keyframePhase 恒为 0。
- 开了「减弱动态效果」（Reduce Motion）时，SceneRenderContext.resolved 关掉肢体动画和连续位移：animatesLimbs = false，起伏为 0，呼吸缩放为 1。

**更新节奏**: at each refresh (a check-in with an energy answer refreshes at once and reloads the widget, at most 3 times a day, LP4-D16), and between refreshes at the instants the snapshot carries (an answer's end, each predicted change, the 04:00 scene day end), in the app and the widgets alike. 步频动画只在 app 满屏逐帧播放。

**缺数据**: the slope's missing states (waiting for a score, unscorable, TRAVEL, band not established, thin 7-day window, stale settlement) no longer touch the spirit. No valid answer → the estimate; no estimate either → unknown, the Steady vector (0.8 / +3° / 0.85 / 1.00) and the words "not known yet", never "steady". Placeholders and the no-data frame carry `SpiritReading.notAssessed` (same words). A missing spirit sets no line-art flag. 小人是线稿时，精神头参数照算，但人物图层改用线稿的淡度。

**代码位置**：`Sources/SceneEngine/SpiritMapper.swift:8`；`Sources/SceneEngine/Spirit.swift:4`；`Sources/SceneEngine/SceneConstants+Scene.swift:69`、`:71`、`:73`、`:75`；`Sources/SceneEngine/SceneComposer.swift:31`；`Sources/SceneRendering/PlaceholderFigureStyle.swift:51`、`:52`、`:55`、`:63`、`:64`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:73`、`:84`、`:86`、`:93`、`:95`；`Sources/SceneRendering/SceneRenderContext.swift:52`；`Sources/AppCore/KeyframeClock.swift:21`；`Sources/AppCore/AppCoreConstants+Screen.swift:13`、`:22`

**规格与代码不一致**：
1. 规格写 ε 作用在眼睛高光上、仰角作用在颈关节上。现在只有占位渲染，用头旁的星星和整体倾斜来近似；代码自己标了占位，等真美术替换。
2. 规格 10.8（第 994 行）的「神态覆盖层（4）」已被较新的 D-UI-3 取代（程序转动切件，不画多套），规格没同步。

#### 线稿态总览（报告 haze → 四个画面标志）

**画面上**：四个可以叠加的画面标志：
- 坡面虚线（dashedGround）
- 天空空白（emptySky）
- 小人线稿（figureSketch）
- 体型锁持平（lockedBody）

坡和小人是两套互不覆盖的画面语言：
- haze 为「全」时动坡：坡画虚线、没有档；没有睡眠记录时再加天空空白。
- haze 为「部分」时只动小人：小人画线稿或锁体型，坡度照常。(Since 9 November 2026, SceneEngine 3.10.0: partial haze only locks the body for calibration; the figure is sketched only with none of today's data, see the note at the top.)

**代表什么**：数据不全时，画面用「没画完」的形状说「今天还不知道」，绝不拿旧值冒充今天。

**白话算法**：每天的报告带一个「朦胧度」，分清楚、部分、全三档。
- 全：今天的状态判断不了，坡画成虚线。
- 部分：状态能判断，但小人身上的数据不全（手表佩戴、健康 App、身体年龄），小人画成线稿，坡照常。

**精确算法**：
- **HazeResolver**（Insights 1.2.0）按 HazeFacts 列出原因，输出按 HazeReason 枚举的顺序排列：
  - 临时结算 → awaitingScore；不是临时但未打分 → unscorable。
  - 昨夜没有主睡眠 → noSleepRecord。
  - 当夜 TRAVEL → travelNotAssessed。
  - 带未建立 → bandNotEstablished；带已建立但 7 日均值算不出 → weekWindowThin。
  - 没有 Apple 日聚合 → appleDataUnavailable；有聚合但上一个白天窗里有心率的 5 分钟桶 < 120 个（< 10 小时）→ watchWearLow。
  - 身体年龄校准中 → bodyAgeCalibrating。
  - stale：在报告里恒为 false。
- bandEstablished = SWC 层已激活 ∧ ¬(逐日带不可用 ∧ 7 日均值可算)（`DailyReportBuilder.swift:73`）。
- 分档：原因里含 awaitingScore、unscorable、noSleepRecord、travelNotAssessed、weekWindowThin、bandNotEstablished、stale 任一 → 全；否则只要有原因 → 部分；没有原因 → 清。「全」和「没有显示档」是同一回事（不变式）。
- 结算路径恒传入主睡眠（SettlementCoordinator 写 hasSleepRecord: true）。noSleepRecord 只出现在一种情况：引擎升版后按库重建历史报告（`InsightsService.swift:182`、`DailyReportAssembler.swift:88`），而那一晚配不到主睡眠。
- **场景侧的反映射**（SceneInputsBuilder.facts）：
  - awaitingScore → isProvisional。
  - awaitingScore 或 unscorable → !isScored。
  - noSleepRecord → !hasSleepRecord。
  - travelNotAssessed → isTravel。
  - watchWearLow 或 appleDataUnavailable → !watchWornYesterday。
  - bodyAgeCalibrating → isAgeCalibrating。
  - statusTier = 显示档。带未建立和 7 日窗不足没有对应的事实位，靠显示档为 nil 画虚线。
- **新鲜度改写**：今晨待打分、或结算陈旧 36 h → isProvisional、!isScored；陈旧时再加 !hasSleepRecord。isProvisional 为真时，字幕行换成「等待 WHOOP 打分」（aw- 周期为「等待昨晚的数据」）；需要重连时为「需要重新连接 WHOOP」（`SubtitleComposer.swift:43`）。
- **SceneComposer 的落点**：
  - 档为 nil → dashedGround。
  - !hasSleepRecord → dashedGround + emptySky，天气置 nil，睡眠项从 0 出发。
  - 天气为 nil → emptySky。
  - 今天日内桶没有任何步数样本（stepsNow 为 nil）→ u = 0，不画投影。
  - 9 November 2026 (SceneEngine 3.10.0): figureSketch ⇔ ¬hasSleepRecord ∧ stepsNow == nil ∧ ¬isScored (none of today's data).
    !watchWornYesterday no longer changes the picture.
  - 关闭身体年龄或年龄校准中 → lockedBody（3.10.0 起校准不再加 figureSketch），位置照算。
- ReportSceneConsistencyTests 逐日断言 SketchFlags 与 haze（加上今天有没有步数，3.10.0）的映射一致。

**更新节奏**：haze 随每次（重新）结算的报告算一次。新鲜度（待打分、36 h 陈旧）和 stepsNow 在每次场景刷新时判断。组件快照到生成后第一个当地 04:00 过期。

**缺数据**：它本身就是缺数据的表达。没有报告的旧周期，按结算行的事实位画，用同一张映射表；佩戴按结算时的心率桶 ≥ 120 判断。

**代码位置**：`Sources/Insights/HazeResolver.swift:21`、`:28`；`Sources/Insights/HazeReason.swift:27`；`Sources/Insights/DailyReportBuilder.swift:70`、`:73`、`:84`；`Sources/Insights/NightCoverageAssessor.swift:33`；`Sources/Insights/InsightsConstants+Coverage.swift:8`；`Sources/Ingestion/SettlementCoordinator.swift:751`；`Sources/Ingestion/DailyReportAssembler.swift:88`；`Sources/AppCore/InsightsService.swift:182`；`Sources/AppCore/SceneInputsBuilder.swift:63`、`:74`；`Sources/AppCore/SubtitleComposer.swift:43`；`Sources/SceneEngine/SketchFlags.swift:12`、`:14`、`:16`、`:18`；`Sources/SceneEngine/SceneComposer.swift:26`、`:37`、`:47`、`:53`、`:63`；`Tests/AppCoreTests/ReportSceneConsistencyTests.swift:13`

**规格与代码不一致**：
1. 陈旧：规格表（第 952 行）写「快照超过 36 h → 坡面虚线」。代码按「未打分 + 无睡眠记录」来画，结果是坡面虚线 + 天空空白 + 睡眠项归 0；HazeResolver 自己的注释表也这么写。另外，报告里 stale 恒不出现（isStale 恒为 false），只在场景读报告时由新鲜度改写。
2. 代码另有规格表外的触发：今天日内桶没有任何步数样本，也画小人线稿；预报输入缺失（天气为 nil），也画天空空白；组件到 04:00 过期，换成占位。
3. 带未建立、且 7 日均值也算不出时（SWC 层已激活，比如硬件更换后的头几夜），原因记为 weekWindowThin（文案「这一周的夜晚太少」），而不是 bandNotEstablished。SWC 层还没激活时（冷启动的前 28 个打分夜），一律记 bandNotEstablished。

#### 坡面虚线（dashedGround）

**画面上**：
- 坡线改成虚线。占位画法：1.5 pt 描边，虚线 [6, 4]，线的不透明度 0.6，坡面不填色。
- 坡角固定为缓坡 5°，精神头取 Steady。
- 锁屏单行写「坡还没定」，旁白追加「坡还没定」。
- 对照：正常坡线是 2.5 pt 实线，坡面有沙色填色。单色和锁屏模式下所有坡都不填色，虚线坡和实线坡只差线型、线宽和不透明度。
- 由新鲜度改写触发时，字幕行同时显示「等待 WHOOP 打分」或「等待昨晚的数据」；需要重连时为「需要重新连接 WHOOP」。

**代表什么**：今天的状态还没判断（或判断不了）。这面坡不代表任何档位。

**白话算法**：只要拿不到今天的档位，就把坡画成中间角度的虚线。拿不到的情形包括：还在等打分、打不了分、正在跨时区出行、数据太少、新的一晚已经开始但还没算完、结算已经过期。

**精确算法**：
- dashedGround ⇔ effectiveStatusTier == nil ∨ !hasSleepRecord。在生产路径里，后者成立时前者必然也成立。
- effectiveStatusTier == nil ⇔ isProvisional ∨ ¬isScored ∨ isTravel ∨ 报告显示档为 nil（haze 为全）。
- 具体来源：
  - WHOOP 的 recovery 为 PENDING（等打分）或 UNSCORABLE。
  - 只戴 Apple Watch：手表没同步到起床之后 = PENDING；已同步但主睡眠心率桶不够、算不出睡眠 RHR = UNSCORABLE。
  - 当地 14:00 截止时仍未打分 → 临时结算（画虚线，不算上过屏）。
  - TRAVEL：时区偏移变化 ≥ 2 h；向东每个时区 1 天，向西 0.5 天，上限 7 天。
  - 带未建立，或 7 日窗不足。急性黄灯、红色的夜也算在内，因为 StatusItem 先判带的位置。
  - 库里已有比结算更新的周期（今晨待打分，freshness = pendingNewerCycle）。
  - 结算距今 > 36 h（stale）。
- 占位渲染：PlaceholderPalette 在 monochrome 或 dashedGround 时令 groundFill = nil；dashedGround 时 lineOpacity = 0.6。PlaceholderBackdrop 改用 sketchStrokeWidth 1.5 和 dashedGroundPattern [6, 4]。

**更新节奏**：随快照。坡度态当天不变。一天里的典型顺序：
1. WHOOP 的新周期同步进库（入睡后），或组件过了当地 04:00 → 虚线或占位。
2. 结算 → 当天的档，之后粘住。

临时结算的那个下午一直是虚线，直到 WHOOP 补上打分、正式结算。

**缺数据**：它就是缺档时的画法。以下几段时间里天天是虚线坡：冷启动的前 28 个打分夜；硬件更换后约 14 个合格夜；连续缺失 > 60 天后重新攒的 28 个打分夜。

**代码位置**：`Sources/SceneEngine/SceneComposer.swift:27`、`:37`；`Sources/SceneEngine/SettlementFacts.swift:94`；`Sources/SceneEngine/SlopeTier.swift:25`；`Sources/AgeEngine/StatusItem.swift:42`；`Sources/SceneRendering/PlaceholderBackdrop.swift:60`；`Sources/SceneRendering/PlaceholderPalette.swift:48`、`:59`；`Sources/SceneRendering/SceneTheme.swift:90`、`:92`、`:94`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:108`；`Sources/AppCore/SceneInputsBuilder.swift:77`、`:106`；`Sources/AppCore/AppCoreConstants.swift:92`；`Sources/AppCore/SubtitleComposer.swift:43`；`Sources/Ingestion/AppleNightScoring.swift:15`；`Sources/VitalsCore/RetrySchedule.swift:18`；`Sources/VitalsCore/ContextLabeler.swift:71`

**规格与代码不一致**：规格只说「坡面画成虚线」，占位实现另外去掉了坡面填色。单色模式下本来就不填色，此时虚线坡只剩一条更细、更淡的虚线。规格没说填色，这属于实现上的补充。

#### 小人线稿（figureSketch）与体型锁（lockedBody）

**画面上**：人物图层改用固定的淡度。
- 占位实现：整体不透明度 0.55，上半身全显，往下 14% 的高度渐淡到 0.45 倍（实际不透明度约 0.25），脚仍踩在坡线上。背包不用珊瑚色，改为墨线 0.45。忽略年龄区间带来的不透明度。
- 规格要求「只有描边、无填色」，占位仍是实心 SF Symbol 加渐隐遮罩，没做描边化。
- 两种来源，画法不同：
  - 手表或步数缺失 → 停在起点 u = 0，不画虚线投影。
  - 只是身体年龄在校准中（手表和步数都在）→ 小人照常按步数走到 u，投影照画，只是画成线稿并锁体型。
- 体型锁时体型固定在持平档；年龄校准中，组件里点小人显示「校准中」，app 首页条目给早期估计。
- 坡度和精神头照常。

**代表什么**：小人身上的数据（今天走了多少、身体年龄）暂时不可信；坡度仍然可信。

**白话算法**：
- 昨天手表戴得不够久、读不到健康 App、或今天还没有任何步数数据时，小人画成半成品线稿，站在起点不动。
- 身体年龄还在校准时，小人也是线稿，体型先固定在持平，但照样按今天的步数往前走。

**精确算法**：
- Since 9 November 2026 (SceneEngine 3.10.0, Roger's decision): figureSketch ⇔ ¬hasSleepRecord ∧ stepsNow == nil ∧ ¬isScored
  (`SceneComposer.hasTodayData` is false), whatever the calibration, the opt-out or yesterday's wear; position = 0 and
  projected = nil whenever stepsNow == nil. lockedBody ⇔ isAgeCalibrating ∨ bodyAgeOptOut. The rule below is the one before.
- (Until 3.9.0) figureSketch ⇔ ¬watchWornYesterday ∨ stepsNow == nil ∨ (isAgeCalibrating ∧ ¬bodyAgeOptOut)。
  - 前两种来源 → position = 0，projected = nil（`SceneComposer.swift:53–59`）。
  - 第三种来源只加 figureSketch + lockedBody，位置和投影照算（`SceneComposer.swift:65–66`）。
- figureSketch 时，SceneTimelineBuilder 不累积会话预期的 Δu（`SceneTimelineBuilder.swift:97`），旁白也不读位置。
- watchWornYesterday = 有 Apple 日聚合 ∧ 上一个白天窗里有心率的 5 分钟桶 ≥ 120 个（10 小时）。
- stepsNow = 从今晨主睡眠结束起（只认 20 h 内结束的；否则从当地零点起）、对齐到 5 分钟栅格的各桶步数之和。桶里都没有步数样本时为 nil。
- isAgeCalibrating = AgeEngine 的 CalibrationGate 还没首次解除。四道门：打分夜 ≥ 21；SRI ≥ 4 个有效周；VO2 max 近 8 周 ≥ 1 条且累计 ≥ 3 条；步速近 8 周里 ≥ 4 周有样本。VO2 和步速两门在首个打分日起满 56 天仍 0 样本时豁免。一旦解除就锁存，不再回到校准中。
- 体型：BodyShapeSmoother.shape(isCalibrating: 校准中 ∨ 关闭) → .level（持平）。
- 关闭身体年龄 → 只加 lockedBody：不画线稿，不透明度全实，年龄行为空。
- 还没有任何结算（T36）→ 用 unsettledFacts：watchWornYesterday = true，isAgeCalibrating = true → figureSketch + lockedBody，位置按参照阶梯照走。关闭身体年龄时不画线稿。
- 部分 haze 不压低置信，也不改坡度（裁定 R-P7-E4）。

**更新节奏**：随快照。佩戴和年龄校准在结算时定；stepsNow 在每次场景刷新时重算。场景刷新本身没有 10 分钟限制；组件因位置或姿态变化的 reload 至少隔 10 分钟，每天 ≤ 24 次。

**缺数据**：它就是缺手表或年龄数据时的画法。新用户在年龄校准期一直是线稿，但会随步数往前走。这段时间至少要 21 个打分夜、SRI 4 个有效周；VO2 和步速可能要等到第 8 周的豁免。

**代码位置**：`Sources/SceneEngine/SceneComposer.swift:53`、`:57`、`:63`、`:66`、`:68`；`Sources/SceneEngine/SceneTimelineBuilder.swift:97`；`Sources/SceneEngine/BodyShapeSmoother.swift:27`；`Sources/SceneRendering/SceneVocabulary.swift:49`；`Sources/AppCore/SceneInputsBuilder.swift:123`、`:249`；`Sources/AppCore/SceneService.swift:308`、`:489`；`Sources/AppCore/AppCoreConstants.swift:16`；`Sources/AgeEngine/CalibrationGate.swift:18`；`Sources/AgeEngine/AgeParameters+Display.swift:44`、`:50`；`Sources/Insights/NightCoverageAssessor.swift:33`；`Sources/Insights/InsightsConstants+Confidence.swift:14`；`Sources/SceneRendering/PlaceholderFigureStyle.swift:58`、`:59`；`Sources/SceneRendering/PlaceholderFigure.swift:57`；`Sources/SceneRendering/PlaceholderPalette.swift:62`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:78`、`:100`、`:106`

**规格与代码不一致**：
1. 规格 10.6 的表没列「今天日内桶还没有任何步数样本」这个触发。代码会因此画线稿、停在起点，例如刚起床、手表还没同步步数的时候。
2. 规格第 953 行要求线稿「只有描边、无填色」，占位渲染仍是实心符号加渐隐，等真美术。
3. 旁白的注释写「小人停在起点不是数据」，但年龄校准中的线稿小人并不停在起点：画面画出了位置和投影，旁白却不读位置，读屏用户少了一项信息。
4. 规格 10.1 把「haze 为部分」算进置信 low，代码不算（同坡度一节的第 1 条）。

#### 陈旧、待打分与组件过期占位

**画面上**：四种「不是今天的」画法。
- **(a) 结算超过 36 h**（比如 WHOOP 断连、需要重新授权）：坡面虚线 + 天空空白 + 睡眠项归 0。字幕行写「等待 WHOOP 打分」；aw- 周期写「等待昨晚的数据」；需要重连时写「需要重新连接 WHOOP」。
- **(b) 库里已有比结算更新的周期**（今晨待打分）：坡面虚线；天空看今晨的主睡眠在不在库里。字幕同 (a)。
- **(c) 组件快照过了生成后第一个当地 04:00**：换成占位线稿：
  - 缓坡虚线、天空空白、小人线稿停在起点、体型持平、站着看路、Steady 精神头。
  - 字幕位置写「打开 Longroad」。
  - 只有这一种占位保留专注按钮。
  - 另有三种占位画同一张线稿：「需要更新 app」（字幕写「打开 Longroad 完成更新」）、「还没有场景」、「库打不开」（后两种都写「打开 Longroad」）。
- **(d) 还没有任何结算**（新装、只戴 Apple Watch 还没打过分、WHOOP 未连接）：坡面虚线、小人线稿、体型锁、没有档、没有年龄行。位置（按参照阶梯）和姿态照画。The line says 「等待昨晚的数据」 until 14:00 and 「今晚戴着表睡」 after it (`SubtitleComposer.AwaitedNight`, 25 December
  2026); 「等待 WHOOP 打分」 only for somebody whose nights come from WHOOP.

**代表什么**：画面上的判断是不是「今天的」。过期了就退回线稿，而不是一直挂着昨天的坡。

**白话算法**：超过一天半没有新结算，或者今天的新一晚已经出现但还没算完，或者组件过了凌晨 4 点还没收到新画面，就一律退回「还不知道」的线稿。

**精确算法**：
- **SceneInputsBuilder.freshness**：
  - now − settledAt > 36 h → .stale（优先判断）。
  - 否则，如果库里最新的周期（近 3 天的周期里 start 最晚的那个）不是结算周期，且它的 start 晚于结算那一觉的 start → .pendingNewerCycle(hasSleepRecord)。hasSleepRecord 看库里有没有一条已结束的非小睡记录，start ≥ 新周期 start − 入睡容差。
  - 其余 → .current。
- .stale 和 .pendingNewerCycle 都把事实位改写成 isProvisional、¬isScored：档作废，画虚线，字幕换成系统状态句。.stale 再加 ¬hasSleepRecord。
- 只有 .current 且报告有显示档时，才记「上过屏」（`SceneService.swift:554`）。
- **组件**：
  - SceneWidgetPlanner 只展开到 horizon(after: generatedAt)，即生成时刻之后（严格之后）的第一个当地 04:00。过了就给 SceneWidgetPlaceholder.stale：sketch = dashedGround + emptySky + figureSketch + lockedBody，坡 gentle，精神头 steady，姿态 standing，u = 0，体型 level。
  - 条目没到封顶数时，还会在 04:00 自己补一条过期占位作为锚点。
  - 占位不自己重试，等主 app 写入新快照后 reload；「库打不开」的占位 30 分钟后重试。
- **(d)** 用 unsettledFacts（isProvisional = true），周期号为 unsettled。Whose nights these are is read from the person's choice, else from the latest cycle on
  record (`SceneService.awaitedNight`), because the cycle's name does not say it.

**更新节奏**：新鲜度在每次场景刷新时判断；组件每天当地 04:00 过期。

**缺数据**：它本身就是缺新数据时的画法。

**代码位置**：`Sources/AppCore/SceneInputsBuilder.swift:103`、`:106`、`:109`、`:123`；`Sources/AppCore/SettlementFreshness.swift:5`；`Sources/AppCore/AppCoreConstants.swift:75`、`:78`、`:80`、`:92`、`:104`；`Sources/AppCore/SubtitleComposer.swift:43`；`Sources/AppCore/SceneService.swift:304`、`:504`、`:554`；`Sources/WidgetCore/WidgetCoreConstants.swift:13`、`:18`；`Sources/WidgetCore/SceneWidgetPlanner.swift:20`、`:40`；`Sources/WidgetCore/SceneWidgetPlaceholder.swift:20`、`:29`、`:34`；`Sources/Insights/DailyReportBuilder.swift:84`

**规格与代码不一致**：
1. 规格 10.6 只有「快照超过 36 h → 坡面虚线」这一种陈旧。代码陈旧时还把天空置空；另有组件侧的 04:00 过期占位和四种占位，规格的线稿态表都没列。
2. 报告的 haze 原因 stale 在库里的报告中永远不出现，只在场景侧由新鲜度改写。
3. Closed on 25 December 2026 (D-UI-25): before the first settlement everybody read 「等待 WHOOP 打分」, whatever they wore.

#### 「有点不对劲」possible / likely（没有独立画面）

**画面上**：没有任何独立表达，不出符号、文字、颜色、字幕。它只通过显示档改变坡度和精神头 (the spirit only until LP4 Step C, 10 November 2026: it now follows current energy)：
- possible → 坡度上限为缓坡：平地收成缓坡；上坡、陡坡不动。
- likely → 陡坡（Recover）。

级别、超出的通道、连着几夜、可能的日常原因，只在详情层（数据产品）里出现。possible 永远不推送。likely 和急性红色事件期是同一件事；红色推送可能被规则抑制，但坡照样画陡。

**代表什么**：几项夜间指标同时或连续明显偏离你自己的平常范围。可能是身体在对抗什么，也可能只是喝酒、晚睡、过热之类的日常原因。possible 是「有点不对劲」，likely 是「很可能不对劲」（已经确认报过红色）。

**白话算法**：
- 看今晚的睡眠静息心率、呼吸率、皮温、HRV，有没有明显偏离你自己的平常范围。
- 两项以上同时偏、连着两晚都有偏、或急性层亮了黄灯，就算「有点不对劲」，今天不给平地。
- 最近 7 天里有过一次没被撤销的确认红色，就算「很可能」，直接陡坡。前提是今天的坡本身有档。

**精确算法**：
- **OffSignalGrader**（Insights 1.2.0）。生产设置：θ = 2.75，任意通道，门扣住不算。从 Insights 1.1.0 起生效（裁定 R-P7-E46，macOS run #41 确认）。
- **超出通道**：
  - 睡眠 RHR z ≥ 2.75。
  - 呼吸率 z ≥ 2.75。
  - 皮温 z ≥ 2.75；R4 热夜不算。
  - ln rMSSD z ≤ −2.75。
- **z 怎么算**：用滞后稳健基线。
  - 基线窗 rows[t−21…t−7]，共 15 夜；取中位数和 1.4826 × MAD。≥ 10 个有效夜才有基线。
  - 女性黄体期的夜用同相位分层窗；不足 10 夜时退回标准窗。
  - 皮温先减去 60 日滚动中位数去趋势。
  - 分母下限：呼吸率 0.3 rpm；皮温男 0.2 °C、女 0.3 °C；ln rMSSD 0.05。睡眠 RHR 不设下限。
  - 缺 z 的通道既不算超出，也不算正常。
- **likely** ⇔ 行下标 [t−6, t] 内有确认红（cusumIsRed），且那一夜此刻没被 R3 改标为 TRANSIENT_IMMUNE。
- **possible** ⇔ 不是 likely，并且满足下面任一条：当夜急性黄；当夜超出的通道 ≥ 2 个；当夜 ≥ 1 个通道超出，且前一行也有 ≥ 1 个通道超出。确认层门扣住（cusumGateWithheld）不算。历史只取 [t−6, t−1] 的引擎输出。
- **对显示档的作用**（只在持续档不为 nil 时）：
  - likely → Recover，adjustment 记为 possibleOffSignal。
  - possible 且持续档为 Go → Steady；置信 low 也成立时记为 lowConfidence。
  - possible 对 Steady、Care、Recover 没有影响。
- 当夜标了「身体不适」（FEELING_UNWELL），只在详情层加一句，不改级别；但这一夜不进 SWC 带和 7 日均值。

**更新节奏**：每次（重新）结算时与报告一起算。画面上的效果随显示档粘住。

**缺数据**：
- 缺基线或缺观测的通道不计。
- 只戴 Apple Watch 的夜，缺呼吸率或腕温时这些通道没有 z，更难成为 possible。只有 SDNN 的表没有 ln rMSSD 的 z。
- 冷启动：滞后基线要 ≥ 10 个有效夜；急性黄从首个打分日起的第 5 周（第 28 天）才开始判；确认红要 ≥ 56 个打分夜。
- 持续档为 nil（7 日窗不足、带未建立等）时，likely 也画不成陡坡，画的是虚线。

**代码位置**：`Sources/Insights/OffSignalGrader.swift:35`、`:53`、`:57`、`:59`、`:69`、`:77`；`Sources/Insights/OffSignalSettings.swift:56`；`Sources/Insights/InsightsConstants+OffSignal.swift:7`；`Sources/Ingestion/OffSignalAssembler.swift:17`、`:25`、`:31`；`Sources/Insights/ReadinessPolicy.swift:20`、`:29`；`Sources/Insights/DailyReportBuilder.swift:112`；`Sources/ModelEngine/EngineParameters+Detection.swift:12`、`:17`、`:21`；`Sources/ModelEngine/EngineParameters+AcuteScale.swift:36`、`:39`、`:42`；`Sources/ModelEngine/AcuteTuning.swift:135`、`:225`；`Sources/AppCore/AcutePushPolicy.swift:17`

**规格与代码不一致**：
1. 规格 7.1 与代码一致。计划 R-P7-28 的原口径（z 过 ±2、同一通道连续 2 夜、门扣住算 possible）已被 R-P7-E46 的第二次口径取代。但 InsightsConstants+OffSignal.swift 里还留着 outOfRangeZ = 2.0 等旧常量，全仓没有引用，是死常量，容易误读。
2. 规格 7.4 说「likely 就是急性红事件期，推送照急性规则，两者逐日一致」。级别确实逐日一致，但红色推送另有几种抑制：身体不适、急性交给 WHOOP、设备不一致、收紧级。被抑制推送的红夜照样是 likely，坡照样画陡。

#### 急性层黄灯 / 确认红色（没有独立画面）

**画面上**：画面没有任何预警表达，不出文字、符号、颜色、字幕行。它的作用只有三处：
- 坡度变成陡坡 18°，精神头变成 Recover（低头、眼神暗、拖着腿）。
- 静坐 ≥ 10 分钟时，姿态从「坐着读书」改成「歇着」。
- 急性激活期的动作行只可能出动作 D（来自 D 自己的非急性来源），否则是空行。

红色另走推送通知：当地 07:00–22:00 立即发，否则顺延到 07:00；app 在前台时是横幅。推送可能被抑制。

**代表什么**：夜间睡眠心率连续偏高，并伴有呼吸率或皮温升高，像身体在对抗感染之类的负荷。黄灯是候选，只记录；红色是统计上确认，并推送。

**白话算法**：
- 连着两晚睡眠心率明显偏高，其间呼吸率或皮温也升高过，那晚就亮「黄灯」，当天坡画陡。
- 再经过累积统计确认、并有呼吸率或皮温的佐证，就报「红色」并推送。从红色那晚起 7 天，坡都是陡的；除非后来判定只是疫苗类的短暂反应而撤销。
- 前提都是当天的「7 晚 HRV 平均 vs 4 周范围」算得出来，否则画虚线。

**精确算法**：
- **黄灯（R2，AcuteRuleEngine）**，下面几条同时成立：
  - 连续 ≥ 2 夜满足：RHR ≥ 滞后中位 + 4 bpm，或 RHR_z ≥ 2。
  - 这一段里至少有一夜 RR_z ≥ 2 或皮温_z ≥ 2。
  - 当夜没有退回 R1。R1 是：RHR_z ≥ 2 或 rMSSD_z ≤ −2，但 RR_z 和皮温_z 都 < 1.5，且睡眠变差（REM 或 SpO₂ 的滞后 z ≤ −1.5，或总睡眠比前一夜短 ≥ 30 分钟）。候选成立之后不再退回 R1。
  - 当夜没有 R0 标签。生产里 R0 = TRAVEL / TRAINING / LATE / WEEKEND / LUTEAL / CLOCK_SHIFT；ALTITUDE 也在集合里，但生产不打。

  另外：
  - R4 热夜（皮温_z ≥ 2，且 RHR 升高或 HRV 下降，且 RR_z < 1）会打断连续。
  - 校准夜按缺观测处理。
  - 急性规则从首个打分日起的第 5 周（第 28 天）启用，且当夜要有滞后基线（≥ 10 个有效夜）。
- **红色（确认层）**：
  - 对睡眠 RHR 做单边 CUSUM，残差 = 滞后基线 z，k = 0.5。
  - 阈值 h：校准前起始值 3.0，再按 AR(1) 模拟校准到 ARL0 = 120 天。R0 夜的阈值 ×1.5，CLOCK_SHIFT 夜 ×1.25。
  - 连续两夜越过阈值，算确认成立。再要次要通道门开（当夜或前 2 夜，呼吸率或皮温 z ≥ 2；热夜的皮温不算），才报红。
  - 报红后清零；门没开时不报，也不清零。
  - ≥ 56 个打分夜才启用。
- **R3 撤销**：簇的第 3–4 夜 RHR 不再升高，且所有有基线的通道 |z| < 2/1.4826 ≈ 1.349 → 簇内各夜改标为 TRANSIENT_IMMUNE，确认层清零。
- **持续档**：StatusItem 先判已打分、非 TRAVEL、持续带可评估；之后当夜 acuteIsYellow 或 cusumIsRed → Recover，不经滞回。
- **显示档**：从红夜起 [t, t+6] 行内为 likely → Recover。R3 撤销后不再算；已经上屏的当天仍粘住 Recover。
- **姿态**：PostureMapper 在静坐 ≥ 10 分钟且显示档为 Recover 时给「歇着」。
- **推送（AcutePushPolicy）**：
  - 按 7 天链切分事件。每个事件只推一条（首推）；之后的红夜只更新那条推送的落点卡片（Roger, 1 November 2026, decision 12, F3；原为每 7 天窗至多一条升级）；每个当地日 ≤ 1 条。
  - 身体不适标签、急性交给 WHOOP、设备不一致、收紧级，都会抑制推送，但不影响画面。

**更新节奏**：按夜，每次结算判一次。红色推送另按急性推送规则：每日 ≤ 1 条，每个事件 1 条（decision 12, F3）。

**缺数据**：
- 滞后基线 < 10 个有效夜 → 不判。
- 呼吸率和皮温在 3 夜里都没有 z → 门关，不报红，并记一条「次要门无法评估」的降级。只戴 Apple Watch、缺呼吸率或腕温时很常见。
- 连续缺失 > 14 天 → 重置急性检测器状态和 CUSUM 统计量，保留校准和带。
- 黄灯或红色的夜，如果 7 日窗不足或带未建立 → 无档，画虚线，不画陡坡。

**代码位置**：`Sources/ModelEngine/AcuteRuleEngine.swift:57`、`:95`、`:102`、`:115`、`:148`、`:159`、`:186`；`Sources/ModelEngine/EngineParameters+Detection.swift:43`、`:68`、`:85`、`:89`、`:91`、`:102`、`:188`、`:192`；`Sources/ModelEngine/EngineParameters+Labels.swift:16`；`Sources/ModelEngine/MenstrualTuning.swift:31`；`Sources/ModelEngine/EngineRunner.swift:221`、`:282`、`:312`、`:701`；`Sources/ModelEngine/EngineSnapshot.swift:188`；`Sources/AgeEngine/StatusItem.swift:42`、`:45`；`Sources/Insights/OffSignalGrader.swift:69`；`Sources/Insights/ReadinessPolicy.swift:20`；`Sources/SceneEngine/PostureMapper.swift:37`、`:50`；`Sources/SceneEngine/SceneConstants+Activity.swift:108`；`Sources/ActionEngine/ActionSelector.swift:8`、`:13`；`Sources/AppCore/AcutePushPolicy.swift:17`、`:19`；`Sources/VitalsCore/StatusTier.swift:11`

**规格与代码不一致**：
1. 规格 7.1（第 422 行）写「R2 候选当夜为黄（只记录，不进画面）」，单看字面像黄灯夜不影响画面。但 7.4（第 501 行）已经说明，「不进画面」指不出预警文字或符号，坡度按 6.5 的状态档变化；10.6 第 958 行也是同样写法。代码与此一致（黄灯夜画 Recover，没有预警符号），这条不算冲突。
2. 真正没写清的是优先级：6.5「R2 激活时固定为最低档」和「7 日窗不足或带未建立 → 虚线」同时成立时，代码让虚线优先。
3. `Sources/VitalsCore/StatusTier.swift:11` 的注释把「7 日均值落在带下」也归为 Recover，实际是 Care。

#### 置信三档与「基线暂定」（没有独立画面）

**画面上**：没有独立表达。三档里只有 low 会改画面：把平地和上坡都收成缓坡（坡度和精神头一起往中间收; the spirit only until LP4 Step C, 10 November 2026），陡坡不动。medium 和 high 不改画面，只在详情层说明。

**代表什么**：今天这个判断有多大把握。把握低时，画面「说话小声一点」，不把「数据少」说成「状态差」或「状态好」。

**白话算法**：累计可用的 HRV 夜还不到 21 晚时，判断只是「暂定」。今天不给平地，也不给上坡，一律给缓坡；急性陡坡不受影响。

**精确算法**（ConfidenceAssessor，Insights 1.2.0，裁定 R-P7-5）：
- **无**：haze 为全、带未建立、或 7 日窗有效夜 < 3。引擎说可评估时，7 日窗夜数至少按 3 计。
- **low**：
  - 基线暂定：累计有效 HRV 夜 < 21。有效 = recovery 已打分、非校准夜、rMSSD > 0（只有 SDNN 的表看 SDNN > 0）。不做标签排除，也不因硬件更换清零。
  - 或者 readinessHaze 为部分。这一条在生产里恒不成立，因为 readinessPartialReasons 为空集（裁定 R-P7-E4）。
- **medium**，满足任一条：
  - 7 日窗只有 3–4 夜。
  - 昨夜 HRV 质量不是 good。WHOOP：慢波 < 30 分钟，或校准夜。Apple：校准夜，或当夜 RMSSD 样本 < 3（样本数未知时不降）。只有 SDNN 的表恒为 reduced。昨夜没有 HRV 也算不好。
  - 临时结算。
- **high**：其余情况，即 7 日窗 ≥ 5 夜、昨夜 HRV 好、累计 ≥ 21、非临时。
- 显示档只读 low（ReadinessPolicy 第 2 条）。haze 为全时，报告里的置信写 nil。

**更新节奏**：随报告每次（重新）结算时算。

**缺数据**：
- 带层激活要 ≥ 28 个打分夜，到那时累计有效 HRV 夜扣掉校准夜后通常已 ≥ 21。所以 low 实际很少出现，只在 HRV 大量缺失或校准夜很多时才会。
- 只戴 Apple Watch：只有 SDNN 的表最多 medium，不改画面；RMSSD 样本 < 3 的夜降为 medium。

**代码位置**：`Sources/Insights/ConfidenceAssessor.swift:15`、`:16`、`:17`；`Sources/Insights/InsightsConstants+Confidence.swift:7`、`:9`、`:14`；`Sources/Insights/InsightsConstants+Readiness.swift:7`；`Sources/Insights/BaselineDepth.swift:12`；`Sources/Insights/ReportNightCounter.swift:27`；`Sources/Insights/NightCoverageAssessor.swift:37`、`:39`、`:41`、`:44`；`Sources/Insights/InsightsConstants+Coverage.swift:13`；`Sources/Insights/DailyReportBuilder.swift:44`、`:97`、`:107`；`Sources/Insights/ReadinessPolicy.swift:23`；`Sources/ModelEngine/FeatureRow.swift:437`；`Sources/VitalsCore/SleepRecord.swift:23`

**规格与代码不一致**：
1. 规格 10.1 把「haze 为部分」算作 low，代码按 R-P7-E4 不算。ConfidenceAssessor 的注释仍写「部分 → low」，函数本身也确实如此；但报告组装时传进去的 haze 已经剔掉了部分原因。
2. 规格的「结算为临时 → medium」在生产路径里走不到：临时结算必然 haze 为全（awaitingScore），置信为 nil。
3. 规格没写「只有 SDNN 的表 HRV 质量恒为 reduced」，代码有（Insights 1.1.0 起）。

#### 当日冻结（粘性）与修订（没有独立画面）

**画面上**：没有独立表达。它保证当天一旦在屏幕上画出某个坡度档（连同精神头），同一周期后来的重算都不会让坡和小人中途变样，也不会让已画出的坡因重算变回虚线。修订只在详情层出现（原档、新档、原因）。

新鲜度不受它约束：新周期出现、结算超过 36 h、组件过了 04:00，照样回到虚线或占位。

**代表什么**：已经给你看过的「今天」不会被悄悄改掉。算法升级会重算历史，并加标注。

**白话算法**：今天第一次画到屏幕上的坡度就定下来了。之后就算 WHOOP 重算、Apple 数据迟到、你补标了身体不适、或 app 升级让算法给出不同结果，也只在详情里记一笔「原来是 X，现在算出 Y」，画面不跟着改。

**精确算法**：
- **上屏记号**（ReportShown，事件种类 dailyReportShown）：
  - 场景快照写成功后，如果这张快照按报告画出了显示档（displayTier ≠ nil）且新鲜度为 current，就记一次。
  - 每个周期只记第一次，内容是 reportGeneratedAt 和 displayTier；在库 actor 内原子查重。
  - 临时结算是虚线占位、没有档，不算上屏。「需要重新连接 WHOOP」只占字幕行，算上屏。
- **ReportStickiness.resolve(new, previous, shown)**：
  - 没上过屏 → 取新报告。新报告和最后一份版本不同时，带上 engineUpgraded 修订。
  - 上过屏，且新显示档 = 上屏档、ModelEngine / AgeEngine / Insights 的版本都和上屏那份相同 → 取新报告。
  - 否则，显示档和 displayAdjustment 保持上屏那份，并记 revision = (shownTier, recomputedTier, reason, at)。
  - 修订原因：版本变了 → engineUpgraded；修正结算 → whoopRescored；身体不适标记的有无变了 → userTagged；其余 → inputsLate。
- **锚点**：previous 里生成时刻与记号相差 ≤ 1 ms、且有准备度的最后一份。
  - 新报告已经没有档（haze 变成全）→ 准备度、haze、置信都保持锚点那份。
  - 连锚点也找不到 → 按记号的档出最小准备度，haze 为清，置信为 low。
- **结算列**：DailySettlement.statusTier 写 resolved.displayTier。没有档时，这一列退回本行旧值、上一行的值或 Steady。报告没建成时，这一列取上屏记号的档或持续档。这只是列的兜底，场景按报告画。

**更新节奏**：每次（重新）结算时，在库 actor 里与写结算同一步完成。记号在每次场景快照写成功后尝试一次。

**缺数据**：记号写失败只记日志，之后的修正会直接替换，而不是粘住。没有报告的旧周期按结算列画。

**代码位置**：`Sources/Insights/ReportStickiness.swift:24`、`:26`、`:42`、`:46`、`:58`、`:83`；`Sources/Insights/ReportShown.swift:8`；`Sources/Insights/RevisionReason.swift:3`；`Sources/Ingestion/DailyReportLog.swift:126`；`Sources/Ingestion/SettlementCoordinator.swift:773`；`Sources/AppCore/SceneService.swift:547`、`:553`

**规格与代码不一致**：规格 10.1 写「DailySettlement.statusTier 写的就是显示档」。haze 为全（没有显示档）的日子，代码在这一列写的是兜底值（本行旧值、上一行的档或 Steady）。直接读这一列的地方（实验分析、调试页、lr-inspect）看到的不是「无档」。画面不受影响，因为场景按报告画。

### 小时尺度：天气与位置

#### 晴（太阳）

**画面上**：天空右上角一枚固定的太阳，不随时间移动，不表示时刻。
- 占位用 SF Symbol `sun.max.fill`，hierarchical 渲染，前景是墨线色 ink（浅色 #3F4756，深色 #ECE6DA）。
- 全彩时，天空从天顶的淡紫渐变到地平线的杏色（见「天空底色」）。
- 天气符号在各画布上的中心位置和边长（边长按画布短边的比例）：

| 画布 | 中心 | 边长 |
|---|---|---|
| systemSmall（StandBy 沿用） | (0.84W, 0.17H) | 0.20 |
| systemMedium | (0.91W, 0.20H) | 0.22 |
| app 满屏 | (0.82W, 0.12H) | 0.20 |
| accessoryCircular | (0.74W, 0.24H) | 0.26 |
| accessoryRectangular | (0.88W, 0.30H) | 0.38 |

- 按 D-UI-3，最终美术由画师画太阳和云的分层素材，再由程序合成。

**代表什么**：好窗口。接下来至少 90 分钟头脑都清醒，适合开始一段专注（读书）。

**白话算法**：模型估算你此刻和接下来一个半小时有多「发沉」。现在没在下雨，而且这一个半小时里一直低于下面那条线，就是晴。

**精确算法**：
- 判定在 WeatherForecaster.classify(current:previous:parameters:peak:)。晴的条件：上一格不是雨，并且 max R(now + 5k 分钟) < θ − h = 0.31，k = 0…18。
  - windowCount = ⌊90/5⌋ = 18，共 19 个 5 分钟栅格点，含 now 和 now + 90 分钟。
  - 窗口本身含 now，所以这一条已经蕴含 R(now) < θ + h。
- 初值：θ = 0.33，h = 0.02，晴的最短窗口 90 分钟，栅格 300 s（= HealthBuckets.length）。
- θ 是个人参数，校准每 4 周最多移 ±0.02（网格 0.25–0.45），晴线随它平移。h 和窗长不校准。
- 雨不能直接跳到晴：上一格是雨时，只会输出雨或多云。晴也不会直接跳到雨，因为晴要求未来 90 分钟都低于 θ − h。
- 典型日（昨夜睡 8 h、07:00 起床、没运动）：一起床就是晴（R(07:00) ≈ 0.292），11:25 转多云（测试钉住）。
- 长睡日的短晴（复算）：睡 8.5 h 的日子，17:05–17:25 多出一段 20 分钟的晴；睡 9 h 是 16:35–17:40。这是午后低谷过后的短暂放晴，画面因此多换两次档。

**更新节奏**：按当日时刻表在 5 分钟栅格上换档。组件按预排好的条目自动切换，不耗 reload。每次场景刷新都会重算时刻表。

**缺数据**：天空空白时不画太阳。

**代码位置**：`Sources/SceneEngine/WeatherForecaster.swift:40`、`:47`、`:115`、`:123`；`Sources/SceneEngine/SceneConstants+Forecast.swift:105`、`:107`、`:112`、`:117`、`:127`；`Sources/SceneEngine/Weather.swift:5`；`Sources/SceneRendering/SceneSymbols.swift:11`；`Sources/SceneRendering/PlaceholderBackdrop.swift:16`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:155`；`Tests/SceneEngineTests/ForecastTests.swift:301`

#### 多云（云遮住半个太阳）

**画面上**：一朵云从右侧进来，遮住太阳的一半。占位用 SF Symbol `cloud.sun.fill`（hierarchical，墨线色）。全彩时，天顶是雾色（浅 #DDE3EC，深 #2E3546），地平线是杏色和雾色各半（浅 #E8DCD5，深 #4C443C）。

**代表什么**：低谷快来了。90 分钟内会碰到线，或者正卡在两条线之间。刚走出雨的那一格也画多云。

**白话算法**：现在还没到「发沉」那条线，但接下来一个半小时内会碰到，或者正好落在两条线之间。雨停之后也要先经过多云。

**精确算法**：多云是其余情况，有三种。
- (a) 上一格不是雨，R(now) < θ + h = 0.35，但 90 分钟窗内的峰值 ≥ θ − h = 0.31。R(now) 本身落在 [0.31, 0.35) 的滞回带里也算这一种。
- (b) 上一格是雨，且 R(now) < 0.31：这是退出雨的那一格。
- (c) 窗口为空时兜底给多云（classify(window:) 的 guard，生产里不会出现）。

典型日 11:25–20:00 都是多云。午后峰值 R ≈ 0.337，过了 θ = 0.33，但没过 θ + h = 0.35，所以午后不下雨。这个余量只有 0.013，下午会不会下雨对睡眠时长非常敏感（见「雨」）。阈值是初值，θ 可能被校准移动。

**更新节奏**：同「晴」。

**缺数据**：天空空白时不画。

**代码位置**：`Sources/SceneEngine/WeatherForecaster.swift:31`、`:32`、`:44`、`:47`；`Sources/SceneRendering/SceneSymbols.swift:12`；`Sources/SceneEngine/SceneConstants+Forecast.swift:113`；`Tests/SceneEngineTests/ForecastTests.swift:314`

**规格与代码不一致**：规格 10.3 表里，多云的说明是「3 小时内会碰到 θ」，代码的判据是「90 分钟窗内峰值 ≥ θ − h」。3 小时的预报窗在判定里不起作用（阶段 3 计划附录 B 第 5 条裁定），只用来给 Live Activity 带上未来的转换。所以用户读到「低谷快来了」时，实际提前量是 90 分钟，不是 3 小时。

#### 雨（云 + 雨丝）

**画面上**：云加雨丝。占位用 SF Symbol `cloud.rain.fill`。全彩时，天顶是灰蓝掺 55% 雾色（浅 #ACB6CC，深 #545E79），地平线是雾色。坡面颜色同时略沉（见「雨天坡面略沉」）。按 D-UI-3，雨丝由程序生成，画师只画下雨的云。

**代表什么**：正在低谷里。去走走、起身活动，别硬撑着专注。

**白话算法**：「发沉程度」越过上面那条线就开始下雨，要降到下面那条线以下雨才停。两条线之间留一段缓冲，免得在线附近来回跳。

**精确算法**：
- 进入：R(now) ≥ θ + h = 0.35。保持：上一格是雨，且 R(now) ≥ θ − h = 0.31。退出：R(now) < 0.31 时转多云。
- 起床的第一格没有滞回记忆（previous = nil），只按 ≥ 0.35 判雨。
- 每次刷新都从起床开始重跑时刻表，所以同一天的滞回状态前后一致。
- 下面的例子用 GoldenDay 的晚睡型：此前每晚 23:00–07:00，最后一晚推迟就寝，07:00 照常起床。没标「测试钉住」的数值都是复算。
  1. 睡 8 h：20:00 转雨，一直下到入睡（22:00 时 R ≈ 0.50）。测试钉住。
  2. 睡 7.3 h 以上：都只在 19:45–20:15 之间开始下雨。
  3. 睡 7.25 h：14:30 入雨。睡 7 h：13:50 入雨，规格 10.3 也写 13:50。之后下午的 R 停在 0.34 左右，一直 ≥ 0.31，雨下到入睡。也就是说，只少睡约 45 分钟，整个下午到晚上就都是雨，分界非常陡。
  4. 睡 5 h（02:00–07:00）：起床即雨（R ≈ 0.41，靠 W 项过线），08:10 转多云，11:20 再入雨（测试允许 ±15 分钟），之后一直下到入睡（14:30 时 R ≈ 0.41）。
  5. 睡 3 h：起床即雨，全天不停。测试钉住时刻表只有第一条。
  6. 09:00 结束一次长或高强度锻炼：09:00 起下雨，到 10:25；10:30 转多云。
  7. 起床即雨的门槛：晚睡型约 6.2 h 以下。6.2 h 起床时 R ≈ 0.3499，恰好在线下；代码注释写的是 6.3 h。早起型是例外：23:00 就寝、06:00 起床的 7 h，起床时 R ≈ 0.37，先下约 30 分钟雨。测试注释把它记作模型性质，不算典型日。
  8. 连续 15 夜每晚 6 h（κ·D ≈ 0.064）：全天下雨。
- 以上都按初值参数。校准会移动 θ。

**更新节奏**：同「晴」。

**缺数据**：天空空白时不画。

**代码位置**：`Sources/SceneEngine/WeatherForecaster.swift:41`、`:43`、`:46`；`Sources/SceneRendering/SceneSymbols.swift:13`；`Sources/SceneEngine/SceneConstants+Forecast.swift:51`；`Tests/SceneEngineTests/ForecastTests.swift:340`、`:375`、`:398`、`:550`

**规格与代码不一致**：规格 10.3 的参数表写「0.10 使睡满 7 h 的典型日起床时最多多云」。这只对晚睡型（07:00 照常起床）成立。早起型的 7 h 起床时 R ≈ 0.37，会先下约 30 分钟雨；代码把它当作模型性质保留，没有改。

#### 天空底色（随天气变的渐变）

**画面上**：只在全彩时画。整片天空从画布顶部到坡脚（地平线）做线性渐变：

| 天气 | 浅色主题（天顶 → 地平线） | 深色主题（天顶 → 地平线） |
|---|---|---|
| 晴 | 淡紫 #C9CFE6 → 杏 #F2D6BE | #232A40 → #6B5433 |
| 多云 | 雾 #DDE3EC → #E8DCD5 | #2E3546 → #4C443C |
| 雨 | #ACB6CC（灰蓝 #6F7FA6 掺 55% 雾）→ 雾 #DDE3EC | #545E79 → #2E3546 |
| 没有天气 | 纸色 #F7F4EE 平涂 | #171B26 平涂 |

单色、accented 着色、vibrant 锁屏、StandBy 夜间都不填天空。锁屏画布即使系统给了全彩，也强制走单色。

**代表什么**：给三档天气加一层氛围。按规格，配色不承载额外信息，信息靠符号形状读出。

**白话算法**：按此刻的天气档，换一组天空颜色。

**精确算法**：
- PlaceholderPalette 先按 emptySky 把天气归成 nil，再取色：
  - nil → (paper, paper)
  - clear → (lavender, apricot)
  - cloudy → (mist, apricot.mixed(mist, 0.5))
  - rain → (grayBlue.mixed(mist, 0.55), mist)
- mixed 是 sRGB 分量的线性插值 a + (b − a)·t。
- monochrome = widgetRenderingMode ≠ fullColor。另外 SceneRenderContext.drawsMonochrome = monochrome || canvas.isAccessory。单色时 skyTop、skyHorizon 都为 nil，不填。
- 渐变从 y = 0 画到坡线最低点的 y（max(groundLowY, 1)），再往下保持地平线色，并被坡面盖住。
- 天顶的相对亮度：浅色主题 晴 0.63、多云 0.76、雨 0.47；深色主题 晴 0.024、多云 0.036、雨 0.113。也就是说，深色主题下雨天的天顶是三档里最亮的，浅色主题下多云比晴亮。
- 整套是占位，换真美术时整段删除。

**更新节奏**：与天气档同步。

**缺数据**：没有天气或天空空白时，纸色平涂（深色主题是夜色纸）。

**代码位置**：`Sources/SceneRendering/PlaceholderPalette.swift:26`、`:32`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:113`、`:115`；`Sources/SceneRendering/SceneTheme.swift:59`、`:72`；`Sources/SceneRendering/SceneColor.swift:47`；`Sources/SceneRendering/SceneRenderContext.swift:49`；`Sources/SceneRendering/PlaceholderBackdrop.swift:39`；`Widget/Views/LayeredSceneView.swift:19`

**规格与代码不一致**：
1. 规格 10.6 的天空令牌是 sky.clear #BFE6FF / #1E3A5F、sky.cloud #D6DEE6 / #2A3441、sky.rain #AEB9C6 / #1F2730。代码没用这一组，改用 10.8 的色板（杏、淡紫、雾、灰蓝）。D-UI-1 已宣布 10.6 的卡通色板作废，最终画面按 D-UI-2/3 由画师手绘，现在的渐变只是占位。
2. 深色值是裁定值（SceneTheme.dark），规格只给了「深灰蓝到暗金」的方向。
3. 设计提示（不算冲突）：占位色的明暗不随「沉」单调变化。深色雨天的天顶比晴天亮，和 10.1「雨 = 略沉」的直觉相反。

#### 雨天坡面略沉

**画面上**：下雨时坡面填色变暗一点。
- 浅色主题：沙色 #D9B98A 掺 20% 灰蓝 #6F7FA6，得 #C4AD90。
- 深色主题：沙色 #4A3D2C 掺 20% 夜色纸 #171B26，得 #40362B。

只在全彩的主屏组件、StandBy 白天和 app 屏上看得到。锁屏、着色模式、坡面画成虚线时，坡面都不填色，看不到这个变化。

**代表什么**：雨的辅助信号，让整幅画「沉」下来。坡度和天气互不影响：坡角不变，只变颜色。

**白话算法**：下雨时把坡的颜色调暗一点。

**精确算法**：
- groundFill：monochrome 或 dashedGround 时为 nil。
- weather == rain 时为 sand.mixed(with: shade, by: 0.2)。shade 取 grayBlue 和 paper 里相对亮度更低的那个：浅色套是灰蓝，深色套是纸。
- 其余为 sand。
- 这里的 weather 已经按 emptySky 归成了 nil。坡面虚线常和睡眠记录缺失、待打分、临时结算一起出现，所以这些早上即使下雨，坡面也不会变暗。

**更新节奏**：与天气档同步。

**缺数据**：天空空白时 weather 为 nil，坡面不变暗。

**代码位置**：`Sources/SceneRendering/PlaceholderPalette.swift:48`、`:52`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:117`；`Sources/SceneRendering/SceneTheme.swift:65`、`:78`

#### 天空空白（emptySky，没有天气）

**画面上**：不画任何天气（太阳、云、雨都不画）。
- 全彩时，天空只有纸色平涂，没有渐变，坡面不变暗。单色时不铺天空。
- 锁屏单行和 accessoryCircular 都不给天气符号。没有睡眠记录时，坡面同时是虚线，锁屏单行只剩「坡还没定」四个字。
- 时间线里的天气转换条目不生效。Live Activity 不带未来的转换。旁白不读天气。
- 组件的四种占位线稿，以及 app 库里还没有快照或权益锁定时用的 SceneScreenFrame.noData，也都是空天空。

**代表什么**：今天的精神预报算不出来。这不等于晴。这是数据不全时的诚实画法，绝不用旧值冒充今天的值。

**白话算法**：今晨没有睡眠记录，或者算不出此刻的天气，天空就留白。

**精确算法**：SceneComposer 在两种情况下置 emptySky，并令 weather = nil。
- **(1) facts.hasSleepRecord == false**，有四个来源：
  - 结算或它的报告说昨夜没有主睡眠（haze 原因 noSleepRecord；结算路径恒写 true，所以只会出现在按库重建的历史报告里）。
  - 结算陈旧（settledAt 距今 > 36 h，即 .stale）。
  - 有更新的周期待打分，但库里还没有它的主睡眠（.pendingNewerCycle(false)）。
  - 还没有任何结算，库里也没有起床不超过 20 h 的主睡眠。
- **(2) 合成时 context.weatherTimeline.last { at ≤ now } 为 nil。**
  - 刷新路径里预报输入总是有的：起床时刻依次取今晨主睡眠的 end、当天第一个有心率的 5 分钟桶、当地 06:00。时刻表从起床跑到终点，至少有第一条。
  - 所以 (2) 只发生在此刻早于起床时刻时，例如用 06:00 兜底而此刻还不到 06:00。
  - 两组核对稿的口径不同。坡度组写的是「主睡眠缺失或起床超过 20 h、且当天没有心率样本时，forecastInputs 返回 nil」。天气组更正为：刷新路径有 06:00 兜底，不会为 nil；只有打标签用的 currentForecastInputs 可能为 nil。本文按天气组的更正写。
- emptySky 时时刻表整天不生效（SceneTimelineBuilder.weather 直接沿用基参数里的 nil），直到下一次刷新写入新快照。比如 05:30 写的快照，过了 06:00 天空仍是空的，要等下一次刷新。
- 组件快照有效到生成后第一个当地 04:00，过了就换占位线稿。app 屏没有这道有效期：它每 60 秒重读一次最新快照直接展开，不看 generatedAt。
- PlaceholderPalette 把 emptySky 当作天气 nil，天顶和地平线都取纸色。

**更新节奏**：每次场景刷新时判定。

**缺数据**：它本身就是数据缺失时的画法。此时阶梯的睡眠项按 0 出发（见「位置 u」）。

**代码位置**：`Sources/SceneEngine/SceneComposer.swift:36`、`:37`、`:46`、`:47`；`Sources/SceneEngine/SketchFlags.swift:14`；`Sources/SceneEngine/SceneTimelineBuilder.swift:69`；`Sources/AppCore/SceneInputsBuilder.swift:20`、`:63`、`:81`、`:103`、`:111`、`:123`、`:169`；`Sources/AppCore/SceneService.swift:369`、`:372`、`:441`、`:442`、`:489`、`:516`；`Sources/AppCore/AppCoreConstants.swift:92`、`:96`、`:99`；`Sources/AppCore/SceneScreenFrame.swift:17`；`App/Screens/SceneScreenModel.swift:98`；`Sources/WidgetCore/SceneWidgetPlaceholder.swift:34`；`Sources/WidgetCore/SceneWidgetInline.swift:25`、`:28`；`Sources/SceneRendering/PlaceholderBackdrop.swift:28`；`Sources/SceneRendering/PlaceholderPalette.swift:26`；`Sources/Ingestion/SettlementCoordinator.swift:751`

**规格与代码不一致**：
1. 规格 10.3 写：起床时刻缺失时，用当天第一个 Apple Watch 心率样本，S₀ 取稳态、D 取 0；连这个也没有才留白。10.6 的表写：没有主睡眠记录就天空空白。代码以 10.6 为准，没有主睡眠记录一律留白。心率回退只在两种情况下起作用：结算说有睡眠记录、但那一觉起床已超过 20 h、不算今晨；以及打标签。
2. 在第 1 条那种情况下，如果连心率样本也没有，代码按当地 06:00 兜底起床时刻，照常画天气（注释写「画面不空」）。这和规格 10.3「连这个也没有时天空空白」不符。
3. 规格 10.6 的表写「快照超过 36 h → 坡面虚线」，没说天空。代码把陈旧结算当作没有睡眠记录，坡面虚线的同时天空也留白，睡眠项归 0。
4. 推断，未经实机验证：心率回退取的是「当地零点起」的第一个心率桶。夜里戴着表睡觉的人，这个桶在 00:00 左右。早上 WHOOP 还没同步新周期、只有步数或心率观察者触发了刷新时，起床时刻会被当成午夜。按公式，此刻 07:30 的 R ≈ 0.47，天空会显示一场假的雨。
5. TRAVEL 日：规格 10.1 写「坡度与天气按 10.6 线稿态处理」，10.6 的表写「天空照常」。代码按天空照常。

#### 当日天气时刻表（预排的换档时刻）

**画面上**：没有单独的图形。表现为组件和 app 屏的天空在预先算好的时刻自动换档，不需要 app 醒来。开发版 Debug 页的「天气转换」一行列出原始时刻表（钟点 + 档）。

**代表什么**：今天哪几个时刻会转晴、转多云、转雨。

**白话算法**：app 把从起床到平时睡觉之间每 5 分钟的「发沉程度」一次算完，只记下天气变化的那几个时刻，交给小组件到点换图。

**精确算法**：
- 调用 WeatherForecaster.timeline(from: wakeTime, until: end, step: 300 s)。
- end 取今日（now 所在的当地日）的习惯入睡时刻：近 28 天主睡眠 start 的当地钟点中位数，12:00 以前的入睡按次日算。它晚于 wakeTime 才用；否则用 wakeTime + 16 h。
- 栅格点 t_k = wakeTime + k·300 s，锚在起床时刻，不对齐整点。逐格带滞回往前推，只输出变化点；第一个点总会输出。R 在每个栅格点只算一次（相邻两点的 90 分钟窗有 18/19 重叠）。
- 结果存进 SceneSnapshot.weatherTimeline。
- **展开**：
  - 条目时刻 = {from} ∪ 天气转换 ∪ 会话姿态端点 ∪ 当地钟面 20:00 ∪ 年龄行收回时刻，裁到 [from, until] 之内。
  - t 时刻的天气取最后一个 at ≤ t 的转换。相邻两条画面相同时，去掉后一条。一次最多 48 条。
  - 组件另外补一条会话兜底时刻；并在有效期终点（生成后第一个当地 04:00）补一条过期占位作为锚点，条目达到 48 条封顶时不补。
  - app 屏走同一条展开（SceneScreenFrame.parameters）。
- 过了习惯入睡时刻就没有新的转换，天空停在最后一档（典型日是雨）。午夜后的刷新会按新一天的习惯入睡时刻把时刻表续算下去。

**更新节奏**：
- 每次场景刷新都整条重算，并写一张新快照。触发包括：新结算、位置或姿态刷新（步数或心率观察者、回前台、解锁、后台刷新）、会话开始或结束、运动结束（HealthKit 锻炼交付）。点小人不触发刷新。
- 每次刷新都重读一次个人参数（校准结果）。
- 组件要等 reload 放行才读到新快照：位置或姿态间隔 ≥ 10 分钟、且当天 < 24 次；结算当天 < 3 次；会话开始和结束、运动结束、年龄行不设限，只计数。没有放行时，组件继续用旧快照里预排的条目。换档本身靠预排条目，不耗 reload。

**缺数据**：emptySky 时时刻表整天不生效。刷新路径里预报输入不会是 nil（06:00 兜底）。

**代码位置**：`Sources/SceneEngine/WeatherForecaster.swift:57`；`Sources/AppCore/SceneService.swift:381`、`:383`、`:530`；`Sources/AppCore/SceneInputsBuilder.swift:218`、`:229`；`Sources/SceneEngine/SceneSnapshot.swift:13`；`Sources/SceneEngine/SceneTimelineBuilder.swift:68`、`:123`；`Sources/SceneEngine/SceneConstants+Forecast.swift:117`；`Sources/SceneEngine/SceneConstants+Scene.swift:118`；`Sources/WidgetCore/SceneWidgetPlanner.swift:20`、`:48`、`:83`；`Sources/WidgetCore/WidgetCoreConstants.swift:13`；`Sources/AppCore/SceneScreenFrame.swift:58`；`Sources/AppCore/ReloadBudget.swift:46`、`:65`；`Sources/AppCore/TriggerHub.swift:411`；`Sources/AppCore/DebugDigest.swift:75`

**规格与代码不一致**：
1. 规格写「转换时刻在结算时一次算出」，代码每次场景刷新都整条重算。输入不变时结果相同；但新的睡眠、运动或校准参数会马上进入时刻表，同一天的转换时刻也可能在两次刷新之间移动。
2. 时刻表的终点（习惯入睡时刻，或起床 + 16 h），以及入睡之后天空停在最后一档，规格都没写，属于代码的裁定。

#### 总阻力 R(t)（天气背后的那个数，不上屏）

**画面上**：不直接画出，只通过晴、多云、雨三档表现。lr-inspect 第 6 节和测试里能看到数值。

**代表什么**：头脑「发沉」程度的无量纲估计，越大越沉。它是人群模型经过你个人睡眠调制之后的预报，不是测量值。

**白话算法**：把五样东西加起来：醒得越久越困（S）、一天里生物钟的起伏（C）、刚睡醒的迷糊（W）、剧烈运动后的疲惫（E）、近两周欠下的觉（D）。

**精确算法**：
- R(t) = S(t) + C(t) + W(t) + E(t) + κ·D，加法顺序固定。κ·D = 0 时不加这一项，结果和 3.4.0 逐位相同。
- t < 起床时刻时，只有 S 和 W 的 Δt 钳为 0；C 和 E 按真实的 t 算。
- 参数共 15 个（ForecastParameters.initial，逐条取自 SceneConstants.Forecast）。φ₂₄ 的 −2 h 偏移是常量，不在参数里。能被个人校准移动的只有 θ、A₁₂、E₀_general、κ 四个。
- 典型日（睡 8 h、07:00 起床）的数值（测试钉住）：

| 时刻 | 07:00 | 10:00 | 12:00 | 14:30 | 16:30 | 20:00 | 22:00 |
|---|---|---|---|---|---|---|---|
| R | 0.29 | 0.22 | 0.28 | 0.34 | 0.32 | 0.35 | 0.50 |

  午后峰值 0.337。SceneEngine 3.5.0。

**更新节奏**：在时刻表的 5 分钟栅格上求值。φ 和 κ·D 在构造求值器时各算一次。

**缺数据**：刷新路径里预报输入总是有的（06:00 兜底）。只有打标签用的 currentForecastInputs 可能为 nil：没有结算，或者既没有主睡眠也没有心率。

**代码位置**：`Sources/SceneEngine/TwoProcessModel.swift:68`、`:105`、`:118`；`Sources/SceneEngine/ForecastParameters.swift:76`；`Sources/SceneEngine/SceneConstants+Forecast.swift:10`；`Sources/SceneEngine/ForecastInputs.swift:4`；`Sources/SceneEngine/SceneEngine.swift:21`；`Tests/SceneEngineTests/ForecastTests.swift:290`

#### S 睡眠压力（内部项）

**画面上**：不直接画出。睡得越少，当天天气越早、越多地转雨。

**代表什么**：醒得越久越困。昨夜睡得越少，今早的起点越高。

**白话算法**：醒着时，睡眠压力慢慢涨向 1；睡着时，它快速消退。今早的起点是按过去几周的每一觉、每一段清醒逐段推算出来的。

**精确算法**：
- 醒着：S = 1 − (1 − S_prev)·e^(−Δt/τ_r)，τ_r = 18.2 h。睡着（含小睡）：S = S_prev·e^(−Δt/τ_d)，τ_d = 4.2 h。τ 固定，不校准。
- S₀ 是今晨起床时的值。递推方法：
  - 从第一段睡眠之前 7 × 24 h 处、S = 0.09 出发。
  - 先把睡眠段排序，裁到起床时刻，丢掉零长、倒置和被完全覆盖的段，然后醒睡交替逐段推进到起床。
  - 生产给的是近 35 天的全部睡眠，所以实际从约 42 天前算起。ForecastInputs 的注释说「只用最近 7 个周期」不准确；但 S 只记得几天，结果没有差别。
  - 两段之间的清醒 > 36 h，视为缺记录，按 16 h 醒、8 h 睡补齐，余数放在离记录最远的那段醒里。
- usesSteadyStateStart（起床时刻来自心率或 06:00 回退），或者没有任何睡眠段时，S₀ = 0.09。
- 当天：S(t) = 1 − (1 − S₀)·e^(−(t − t_wake)/τ_r)。今天起床后的小睡不进今天的 S。

  Since SceneEngine 3.8.0 (research handoff LP1, 22–23 October 2026; pending Roger's adoption of the spec 10.3 draft note): completed nap records available at issue time propagate S. A nap record (`isNap`) counts when it ends after t_wake and its end and availability (the time the app read it from its store) are at or before the forecast's issue time; naps are clipped at t_wake and overlapping or touching ones merged. During a nap [a_k, b_k], S(t) = S(a_k)·e^(−(t − a_k)/τ_d) (asleep decay); after it, S(t) = 1 − (1 − S(b_k))·e^(−(t − b_k)/τ_r) (awake rise). Up to the start of the first such nap, and on days without one, S is bitwise the 3.7.0 value above (`Sources/SceneEngine/DaytimeSleep.swift`; `TwoProcessModel` `components(at:)`).
- 参考值：
  - 稳态 16 h 醒 / 8 h 睡：S₀ = 0.0928（取 0.09），S_bed = 0.62。
  - 测试钉住：照常 23:00 就寝、只睡 5 h 或 3 h（提前起床），S₀ 分别约为 0.19、0.31。
  - 晚睡型 5 h（02:00–07:00）：S₀ ≈ 0.207（S_bed 约 0.68）。

**更新节奏**：每次刷新按起床时刻求一次 S₀，S(t) 在栅格上求值。

**缺数据**：没有睡眠段，或用了心率或 06:00 回退 → S₀ = 0.09（按稳态）。缺记录的周期按 16 h 醒、8 h 睡补齐。

**代码位置**：`Sources/SceneEngine/TwoProcessModel.swift:28`、`:106`、`:136`、`:141`、`:146`、`:167`；`Sources/SceneEngine/SceneConstants+Forecast.swift:15`、`:17`、`:23`、`:29`、`:32`；`Sources/SceneEngine/ForecastInputs.swift:5`；`Sources/AppCore/SceneInputsBuilder.swift:164`；`Sources/AppCore/AppCoreConstants.swift:87`；`Tests/SceneEngineTests/ForecastTests.swift:78`

**规格与代码不一致**：
1. 规格 10.3 的模型块写「昨夜只睡 5 h → S₀ = 0.19」，用的是「照常就寝、提前起床」场景；算例段写「5 h（02:00–07:00）：14:30 R ≈ 0.41」，用的是「晚睡、照常起床」场景，那时 S₀ ≈ 0.207。代码两者都复现（测试钉住）。规格没说明这是两个场景，读起来像自相矛盾。
2. 规格没写「起床后的小睡不进当天的 S」。 Superseded by the SceneEngine 3.8.0 note under 精确算法 (LP1, pending Roger's adoption): naps known at issue time now do enter S, and the spec 10.3 draft note states it.

#### C 昼夜节律（内部项）

**画面上**：不直接画出。它决定一天里天气起伏的形状：清晨偏沉，上午好，午后一个小低谷，晚上越来越沉。

**代表什么**：生物钟本身的起伏，锚在你平时几点起床。

**白话算法**：两条波叠加。一条一天一个周期，最沉的时候在平时起床前约 2 小时；另一条半天一个周期，制造出午后那个小低谷。

**精确算法**：
- C = A₂₄·cos(2π(t − φ₂₄)/24 h) + A₁₂·cos(2π(t − φ₁₂)/12 h)。A₂₄ = 0.18，固定；A₁₂ = 0.08，可校准，网格 0.04–0.16。
- φ₂₄ = 起床当日的当地 00:00（用 cycle 的 timezoneOffset，按固定偏移的日历）+ 习惯起床钟点 − 2 h。φ₁₂ = φ₂₄ + 9.5 h。
- 习惯起床 = 近 28 天非小睡睡眠 end 的当地钟点中位数；没有记录时取今晨起床的钟点；再没有，取 06:00。
- 起床钟点的中位数没有做跨零点的圆周处理（只有入睡做了）。起床时刻在零点前后摇摆的夜班作息会算偏。
- 例：习惯 07:00 起床，24 h 分量最沉在 05:00，12 h 分量的峰在 14:30（以及 02:30）。
- 单日早起或晚起不动相位。起床时刻和习惯起床时刻都晚 2 h 时，全部转换整体后移 2 h（性质测试）。

**更新节奏**：每次刷新按 28 日中位数重取相位。

**缺数据**：没有睡眠记录时，习惯起床取今晨起床钟点；再没有，取 06:00。

**代码位置**：`Sources/SceneEngine/TwoProcessModel.swift:108`、`:127`；`Sources/SceneEngine/SceneConstants+Forecast.swift:37`、`:39`、`:41`、`:43`；`Sources/AppCore/SceneInputsBuilder.swift:211`；`Sources/AppCore/SceneService.swift:457`；`Sources/AppCore/AppCoreConstants.swift:89`；`Tests/SceneEngineTests/ForecastTests.swift:193`

**规格与代码不一致**：
1. 规格 10.3 写：TRAVEL 期间，相位按标签持续天数，线性过渡到新时区的习惯起床时刻。代码没实现（`TwoProcessModel.swift:8` 的注释写「阶段 5」），相位只来自 28 日中位起床钟点，按当前日历换算。
2. 规格参数表把 A₂₄、φ₁₂ 标为「待校准」，常量注释也这么写。但规格的「校准」段和代码都只动 θ、A₁₂、E₀_general、κ；A₂₄ 和 φ₁₂ 实际是固定的。

#### W 睡眠惯性（内部项）

**画面上**：不直接画出。只影响起床后半小时左右的天气。

**代表什么**：刚睡醒的迷糊。

**白话算法**：一醒来先加一点阻力，半小时左右基本消退。

**精确算法**：
- W(t) = W₀·e^(−(t − t_wake)/τ_W)。W₀ = 0.10（裁定值，原为 0.30），τ_W = 0.5 h。t_wake 是今晨起床时刻（主睡眠的 end 或回退值）。固定，不校准。

  Since SceneEngine 3.8.0 (research handoff LP1, 22–23 October 2026; pending Roger's adoption of the spec 10.3 draft note): after a completed nap available at issue time (the same records as the S note above), W restarts: W(t) = max(W₀·e^(−(t − t_wake)/τ_W), W₀·e^(−(t − b_last)/τ_W)), b_last = end of the latest such nap; no new inertia starts during a nap. Reusing the main-wake W₀ and τ_W for naps is a declared, uncalibrated assumption (nap length and stage do not change it), so a nap can make the next 30–60 minutes heavier. Without such a nap, W and the effects listed below are bitwise 3.7.0 (`Sources/SceneEngine/DaytimeSleep.swift` `adjusted`).
- 起床时 +0.10，30 分钟后 +0.037，1 小时后 +0.014。
- 效果（晚睡型、07:00 起床）：
  - 睡 8 h：起床时 R ≈ 0.29，晴。
  - 睡 7 h：起床时 R ≈ 0.32，07:00 那一格是多云，07:05 就转晴。
  - 约 6.2 h 以下：起床即雨。代码注释写 6.3 h；复算 6.2 h 起床时 R ≈ 0.3499，恰好不入雨。
- 早起型（就寝时刻不变、提前起床）的 7 h：起床时 R ≈ 0.37，会先下约 30 分钟雨，因为早起正撞上体温最低点附近，C ≈ 0.15。

**更新节奏**：在栅格上求值。

**缺数据**：起床时刻用回退值时照样算，包括 06:00 兜底。

**代码位置**：`Sources/SceneEngine/TwoProcessModel.swift:107`；`Sources/SceneEngine/SceneConstants+Forecast.swift:51`、`:53`；`Tests/SceneEngineTests/ForecastTests.swift:239`、`:398`

#### E 运动后回落（内部项；运动后天空变沉）

**画面上**：长时间或高强度锻炼结束后，天空立刻变沉：通常先下雨，约 85 分钟内不会晴。同一个 E(now) > 0.1 还会让静坐的小人画成「歇着」。按初值，日常运动不改变天气。

**代表什么**：长时间或高强度锻炼之后，一两个小时里头脑偏沉。日常运动起初是中性的，之后可以被你的评分学成「运动后更晴」。

**白话算法**：运动结束那一刻加一笔阻力，然后按 90 分钟的节奏慢慢消退。加多少看运动类型：长的或累的，固定加一笔；日常运动加多少由你的评分学出来，一开始是 0。只看最近的一次运动。

**精确算法**：
- E(t) = E₀·e^(−(t − t_end)/τ_E)，t ≥ t_end 时成立，否则为 0。τ_E = 90 分钟。
- **E₀ 按类别取**：
  - 长（≥ 60 分钟）或高强度（心率 zone 4–5 合计 ≥ 10 分钟，边界含等号）：+0.20，固定。
  - 其余：e0General，初值 0，校准网格 [−0.2, 0.4]、步长 0.05。负值表示运动后更晴。
- **t_end**：取下面两者中较晚的：活动识别记下的 lastExerciseEnd（不按日期过滤）；(今晨起床或当地零点, now] 内已结束的 Apple 锻炼的 end。
- **只认最近一次运动**：之后再结束一次运动（包括只被识别到、按一般锻炼归类的那种），t_end 就换成那一次。前一次长锻炼的 E 随之清零，不叠加。
- **类别怎么定**：
  - 当天的 Apple 和 WHOOP 锻炼先合并成「一次训练」：重叠 ≥ 50% 且起始时刻差 ≤ 10 分钟，算同一次。
  - 在 [开始, 结束 + 30 分钟] 内盖住 t_end 的训练里，只要有一次满足长或高强度，就算 longOrHard。
  - 强度区间先看 Apple，不可用时回退到同一次训练的 WHOOP zone_durations。
  - 没有记录盖住（只被活动识别看到）的运动按 general。
  - WHOOP 锻炼只用来定类别，不挪 t_end。
  - 读书会话的走动段是 walking 状态，不算运动，不触发 E。
- **例**：
  - 黄金日 09:00 结束一次长锻炼：R(09:00) 从 0.20 跳到 0.40，雨下到 10:25，10:30 转多云。测试钉住「≥ 75 分钟不给晴」。
  - 如果校准把 E₀_general 学成负值（例如 −0.2），雨中走一趟可以立刻转多云，5 分钟后转晴（复算）。
- **「歇着」**：E(now) > 0.1 时静坐画成歇着。这个 E 只在写快照的那一刻算一次（SceneService.exerciseRecovery(context, at: now)），时间线展开时不重算姿态。所以「歇着」要到下一次刷新才会消失；对 longOrHard 按公式约 62 分钟（90·ln2）。

**更新节奏**：两条路径。
1. HealthKit workoutType 交付：取最近 1 小时内结束的、最晚的一条 Apple 锻炼，调用 SceneService.exerciseEnded，把结束时刻记进识别状态（比原值晚才记），整条重算时刻表、写快照，再执行 reload(.exerciseEnd)。这个 reload 每次都放行，只计数。
2. 活动识别从 5 分钟桶判出运动结束（lastExerciseEnd = 退出那一桶的起点）：在当次的位置刷新或结算刷新里带进 t_end，组件 reload 走对应原因的预算。

**缺数据**：没有运动 → E ≡ 0。类别不可知 → 按一般锻炼（初值 0，不影响天气）。旧标签没有类别键 → nil，按一般锻炼。

**代码位置**：`Sources/SceneEngine/TwoProcessModel.swift:75`；`Sources/SceneEngine/ForecastParameters.swift:95`；`Sources/SceneEngine/WorkoutIntensity.swift:15`、`:23`；`Sources/SceneEngine/SceneConstants+Forecast.swift:59`、`:63`、`:66`、`:69`；`Sources/AppCore/SceneInputsBuilder.swift:190`；`Sources/AppCore/AppCoreConstants.swift:108`；`Sources/AppCore/SceneService.swift:126`、`:356`、`:564`、`:700`；`Sources/AppCore/TriggerHub.swift:249`、`:448`；`Sources/AppCore/ReloadBudget.swift:65`；`Sources/SceneEngine/ActivityRecognizer.swift:230`；`Sources/SceneEngine/PostureMapper.swift:48`；`Sources/SceneEngine/SceneConstants+Activity.swift:110`；`Sources/SceneEngine/SceneTimelineBuilder.swift:80`；`Tests/SceneEngineTests/ForecastTests.swift:375`

**规格与代码不一致**：
1. 规格说运动结束时「重算并 reload 一次」。HealthKit 锻炼交付这条路径确实单独 reload，不设限；活动识别判出的运动结束没有单独 reload，只在当次位置刷新里带进时刻表，走位置刷新的预算。
2. 规格说 t_end 是「最近一次运动」，但没说后一次一般运动会把前一次长锻炼的 E 清零。这是代码的实际行为。

#### κ·D 慢性睡眠债（内部项）

**画面上**：不直接画出。连续几晚睡得少之后，即使昨晚睡够了，天气也更早、更容易转雨。

**代表什么**：近两周累积的睡眠欠账，大约一周淡去。

**白话算法**：看过去两周的每一段清醒有没有超过 16 小时，把超出的部分加起来；越早的段打越大的折扣（大约一周淡掉），再乘一个小系数。昨晚入睡前那一段不算，因为 S 已经算过它。

**精确算法**：
- D（小时）= Σᵢ max(0, Lᵢ − 16 h)·e^(−(t_wake − endᵢ)/7 天)。
- 清醒段 i 是两段相邻的有记录睡眠之间的空档。主睡眠和小睡先合并，重叠或首尾相接的并成一段。endᵢ 是下一段睡眠的开始时刻。
- 只算 endᵢ 落在 (t_wake − 14 天, t_wake] 内的段。去掉最近一段清醒（昨夜入睡前那段）。
- 空档 > 36 h 视为缺记录，不记债。第一段记录之前、最后一段记录之后的开放区间都不算。
- R 加上 κ·D，κ = 0.006（网格 {0, 0.003, 0.006, 0.012}）。在起床时刻求一次，当天不变。
- 例：
  - 稳态 16 h 醒 / 8 h 睡 → D = 0。只晚睡一晚 → D = 0。
  - 连续 15 夜每晚 6 h → D ≈ 10.6 h（10.605），κ·D ≈ 0.064（测试钉住）。κ 取网格上限 0.012 时为 0.127。
  - 复算：14 夜每晚 6 h 之后睡回一晚 8 h，当天 07:00 下雨，07:30–09:15 晴，12:00 起雨下到入睡。15 夜每晚 6 h 则全天下雨。

**更新节奏**：每次刷新按起床时刻求一次，当天不变。

**缺数据**：usesSteadyStateStart（没有今晨主睡眠记录）→ D = 0。缺记录的空档不记债。

**代码位置**：`Sources/SceneEngine/SleepDebtTerm.swift:25`、`:32`、`:50`；`Sources/SceneEngine/SceneConstants+Forecast.swift:88`、`:90`、`:92`、`:97`；`Sources/SceneEngine/TwoProcessModel.swift:101`、`:121`；`Tests/SceneEngineTests/SleepDebtTermTests.swift:30`

**规格与代码不一致**：规格与代码一致：临界 16 h，最近一段不算，κ·D ≈ 0.064。读计划原文时注意：阶段 7 计划 R-P7-32 原文写的是临界 15.84 h、「两周每晚 6 h ≈ +0.10」，已被 R-P7-F1 / F2 改掉。

#### 个人校准（用你的评分调天气）

**画面上**：没有独立的画面元素。几个月后，你的天气什么时候转雨、运动后是更晴还是更沉，会逐渐贴合你的评分。评分入口有三个：专注结束的五个小人、走动段的一键自评、感觉打卡。方法页「精神预报是人群模型」一节有静态说明。

**代表什么**：把人群模型调成你个人的参数。下雨的时候你的评分偏低，才算预报对了。

**白话算法**：攒够 30 条评分后，每 4 周试一次。阈值、午后低谷的幅度、日常运动的影响、睡眠欠账的分量，每样最多挪一小格，挑出「下雨时评分最低、晴天时评分最高」最明显的那一组。比现在的好才挪，否则不动。

**精确算法**：
- **标签有三类**：
  1. 本人点结束的读书会话的结束自评。参考时刻 = 会话结束。如果它归到的读段已经有分段自评，就不再落这一条。
  2. 走动段的分段自评。参考时刻 = min(读段实际终点, 点击时刻)。
  3. 感觉打卡。取「精力」，没有精力就用「感觉」；参考时刻 = 打卡时刻。同一当地日的同一时段（< 12:00 早、< 18:00 午、其余晚）只留记录最晚的一条。

  每条标签带上评分那一刻场景用的预报输入（currentForecastInputs）。没有预报输入（库里没有结算，或既没有主睡眠也没有心率）就不落。运动会话、以及 3 小时兜底收尾的自评不作为标签。

  Since SceneEngine 3.8.0 (LP1, pending Roger's adoption of the spec 10.3 note) the daytime sleep in those inputs is cut at the label's reference time (`ForecastInputs.daytimeSleepEnded(by:)`, applied once in `ForecastLabelRecorder`'s shared write step). A nap that ended after the reference time is dropped, so a rating made after such a nap stores different inputs from the scene's. `issuedAt` and `availableAt` keep the store-read time (LP1 preregistration addendum A3).

  Since 22 October 2026 (research handoff LP2, SceneEngine 3.7.0) each label declares its outcome: items 1 and 2 are `sessionRating` labels, and a check-in (item 3) writes an `energy` label when energy was answered plus a `feeling` label — no "energy, else feel" fallback. Only `energy` labels calibrate and score the forecast; the same-slot overwrite stays per check-in (R-P7-F5): the slot's latest check-in supplies its labels, so a later check-in without energy leaves the slot without an energy label. Personal parameters calibrated before 3.7.0 are kept (open owner decision; see spec 10.3). Older labels are recovered from the event kind and the retained check-in, otherwise marked `legacyUnknown` and never treated as energy.
- **何时运行**：
  - WeeklyJobRunner 在每次结算成功后检查：本周序号 − 上次成功序号 ≥ 4 才跑。
  - 作业只要正常返回就记为成功，标签不足、没真正校准也一样。所以攒够 30 条之后，最多还要再等 4 周。
  - 截止时刻 = 本周周一 00:00。取 [截止 − 26 周, 截止) 内记录的标签。
- **ForecastCalibrator.step**：距上次运行不足 4 周不跑；有效标签（参考时刻在窗内且不早于起床）< 30 条不跑。
- **候选**：
  - θ ∈ [0.25, 0.45]，步长 0.02。
  - A₁₂ ∈ [0.04, 0.16]，步长 0.02。
  - E₀_general ∈ [−0.2, 0.4]，步长 0.05。
  - κ ∈ {0, 0.003, 0.006, 0.012}，按下标移动。

  每个参数取当前值和 ±1 格，组合起来 ≤ 81 个。
- **目标**：ρ = Spearman(评分, −天气档)。
  - 天气档 = 用候选参数从起床跑 5 分钟时刻表，取参考时刻生效的那一档（晴 0、多云 1、雨 2，滞回照算）。
  - 并列取中位秩，再对秩做 Pearson。任一侧没有变化时 ρ 为 nil。
- **选择**：最大的 ρ 要大于当前的 ρ（nil 按 0）+ 1e-9 才移动。并列时先取移动总格数少的，再按 (θ, A₁₂, E₀_general, κ) 的字典序取小的。
- 跑了就落一条 forecastCalibration 事件，没动参数也落。lastRunAt = 截止时刻。个人参数存进 App Group 的「forecast.calibration」。
- τ、φ、A₂₄、W、长或高强度的 E₀、h、窗口都不校准。3.4.0 之前存的「e0」不读，运动项和 κ 回到初值。

**更新节奏**：每 4 周至多一次，在那周第一次结算成功之后跑。新参数在下一次场景刷新时生效。组件不读参数，时刻表由 app 预先算进快照。

**缺数据**：有效标签不足 30 条 → 用规格初值，结果与初值逐位相同。存的状态解不开 → 回到初值。

**代码位置**：`Sources/SceneEngine/ForecastCalibrator.swift:34`、`:54`、`:98`、`:114`、`:147`、`:171`、`:197`、`:215`；`Sources/SceneEngine/SceneConstants+Forecast.swift:123`；`Sources/SceneEngine/ForecastLabel.swift:8`；`Sources/SceneEngine/ForecastCalibrationState.swift:5`；`Sources/SceneEngine/ForecastCalibrationRun.swift:6`；`Sources/SceneEngine/ForecastParameters.swift:107`；`Sources/AppCore/ForecastCalibrationJob.swift:46`、`:74`、`:86`；`Sources/AppCore/ForecastCalibrationState+Defaults.swift:15`；`Sources/AppCore/ForecastLabelRecorder.swift:30`、`:46`；`Sources/AppCore/FocusSessionService.swift:181`；`Sources/AppCore/ExperimentUnitService.swift:165`；`Sources/AppCore/FeelCheckInService.swift:50`；`Sources/Insights/FeelCheckInRules.swift:22`、`:60`；`Sources/AppCore/WeeklyJobRunner.swift:50`、`:65`；`Sources/AppCore/SceneService.swift:228`；`App/AppEnvironment.swift:275`；`Sources/AppCore/MethodsContent.swift:284`

**规格与代码不一致**：
1. 规格（以及 ForecastLabel、ForecastLabelRecorder 的注释）写分段自评的参考时刻 = 该读段结束。代码取 min(读段实际终点, 点击时刻)：读段结束前就点的，按点击那一刻算。
2. 校准清单第 73 条写：命中率不高于「照抄昨天」时停止校准移动（冻结）。代码不自动冻结，交给 Roger 按真实数据决定。
3. 方法页说校准用「你自己点结束的读书专注的自评」和打卡两种，漏掉了走动段的分段自评；代码三类都用。

#### 预报记分卡（命中率与两个基线，详情层）

**画面上**：
- 设计上是方法页（详情层）的两句话，例如：「最近 N 条评分里，天气与你的感觉对上了 52%。作为对照，一直报多云对上 x%，照抄上一条评分对上 y%。」再加一句结论。
  (Since SceneEngine 3.7.0, research handoff LP2, the sentence counts energy answers only: "Over your last N energy answers, the weather matched your energy 52% of the time…" / 「最近 N 条精力回答里，天气与你的精力对上了 52%……」.)
- 现状：句子模板 ForecastScorecardCopy 已经写好、有测试，但 App 里没有任何视图调用它（全仓 grep 没有调用方）。方法页只渲染静态段落。
- 带 Wilson 区间的数字目前只出现在开发者工具 lr-inspect 的第 6 节。

**代表什么**：如实告诉你天气预报到底准不准，也就是它是否比两个最笨的规则更准：永远说多云；照抄你上一次的评分。

**白话算法**：把最近半年的每条评分分成低、中、高三档，和评分那一刻的天气（雨、多云、晴）对一对，看对上的比例。再看两个笨办法各对上多少。最后检验预报多对的那几条是不是只是运气。

**精确算法**：
- ForecastScorecard.evaluate(截止 = 本周周一 00:00)。
- **有效标签**：参考时刻在 [截止 − 26 周, 截止) 内，不早于起床，评分在 1…5。按 (参考时刻, 评分) 升序排列。
- 第一条只当「前一条」用，不评分。n = 有效条数 − 1；n < 20 就不出记分卡。
- **档位**：评分 1–2 为低，3 为中，4–5 为高。天气对应：雨 ↔ 低，多云 ↔ 中，晴 ↔ 高。
- **预报命中**：用参考时刻当时生效的个人参数，重算出的天气档等于评分档。生效参数 = ranAt ≤ 参考时刻的最后一次校准运行的 to；在那之前用初值。这是样本外口径。
  - 有一个小偏差：ranAt 记的是截止时刻（周一 00:00），而 app 实际换参数要等那周第一次结算后作业跑完。落在两者之间的几条标签，当时画的是旧参数，却按新参数评分。
- **两个基线**：
  - 恒报多云：评分档为中就算命中。
  - 持续性：前一条的档等于这一条，就算命中。
- 三者在同一批 n 条上算，各带 Wilson 95% 区间：
  - 中心 = (p̂ + z²/2n)/(1 + z²/n)。
  - 半宽 = z·√(p̂(1−p̂)/n + z²/4n²)/(1 + z²/n)。
  - z = 1.959964。0 次命中时下界取 0，全部命中时上界取 1。
- **配对比较**：b = 预报中而基线不中的条数，c = 反过来的条数。
  - b ≤ c → notBetter。
  - 否则做精确 McNemar 检验（双侧）：m = b + c，p = min(1, 2·Σ_{i=0}^{min(b,c)} C(m,i)/2^m)，在对数域计算。p < 0.05 → better，否则 indistinguishable。
- **结论句**：
  - 任一基线为 notBetter →「预报目前不比简单规则好」。
  - 两个基线都是 better →「到目前为止，预报比这两个简单规则都准」。
  - 其余 →「还说不上比简单规则准」。

  百分比取整，不显示区间。
- 不出记分卡时显示「攒够 {N} 条评分后，这里会给预报打分」，N = 21。
- 用当前的 SceneEngine 版本重算历史。每个截止时刻只落一条 forecastScorecard 事件，和校准跑不跑无关。

**更新节奏**：跟校准的周任务一起，每 4 周算一次，截止时刻为那周周一 00:00。

**缺数据**：可评分的标签 < 20 条（即有效标签 < 21 条）→ 不出数，只说「攒够 21 条评分后……」。

**代码位置**：`Sources/SceneEngine/ForecastScorecard.swift:17`；`Sources/SceneEngine/ForecastScorecard+Evaluation.swift:12`、`:24`、`:78`；`Sources/SceneEngine/ForecastRatingBand.swift:11`、`:25`；`Sources/SceneEngine/ForecastHitRate.swift:29`；`Sources/SceneEngine/ForecastBaselineComparison.swift:14`、`:22`；`Sources/SceneEngine/SceneConstants+Forecast.swift:153`；`Sources/AppCore/ForecastCalibrationJob.swift:115`、`:129`；`Sources/AppCore/ForecastScorecardCopy.swift:46`、`:60`；`Sources/AppCore/MethodsContent.swift:288`；`App/Settings/MethodsScreen.swift:21`；`Sources/InspectCore/ForecastSection.swift:49`

**规格与代码不一致**：
1. 规格说记分卡「只在详情层」，方法页文案也承诺「预报赢不了它们，这一页会照直说」。但 ForecastScorecardCopy.lines 和 ForecastCalibrationJob.latestScorecard 在 App 里都没有调用方，方法页（`App/Settings/MethodsScreen.swift`）只渲染静态的 MethodsContent，用户现在看不到命中率。
2. 方法页写「攒够 20 条评分后还会记分」，代码要 21 条有效标签（第一条只当「前一条」），「攒够 N 条」里的 N 渲染出来是 21。
3. 规格写「都带 Wilson 95% 区间」，面向用户的句子只给取整的百分比，区间只在 lr-inspect 里。

#### 位置 u（小人在坡上的位置）

**画面上**：
- 小人的脚底踩在坡线上（坡从左下往右上; a Go day's downhill from the upper left to the lower right）。路径参数 u 从 0 到 1：u = 0 是路的左端，u = 1 是路的右端。The ground line runs on past both ends of his road, straight, to the picture's left and right edges (since 25 December 2026, D-UI-26; until then a level piece joined each end).
- 占位渲染按坡角的真实屏幕角度画坡，两端各留半个小人宽；放不下时缩短小人走的那段路，角度不变。
- 各画布：
  - systemSmall、systemMedium、StandBy、accessoryRectangular、app 屏都按 u 摆放小人。
  - accessoryCircular 没有坡，忽略 u，小人放在固定中心。
  - accessoryInline 不画小人。
  - Live Activity 和灵动岛只画姿态小人，不画位置。
- 移动方式：
  - 组件里只在时间线条目切换时跳一下。
  - app 满屏开着肢体动画时，专注会话的走动段每秒前移一格（TimelineView 每秒一帧）。
  - 开了「减弱动态效果」也不是完全不动：app 屏改用每分钟刷新一次的 TimelineView，位置取时间线在那一分钟的值，所以每分钟跳一小步。

**代表什么**：「今天走到哪了」。昨晚睡得够不够，加上今天到此刻走的步数，折算成「如果天天这样，大约值多少寿命」，越靠右上越好。它不表示时刻，也不表示距离。画面上永远不出现「微生命」三个字，也不出现任何数字。

**白话算法**：
- 起点由昨晚的睡眠决定：睡够了，从大约 1/4 处出发；睡不到 6 小时，从坡脚出发。
- 之后随今天累计的步数往上走：0 到 4,000 步爬得慢，4,000 到 6,000 步最陡，1 万步到顶。60 岁及以上 8,000 步到顶。
- 每次结算或数据修正后，小人一次跳到正确位置，也可能往回跳。

**精确算法**：
- **输入**：结算行里存的当日位置阶梯 MicrolifeLadder，加上今日累计步数 stepsNow。
  - 阶梯由 AgeService 在结算时按本人的年龄、性别、寿命表和昨夜 TST 建好。
  - stepsNow 是 HealthKit 5 分钟桶的步数和。来源白名单是 Apple Watch 和 iPhone，跨来源的重复由 HealthKit 的 cumulativeSum 自己去重。
  - 起点是今晨主睡眠 end 所在的 5 分钟格（栅格对齐当地日）。没有可用的今晨主睡眠时（结算陈旧、待打分但库里没有新主睡眠、起床已超过 20 h），从当地零点算起。
  - 用的是原始步数，不含锻炼按 MET 折算的「活动步数」。
- **阶梯**：
  - 步数节点 [0, 4000, 6000, 8000, 10000]。≥ 60 岁时后四个点各减 2000，变成 [0, 2000, 4000, 6000, 8000]。
  - 各节点的岁当量是 [+3.0, +2.2, 0, −1.7, −2.8]。其中首点 +3.0 只用于画面；结算里 ≤ 4,000 步仍按常数 +2.2。
  - 步数项 ML_i = −k × r_steps(0.5) × w_steps(0.5) × years_i。
  - 睡眠项 sleepML = −k × r_sleep(0.85) × w_sleep(0.4) × sleepYears。sleepYears：TST < 6 h 为 1.3；6–8.5 h 为 0；> 8.5 h 为 0。睡眠未打分时 TST 记为未知，按 0（睡够）算。
  - k = 17,532 × s(age) / (RLE × 365.25)。
- **位置**：
  - ML(t) = sleepML + 分段线性插值(stepsNow)，两端封顶。
  - ML_min = sleepML(< 6 h) + ML(首点)，ML_max = 0 + ML(末点)。
  - u = clamp((ML − ML_min)/(ML_max − ML_min), 0, 1)。
  - k 在分子分母里约掉，所以 u 与年龄、性别无关；只有 ≥ 60 岁的节点平移会改变它。
- **黄金值**（用 k = 1 复算，与代码注释一致）：

| | 0 步 | 4,000 步 | 6,000 步 | 8,000 步 | ≥ 10,000 步 |
|---|---|---|---|---|---|
| 睡够 | 0.234 | 0.339 | 0.630 | 0.855 | 1.0 |

  短睡的人 0 步时 u = 0，全天最高约 0.766。
- **专注会话的走动段**：
  - 按节奏表预期的每分钟 80 步换算：Δu = (ML_steps(s0 + 80 × 分钟) − ML_steps(s0)) / range。
  - s0 从 stepsNow 起，只把快照生成之后才结束的段累加进 s0。
  - 时间线按段内已过的比例线性累积，而且只累积快照生成之后的部分。
  - 只要小人带 figureSketch 标志，就完全不累积。佩戴不足、步数读不到、年龄校准中三种情况都算。所以新用户在校准期（至少 3 周，可能 8 周以上）开专注时，走动段里小人原地不动。
- **结算跳变**：新结算写入新阶梯（含真实 TST）后，下一次刷新时一次跳到新起点，可能往回跳。
- **还没有任何结算时**（车道 I T36）：用参照阶梯近似（35 岁男、WORLD 寿命表、今晨主睡眠的 totalSleepTime，这里不看是否已打分）。第一份结算之后换成本人的阶梯。

**更新节奏**：
- 每次写场景快照都重算。触发包括：HealthKit stepCount / heartRate 后台交付、app 回前台、解锁、BGAppRefresh、结算后、运动结束、会话开始和结束。
- 设备锁定时整次刷新静默跳过，不写快照。
- 快照每次刷新都写；组件的显式 reload 有预算：位置或姿态类要距上次放行 ≥ 10 分钟、且当天已放行 < 24 次；结算类每天 < 3 次。会话刷新本身不 reload，由会话服务另外 reload。
- 规格的目标是手机端 5–10 分钟（最坏约 1 小时），app 在前台时即时。
- 组件快照有效到生成之后第一个当地 04:00，过期改画占位线稿（u = 0）。

**缺数据**：
- 以下情况小人画成线稿，u 固定为 0，不画投影，走动段 Δu 也不累积：
  - stepsNow 为 nil：从起点到现在，白名单来源（手表和 iPhone）一条步数样本都没有。这包括 HealthKit 读不到（会落一条 degraded 事件），也包括起床后第一条步数样本进 HealthKit 之前的那一小段。
  - 昨日佩戴不足：上一周期白天窗里有心率的 5 分钟桶 < 120 个（约戴表 < 10 h），或者报告判 Apple 数据不可用。只有 iPhone、没有手表的用户落在这一条。
- 年龄校准中也是线稿，但 u 照算、投影照画，只是走动段不累积。
- 昨夜没有主睡眠记录（今晨待打分且库里没有新主睡眠），或结算陈旧（> 36 h）：睡眠项按睡够（0）出发，起点约 0.234；坡面虚线，天空空白；日内步数从当地零点起算。
- 今晨待打分（库里已有新周期和新主睡眠，今天还没结算）：坡面虚线，位置照算，睡眠项沿用上一份结算（见下面不一致第 1 条）。
- 主睡眠的 end 距今 > 20 h：不再当作今晨起床，日内桶从当地零点起算。
- 阶梯退化（max ≤ min）：u = 0。
- TRAVEL 日：位置照常。
- app 里还没有任何快照：全线稿，u = 0。

**代码位置**：`Sources/SceneEngine/PositionMapper.swift:9`；`Sources/SceneEngine/SceneComposer.swift:36`、`:53`、`:65`；`Sources/VitalsCore/MicrolifeLadder.swift:34`、`:40`、`:43`；`Sources/AgeEngine/MicrolifeLadderBuilder.swift:16`；`Sources/AgeEngine/MicrolifeConverter.swift:22`、`:92`；`Sources/AgeEngine/AgeParameters+Microlife.swift:33`、`:42`、`:57`、`:87`；`Sources/Ingestion/AgeService.swift:140`、`:157`；`Sources/Ingestion/SettlementCoordinator.swift:689`；`Sources/AppCore/SceneInputsBuilder.swift:103`、`:142`、`:144`、`:249`；`Sources/AppCore/SceneService.swift:308`、`:418`、`:441`、`:500`、`:589`；`Sources/HealthKitSource/HealthKitSource.swift:407`；`Sources/HealthKitSource/HealthKitQuerying.swift:178`；`Sources/SceneEngine/SceneTimelineBuilder.swift:96`；`Sources/SceneRendering/SceneFocusTimer.swift:37`；`Sources/FocusSession/FocusSessionMachine.swift:141`；`Sources/FocusSession/FocusConstants.swift:40`；`Sources/AppCore/ReloadBudget.swift:49`；`Sources/AppCore/AppCoreConstants.swift:16`、`:92`、`:96`；`Sources/WidgetCore/SceneWidgetPlanner.swift:20`；`Sources/SceneRendering/PlaceholderLayout.swift:65`；`Sources/SceneRendering/PlaceholderFigureLayer.swift:15`；`App/Screens/SceneScreenContent.swift:95`；`Widget/Views/AccessoryInlineView.swift:4`

**规格与代码不一致**：
1. 推断，相关测试只断言了虚线、天空和字幕，没有断言位置（SceneServiceTests.freshnessRewritesFacts）。规格 10.1 写：「起床到结算之间（recovery 未 SCORED）：睡眠项未知，按 ML_sleep(6–8.5 h) 计」。代码里，今晨主睡眠已进库、今天还没结算时（freshness = pendingNewerCycle(hasSleepRecord: true)），SceneService.sceneBasis 仍直接解码上一份结算的阶梯（`SceneService.swift:418`），睡眠项是上一份结算那一晚 TST 的折算，没有改成按睡够。SceneComposer 只在 hasSleepRecord = false 时把睡眠项置 0（`SceneComposer.swift:36`）。所以如果上一份结算那晚睡了不到 6 h，今早的起点是 0 而不是 0.234，要等今日结算才跳到正确位置。
2. 口径差异，是规格内部两处不同，不是代码偏离：6.6 规定微生命的步数项读「活动步数」（骑行、游泳、轮椅等按 MET 折成当量），而 10.1 和代码的画面位置读 HealthKit 原始步数。结果是骑行、游泳的日子小人不前进，结算里的微生命却计入了；轮椅推动在画面上同样不会让小人前进。

#### 虚线投影 û（傍晚能走到哪）

> **25 December 2026 (D-UI-25):** the scene Home and the Home Screen widgets no longer draw it (`SceneParameters.withoutProjectedPosition`), because nothing beside it said what it was. The classic
> Home and the Lock Screen's rectangle still do, and the Steps page has it as the dashed line of its chart; Methods speaks of that one.

**画面上**：
- 从小人脚下（u）沿坡往前，画到 û 的一段淡虚线。
- 占位画法：彩色时为赭色，单色或锁屏时为墨色；不透明度 0.85，线宽 1.5 pt，虚线 3/4，抬离坡线 4 pt，终点有一个半径 2.5 pt 的小圆点。
- 有坡的画布都画：systemSmall、systemMedium、StandBy、accessoryRectangular、app 屏。
- accessoryCircular 没有坡，不画；accessoryInline、Live Activity、占位线稿也不画。
- 年龄校准中的线稿小人前面照样画投影。规格 10.6 说中号组件「虚线投影完整」。

**代表什么**：照现在的节奏，到睡前大概能走到哪。它给你一个可以追的目标形状，不是数字。

**白话算法**：用最近两小时的步行速度，乘上离平时上床还剩的时间，估计今天还会再走多少步，再换算成坡上的位置。只有比当前位置明显领先（超过整条路的 5%）时才画出来。

**精确算法**：
- rate₁₂₀ = 最近 120 分钟内（桶起点在 [now − 120 min, now) 内）的步数和 ÷ 120（步/分）。分母固定为 120，所以起床不到 2 小时时速率被稀释，投影偏保守。窗内没有任何步数样本时为 nil。
- 剩余清醒分钟 = (今日习惯入睡时刻 − now) / 60，下限 0。
  - 习惯入睡 = 近 28 日非小睡主睡眠 start 的当地钟点中位数。12:00 以前的入睡按 +24 h 计，取中位后再归回 [0, 24 h)。
  - 之后放到 now 所在的当地日上：钟点 < 12:00 视为次日凌晨，否则就是当天这个钟点。
- steps_proj = min(stepCap, stepsNow + rate₁₂₀ × 剩余分钟)。stepCap = 阶梯末点（10,000；≥ 60 岁为 8,000）。
- û = u(steps_proj)，和位置用同一阶梯、同一公式。
- 可见性：只有 û − u > 0.05 才画，否则为 nil。速率、剩余分钟或步数不是有限数时不外推（û = u，于是不画）。
- 时间线展开（组件条目、app 帧）里，û 固定为快照生成时算出的值。走动段的 Δu 让 u 追到 û − 0.05 以内时，投影就隐藏。
- 午夜后（推断，没有测试覆盖）：「今日」按 now 的当地日取。
  - 过了零点还没睡的人，当晚 23:30 的习惯入睡会被算成新日期的 23:30，剩余约 23 h。
  - 入睡在零点后的人（例如 00:30），在 00:15 时会被算成次日 00:30，剩余约 24 h。
  - 只要近 2 小时有步数，投影就会外推近一整天，通常直接顶到封顶。规格的本意是此时剩余 0、不画。

**更新节奏**：与位置同步，每次写快照重算一次。两次快照之间（组件条目、app 帧）不重算，只按位置的变化决定显隐。

**缺数据**：以下情况都不画：
- rate₁₂₀ 为 nil（近 2 小时没有步数样本）。
- 没有习惯入睡时刻（28 日内没有主睡眠）。
- 当天已过习惯入睡时刻、还没过零点（剩余为 0）。
- 小人因佩戴不足或步数读不到画成线稿（此时 u = 0，不算投影）。
- 已在坡顶，或已达步数封顶。
- 占位线稿，或快照过期。

例外：年龄校准中的线稿照常画投影。

**代码位置**：`Sources/SceneEngine/PositionMapper.swift:18`；`Sources/SceneEngine/SceneComposer.swift:103`、`:111`；`Sources/SceneEngine/SceneConstants+Scene.swift:29`、`:31`；`Sources/AppCore/SceneInputsBuilder.swift:218`、`:229`、`:257`；`Sources/AppCore/SceneService.swift:379`、`:513`；`Sources/AppCore/AppCoreConstants.swift:89`、`:101`；`Sources/SceneEngine/SceneTimelineBuilder.swift:47`；`Sources/SceneRendering/PlaceholderBackdrop.swift:72`；`Sources/SceneRendering/PlaceholderLayout.swift:97`；`Sources/SceneRendering/PlaceholderPalette.swift:60`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:121`

**规格与代码不一致**：
1. 规格 10.6 家族表里，accessoryRectangular 只列「坡 + 小人姿态快照 + 天气符号」；代码的占位渲染在锁屏矩形组件里也画投影虚线（PlaceholderBackdrop 只按「有没有坡」判断）。
2. 规格只说 rate₁₂₀ 是「最近 120 分钟的步数速率」，没写明起床不满 2 小时时怎么处理。代码固定除以 120 分钟，不按实际已醒分钟数，所以起床后头两小时投影偏短。
3. 规格写「剩余清醒分钟 = 28 日中位入睡时刻 − 现在（下限 0）」，过了入睡时刻应为 0。代码按 now 的当地日放置入睡时刻，零点后还没睡的人会得到约 23–24 h 的剩余时间（推断）。

### 此刻：姿态与专注

#### 活动识别（五种姿态的底层判定）

**画面上**：本身不画。它的输出决定小人用五套骨架里的哪一套。组件里是一帧快照，app 满屏才有肢体动画。

**代表什么**：小人此刻在做的事，就是你此刻的身体活动：坐着、走路、运动，或者不知道。组件上看到的是「几分钟到一小时前的你」，app 打开的那一屏是即时的。

**白话算法**：
- 手机每 5 分钟一格，看手表记下的步数和心率，跟你平时安静时的心率比：
  - 步数很少、心率平稳，算「坐着」。
  - 有一定步数、心率没高太多，算「走路」。
  - 步数很多或心率明显高，算「运动」。
  - 手表 15 分钟没有心率，算「不知道」。
- 要连续几格都像，才切换。运动要等你真的停下来（几乎不走、心率回到平时附近），才算结束。

**精确算法**：
- **输入**：
  - 日内 5 分钟桶：Apple Watch 心率桶均值、步数桶和。从今晨主睡眠结束（起床超过 20 h 的不算）或当地零点起，向下取整到当地日的 5 分钟格。
  - HR_base（平时安静心率）。
  - 最近 20 分钟的 Apple 锻炼。
- **HR_base 三级回退**：
  1. 14 天窗内「白天」的静止桶心率中位数。白天 = 桶起点不落在任何睡眠记录内（含小睡）；静止桶 = steps == 0（不是 nil）且有心率。要求窗内有心率的当地日 ≥ 14 天，且静止桶 ≥ 24 个。
  2. 否则用 7 天窗（≥ 7 天、≥ 24 个桶）。
  3. 否则取近 7 天周期里最晚一个 SCORED 且带 RHR 的 recovery 的睡眠 RHR + 8 bpm（不限来源）。
  4. 都没有 → nil。

  缓存：算出的值按当地日缓存，同一天换了结算也不重算；「不可得」按当地日 + 结算周期缓存，结算换了才重算；读到一半锁屏不缓存。
- **每桶判定**（桶内没有心率时，HR − base 按 0 算，只看步数）：
  - 静坐：步数 < 20 且 HR ≤ base + 10。
  - 走路：步数 ≥ 100 且 HR ≤ base + 25。
  - 运动：步数 ≥ 650，或 HR ≥ base + 30。
  - 按 运动 > 走路 > 静坐 取本桶满足的最高态；可以一个都不满足。
- **状态机**：
  - 最高态 = 当前态 → 保持，清掉候选，宽限回满。
  - 最高态高于当前态（当前是未知时，任何态都算更高）→ 候选累积：同一候选 +1，换候选重置为 1。静坐 2 桶、走路 1 桶、运动 2 桶确认进入。stateSince = 确认那一桶的起点。
  - 最高态更低或没有 → 回落：
    - 静坐没有更低的态，保持。
    - 走路宽限 1 桶。第 1 个不满足走路的桶，如果满足静坐就落到静坐；否则保持走路。保持的情形是 20–100 步/5 分，或 < 20 步但 HR 在 base + 10 到 + 25 之间。
    - 运动只在「结束量级」的桶（HR < base + 15 且步数 < 100）上消耗宽限：普通运动 1 桶，断续运动 4 桶。不是结束量级的桶（任何 ≥ 100 步的走路桶、间歇里的回落）让宽限回满。宽限耗尽的那一桶必须同时满足静坐（< 20 步且 HR ≤ base + 10），才真的落到静坐；否则宽限回满，继续算运动。落到走路的分支在现在的阈值下走不到。
  - 结果：
    - 普通运动在第一个「几乎不走、心率回到 base + 10 以内」的桶结束。
    - 断续运动要连续 4 个结束量级的桶，且第 4 个满足静坐。
    - 跑完步走路回家期间（每 5 分钟 ≥ 20 步），一直算运动。
- **断续运动**：本次刷新时刻前 20 分钟内结束（或仍在进行）的 Apple 锻炼，类型属于 golf / tennis / badminton / squash / racquetball / tableTennis / basketball / soccer / americanFootball / baseball / softball / volleyball / handball / cricket / rugby / hockey / lacrosse。这个布尔值对本次推进的整批桶一律适用。推断：批次晚到 1 小时时，结束早于 20 分钟的断续锻炼用不上 20 分钟的宽限。
- **未知**：本桶起点距最近一个有心率的桶起点 ≥ 15 分钟（也就是从连续第 3 个无心率桶起），或从没见过心率 → 未知。进入未知时不清候选计数。
- **运动结束时刻**：运动 → 静坐的那一桶起点，记为 lastExerciseEnd。HealthKit workoutType 交付也会把 lastExerciseEnd 推到锻炼结束时刻（取较晚的）。

**更新节奏**：
- 每次场景刷新只推进完整的新桶（桶终点 ≤ now，且起点晚于上次处理的桶）。
- 刷新来源：HealthKit stepCount / heartRate 后台交付（系统上限每小时一次）、app 回前台（即时查询）、解锁、BGAppRefresh、结算、会话开始和结束、workoutType 交付。
- 每次刷新都写快照。postureOrPosition 的 reload 每次都尝试，不比较姿态是否真变了；距上次放行 ≥ 10 分钟且当天 ≤ 24 次才放行。
- 识别判定的运动结束只记日志，不单独 reload。只有 workoutType 交付走不计预算的 exerciseEnd reload。
- 识别状态持久化在 App Group。

**缺数据**：
- 手表 15 分钟没有心率 → 未知 → 站着看路。
- HR_base 三级都不可得 → 识别本轮不推进，连「未知」也不判，姿态停在上次存下的状态。这些桶不记为已处理，基线恢复后补推当天的；当天落一行 degraded。
- 日内桶读不到 → 空桶，不推进，落 degraded。
- 设备锁定 → 整次刷新静默跳过，解锁后补。

**代码位置**：`Sources/SceneEngine/ActivityRecognizer.swift:36`、`:48`、`:57`、`:90`、`:120`、`:133`、`:202`、`:215`；`Sources/SceneEngine/SceneConstants+Activity.swift:21`、`:32`、`:45`、`:68`、`:77`、`:87`、`:91`；`Sources/AppCore/HeartRateBaselineResolver.swift:32`；`Sources/AppCore/ActivityRecognitionStore.swift:42`；`Sources/AppCore/AppCoreConstants.swift:60`、`:63`；`Sources/AppCore/SceneService.swift:126`、`:308`、`:323`、`:336`、`:643`、`:679`、`:693`；`Sources/AppCore/TriggerHub.swift:206`；`Sources/AppCore/ReloadBudget.swift:45`；`Sources/HealthKitSource/BackgroundDeliveryPlan.swift:34`

**规格与代码不一致**：
1. 规格的断续运动 = 锻炼类型为高尔夫、网球、球类，或者运动 20 分钟内出现 ≥ 2 段 ≥ 3 分钟的静止。代码只认锻炼类型；第二条没实现。
2. HR_base 不可得时，识别状态整个冻结，小人可能一直停在旧姿态（比如一直在「走路」）。规格没写这种情形。
3. 规格的运动结束 = HR < base + 15 且步数 < 100，持续满宽限。代码另外要求宽限耗尽那一桶满足静坐（< 20 步且 ≤ base + 10），否则继续算运动。20–99 步、或 HR 在 base + 10 到 + 15 之间的桶，规格算结束，代码不算。
4. 规格 10.6 写「运动结束重算 E 后 reload」。识别判定的运动结束不触发 reload，只有 HealthKit 锻炼交付触发。

#### 姿态·站着看路

**画面上**：站立骨架（占位：figure.stand + 背包 + 头旁高光星）。app 满屏按 0.2 Hz × 精神头步频倍率做 ±2% 的呼吸缩放，组件只画一帧。以下场合也画站着：占位线稿；app 屏还没有快照时；Live Activity 收尾时；会话过了兜底时刻而 app 还没收尾时的时间线。

**代表什么**：「暂时不知道你在做什么」（手表没戴、没同步或没授权），或者刚坐下不到 10 分钟的过渡。

**白话算法**：没有手表数据，或者你刚停下来、坐了不到十分钟，小人就站着看前面的路。

**精确算法**：
- PostureMapper：识别为未知 → standing；识别为静坐且 now − stateSince < 10 分钟 → standing。stateSince 是确认进入静坐的那一桶的起点。
- 会话姿态时刻表已过最后一段终点（兜底到了、app 还没收尾）→ standing。Live Activity 收尾时 posture 固定为 standing。占位线稿（SceneWidgetPlaceholder.parameters）和 SceneScreenFrame.noData 都是 standing。
- 本人结束或运动自动收尾后写的那张快照，不带姿态时刻表，姿态按识别重算。所以久坐的读书会话结束后，通常直接画坐着读书或歇着，不画站着。
- 时长：
  - 从未知进入静坐：要 2 个静坐桶，stateSince 取第 2 桶的起点，再过 10 分钟才画坐。从坐下算约 15–20 分钟。
  - 从走路或运动回落到静坐：只要 1 桶，stateSince = 该桶起点，约 10–15 分钟。
- 关键一点：10 分钟到点时没有时间线条目，「站 → 坐」要等之后第一次写快照才出现。组件还要等那次 reload 放行，而手表数据的后台交付最快每小时一次，所以组件上「站着」可能在坐下后持续约一小时。app 屏每 60 秒重读一次快照，但快照本身也要等触发（回前台、数据交付）才会重写。

**更新节奏**：只在写快照时重算。10 分钟阈值没有自己的时间线条目。

**缺数据**：它本身就是缺数据时的姿态。

**代码位置**：`Sources/SceneEngine/PostureMapper.swift:16`、`:36`；`Sources/SceneEngine/SceneConstants+Activity.swift:106`；`Sources/SceneEngine/SceneComposer.swift:71`；`Sources/SceneEngine/SceneTimelineBuilder.swift:80`、`:123`；`Sources/FocusSession/LiveActivityContentBuilder.swift:33`；`Sources/WidgetCore/FocusActivityPresentation.swift:45`；`Sources/WidgetCore/SceneWidgetPlaceholder.swift:34`；`Sources/AppCore/SceneScreenFrame.swift:17`；`Sources/AppCore/KeyframeClock.swift:11`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:12`、`:95`；`App/Screens/SceneScreenContent.swift:59`

**规格与代码不一致**：
1. 规格 10.5 写「运动收尾……小人摘头巾变回走路」。代码里运动结束时识别落到静坐（落到走路的分支走不到）。会话覆盖解除后，小人先「站着看路」到 stateSince + 10 分钟，再按静坐规则变成「坐着读书」或「歇着」。Live Activity 收尾也画站着。
2. 规格 10.4 只说静止 < 10 分钟画站着，没提这个切换在组件里要等下一次刷新；代码也没有为它放时间线条目。

#### 姿态·走路

**画面上**：走路骨架（占位 figure.walk），横向拉伸 × 步幅 σ。app 满屏 1.0 Hz × 精神头步频倍率（Go 1.10、Steady 1.00、Care 0.90、Recover 0.80），起伏 |sin 2πφ| × 0.05 × 抬脚 × 小人高。组件只画一帧快照。

**代表什么**：你此刻在走路（高尔夫这类也算），或者在专注会话的走动段。（app 里单击场景后那 1.5 秒「起身走向岩台」的预演随 Field Notebook 删了：按「Start focus」即开始，A1、D-UI-10 第 2 条。）

**白话算法**：最近 5 分钟走了 100 步以上、心率比平时高不到 25，小人就在走。开了读书专注，到点起身的那几分钟也画成走。

**精确算法**：
- 识别为走路 → walking。会话走动段 → walking，覆盖识别。app 屏待开始读书的 1.5 秒取消窗内 → walking（SceneScreenFrame，只在 app 屏，不是数据）。
- 进入走路要 1 桶（≥ 100 步且 HR ≤ base + 25）。第 1 个不满足走路、但满足静坐的桶就回落。既不像走、也不像坐的桶（20–100 步/5 分，或 < 20 步但 HR 在 base + 10 到 + 25 之间）保持走路。
- 运动之后的走路桶不会把识别从运动拉回走路，跑后走路仍画跑。

**更新节奏**：识别刷新时；会话中按时刻表的段端点；app 待开始时即时。

**缺数据**：无（缺数据时画「站着看路」）。

**代码位置**：`Sources/SceneEngine/PostureMapper.swift:16`；`Sources/SceneEngine/ActivityRecognizer.swift:109`、`:202`；`Sources/AppCore/SceneScreenFrame.swift:55`；`Sources/SceneRendering/PlaceholderFigureStyle.swift:41`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:93`；`Sources/AppCore/AppCoreConstants+Screen.swift:13`；`Sources/SceneEngine/SceneConstants+Scene.swift:69`

#### 姿态·坐着读书

**画面上**：坐姿骨架（占位 figure.seated.side.right），手里一本书（book.fill，赭色）。app 满屏按 0.25 Hz × 步频倍率做 ±2% 的呼吸缩放，占位里没有翻页帧。画在坡线上的当前位置 u 处（脚踩在 u 点）。代码里没有岩台。

**代表什么**：有两重含义。① 专注读书会话的读段。② 识别为静坐 ≥ 10 分钟时的默认坐姿：读书、开会、开车都算，并不代表你真在读书。

**白话算法**：坐着超过十分钟，又不属于「该歇着」的情况，就画成坐着看书。开了读书专注，读段里也是这个姿态。

**精确算法**：
- 识别为静坐、now − stateSince ≥ 10 分钟、且歇着的三个条件都不成立 → reading。会话读段 → reading，覆盖识别。
- 由时间触发的变化都没有时间线条目，只在之后第一次写快照时生效：坐满 10 分钟从站变坐；E(t) 降到 0.1 以下，从歇着变回读书；到入睡前 30 分钟，变成歇着。

**更新节奏**：识别刷新时；会话中按时刻表。

**缺数据**：今晨档缺失、没有入睡历史、没有预报输入（E = 0）时，歇着的条件都按不成立处理，所以缺数据时更容易落到坐着读书。

**代码位置**：`Sources/SceneEngine/PostureMapper.swift:36`；`Sources/SceneEngine/Posture.swift:4`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:63`、`:95`；`Sources/SceneRendering/PlaceholderFigureStyle.swift:49`；`Sources/SceneRendering/PlaceholderLayout.swift:65`；`Sources/AppCore/AppCoreConstants+Screen.swift:17`

**规格与代码不一致**：规格的读段是「在岩台上翻书」，app 屏要「翻书四帧」。代码没有岩台，也没有翻页帧；同一个坐姿既表示专注读段，也表示普通静坐。画面上只能靠两处区分：专注时坡下多一条计时细线，组件按钮变成「结束」。

#### 姿态·戴头巾跑

**画面上**：跑步骨架（占位 figure.run）。占位符号没有头巾；规格要头巾拉成一条线。app 满屏 1.5 Hz × 步频倍率，组件只画一帧快照。运动会话里位置不连续移动，也没有计时细线。

**代表什么**：你在运动（跑步，或骑车、划船这类没有步数但心率高的活动），或运动专注会话正在进行。

**白话算法**：连续两个 5 分钟都步数很多（≥ 650），或心率比平时高 30 以上，小人就戴上头巾跑。要等你几乎不走、心率回到平时附近，才停下来。跑完步走路回家的那段路上，小人仍在跑。

**精确算法**：
- 识别为运动 → running。运动会话全程（单段，到 4 h 兜底）→ running，覆盖识别，直到收尾。
- 进入：连续 2 桶满足「步数 ≥ 650 或 HR ≥ base + 30」。
- 退出（见「活动识别」）：
  - 普通运动在第一个「< 20 步且 HR ≤ base + 10」的桶落到静坐。
  - 断续运动要连续 4 个结束量级的桶（HR < base + 15 且 < 100 步），且第 4 个满足静坐。
  - 中间任何 ≥ 100 步的走路桶都会让宽限回满，所以跑后走路、整理放松期间都画跑。
- 运动会话的收尾方式：
  - 时钟检查读识别的 lastExerciseEnd（要晚于会话开始）作为结束时刻。设备锁定时，时钟检查推迟到解锁。
  - HealthKit workoutType 的 .immediate 交付（最近 1 小时内结束的 Apple 锻炼），以锻炼结束时刻收尾。
  - 本人结束。
  - 4 h 兜底。

**更新节奏**：识别刷新时；运动会话开始和结束时 reload。

**缺数据**：识别不推进时（HR_base 不可得），运动会话只能靠锻炼交付、本人结束或 4 h 兜底收尾。

**代码位置**：`Sources/SceneEngine/PostureMapper.swift:34`；`Sources/SceneEngine/ActivityRecognizer.swift:215`；`Sources/SceneEngine/SessionOverride.swift:14`；`Sources/FocusSession/FocusSessionMachine.swift:222`；`Sources/AppCore/FocusSessionService.swift:200`、`:233`；`Sources/AppCore/TriggerHub.swift:206`；`Sources/SceneRendering/SceneFocusTimer.swift:55`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:12`；`Sources/AppCore/AppCoreConstants+Screen.swift:15`

**规格与代码不一致**：
1. 占位符号没有头巾。这是美术待做，属于渲染层，不是逻辑差异。
2. 退出条件比规格严，见「活动识别」不一致第 3 条。

#### 姿态·歇着

**画面上**：歇息骨架（占位 figure.cooldown，弯腰）。app 满屏 0.2 Hz × 步频倍率，±2% 呼吸缩放；组件只画一帧快照。

**代表什么**：你坐着，而且身体处在「该歇」的状态：刚做完一次长或高强度的运动，或今晨状态是 Recover（陡坡），或快到你平常睡觉的时间了。

**白话算法**：坐了十分钟以上，并且满足下面任意一条，小人就画成歇着：
- 刚做完一场有记录的长时间或高强度运动，不到一小时。
- 今天早上身体状态是最差的那一档。
- 离你平时上床不到半小时。

**精确算法**：
- 前提：识别为静坐，且已持续 ≥ 10 分钟。以下任一成立就画歇着：
  1. **E(t) > 0.1**。
     - E(t) = E₀·exp(−(t − t_end)/90 分钟)。t_end = 识别记下的 lastExerciseEnd 与 (日内起点, now] 内已结束的 Apple 锻炼中较晚的那个。
     - E₀：把 Apple 和 WHOOP 锻炼合并成「一次训练」。在 [开始, 结束 + 30 分钟] 内盖住 t_end 的训练里，只要有一次是长（≥ 60 分钟）或高强度（zone 4–5 ≥ 10 分钟；先看 Apple 区间，不可用时回退到 WHOOP zone_durations），E₀ 就是 0.20，这时运动后约 62 分钟内成立（90·ln2）。
     - 其余情况，包括只被识别看到、没有锻炼记录盖住的运动，E₀ = e0General，初值 0，不成立。e0General 的个人校准范围是 −0.2…0.4、步长 0.05。如果校准到 > 0.1，一般运动后也会画歇着，持续 90·ln(E₀/0.1) 分钟。
     - 没有预报输入（无主睡眠、无心率）时 E = 0。这一条和天气组「刷新路径有 06:00 兜底、预报输入不会为 nil」的口径不一致，待核。
  2. **今晨显示档 = Recover。**
  3. **now ≥ 今日习惯入睡时刻 − 30 分钟。** 习惯入睡 = 近 28 天（按 end 落窗）非小睡睡眠 start 的当地钟点中位数，12:00 以前的钟点 +24 h 再取中位；按 now 所在的当地日落到具体时刻，钟点 < 12:00 视为次日凌晨。
- 会话进行中不会出现歇着（会话覆盖）。三个条件都只在写快照时重新判断，没有时间线条目。

**更新节奏**：识别刷新时。HealthKit workoutType 交付时重算并 reload 一次（不计预算）。识别判定的运动结束随普通刷新生效，不单独 reload。

**缺数据**：没有今晨档 → 条件 2 不满足；没有入睡历史 → 条件 3 不满足；没有运动记录或没有预报输入 → E = 0。

**代码位置**：`Sources/SceneEngine/PostureMapper.swift:48`；`Sources/SceneEngine/SceneConstants+Activity.swift:106`；`Sources/SceneEngine/TwoProcessModel.swift:75`；`Sources/SceneEngine/SceneConstants+Forecast.swift:59`、`:131`；`Sources/AppCore/SceneInputsBuilder.swift:190`、`:218`、`:229`、`:267`；`Sources/AppCore/AppCoreConstants.swift:108`；`Sources/AppCore/SceneService.swift:356`、`:379`、`:564`、`:700`

**规格与代码不一致**：疑似代码缺陷（推断；唯一相关的测试只验证 12:00 前钟点的换算）。「今日习惯入睡时刻」按 now 所在的当地日计算，过了午夜就滚到下一晚。结果是：
- 午夜后坐着不再画歇着。
- 习惯入睡晚于 00:30 的人，这一条永远不成立。
- 在 00:00–00:30 入睡的人，只在午夜前几分钟成立。

规格的本意是从「28 日中位入睡时刻 − 30 分钟」起一直成立，直到入睡。

#### 专注会话对姿态的覆盖（会话姿态时刻表）

**画面上**：会话进行中，小人按预排的时刻表换姿态：读段坐着读书，走动段走，运动会话跑。结束后交回活动识别。组件在每个段端点放一条时间线条目，不耗 reload 预算。

**代表什么**：开了专注，小人照专注的安排动，不看手表识别。

**白话算法**：专注一开始，就把整场「读多久、走多久」排好，小人到点自己换姿势。

**精确算法**：
- SessionOverride(phase)：reading、walking、exercising 分别对应坐着读书、走路、戴头巾跑。不为 nil 时，PostureMapper 忽略其它输入。
- 写快照时，把整场预排的段写成 PostureInterval [start, end)。会话已结束时不写。
- 组件和 app 都经 SceneTimelineBuilder.posture(at:) 取姿态：落在某段内 → 该段的姿态；已过最后一段终点 → 站着；在第一段之前或没有段 → 基参数（识别）。
- 库里还没有任何场景快照时（首次刷新之前，或会话开始那次快照因锁屏等原因没写成）：app 屏用 SceneScreenFrame.noDataParameters，组件用 sessionWithoutSceneTimeline，照会话行画线稿加会话姿态，按钮显示「结束」。自 T36 起，「还没有任何结算」已不妨碍写快照。

**更新节奏**：会话开始时一次排到兜底（读书 3 h、运动 4 h）。会话开始和结束时各写一次快照并 reload。

**缺数据**：会话行的段表解不开 → 读书按坐、运动按跑。

**代码位置**：`Sources/SceneEngine/SessionOverride.swift:14`；`Sources/AppCore/SessionOverride+Phase.swift:7`；`Sources/AppCore/SceneService.swift:502`、`:589`；`Sources/AppCore/FocusSessionService.swift:320`；`Sources/SceneEngine/SceneTimelineBuilder.swift:80`；`Sources/AppCore/SceneScreenFrame.swift:39`；`Sources/WidgetCore/SceneWidgetLoader.swift:85`；`Sources/WidgetCore/SceneWidgetPlanner.swift:91`；`Sources/WidgetCore/SceneWidgetFocus.swift:42`

#### 岩台

**画面上**：
- 规格：读书专注时，小人坐在岩台上翻书，倒计时画在岩台旁。systemMedium「岩台可见」。美术资产有「近景路与岩台（4 坡度）」，样张有「岩台读书」。
- 代码：没有任何岩台的几何、图层或资产。它只出现在注释里（app 屏原来的提示「走向岩台 · 再点一下取消」随 Field Notebook 删了，A1）。

**代表什么**：设计意图是专注读书的「座位」，表示你正在一段读书专注里。它本身不承载任何数值。

**白话算法**：纯美术道具，没有算法。Field Notebook 起按首页的「Start focus」即开始（D-UI-10 第 2 条），没有「走向岩台坐下」的 1.5 秒预演与取消窗。

**精确算法**：
- 无算法。原来的取消窗常量 FocusConstants.sitDownCancelWindow（1.5 s）与手势仲裁 GestureArbiter 随单击 / 双击场景一起删了（例外 E2）。
- 渲染约束：坐姿画在坡线上的当前位置 u（PlaceholderLayout.figureFrame 让脚底踩在 u 点）。所以岩台要么跟着 u 移动，要么另定固定位置并改坐姿的落点，需要美术和渲染一起定。

**代码位置**：`Sources/SceneRendering/PlaceholderLayout.swift:65`

**规格与代码不一致**：规格有，代码没有。占位渲染器和 systemMedium 都不画岩台；读段倒计时也不在岩台旁，而在坡线下方。

#### 走动节奏表（读段和走动段的时长）

**画面上**：不直接画。它决定读段倒计时和走动段的长度、「起身走走」通知的时刻、组件条目的时刻。

**代表什么**：今天身体阻力越大（坡越陡），坐得越短，起身走得越久。规格说这是动作 D「别上强度」在专注里的承载方式，但代码里它只跟今晨状态档走，和 D 是否触发无关。

**白话算法**：平地坐 50 分钟走 5 分钟，缓坡 40 / 5，上坡 30 / 10，陡坡 25 / 10。你在设置里改过就用你的。开着个人实验时，每一轮按实验安排取：还在随机的那一项，在两个水平里随机抽一个；已经有结论的那一项，固定用赢家。Since 25 December 2026 (Experiment 1.3.0) the first stretch of a session is outside this: it always has the day's own length, the one the focus button named when it was pressed.

**精确算法**：
- Rhythm.standard(tier)：Go 50/5、Steady 40/5、Care 30/10、Recover 25/10（分钟，读/走）。两端是锚点，中间两档插值，置信低。
- tier = 今晨显示档。只在此刻的结算事实已打分、非临时、非 TRAVEL 时取，否则为 nil，按 Steady。
- 跳过随机化的情形，按优先顺序：实验关闭 → 运动会话 → 今晨急性候选 → 快捷指令显式给了节奏 → 本档有用户覆盖。跳过时整场用 显式节奏 ?? 用户覆盖 ?? 个人默认。个人默认 = 表值，已定案的因子换成赢家（走动：高 10、低 5；间隔：高 25、低 50）。
- 不跳过时预排 6 对，每对里每个因子按自己的模式取值：
  - 随机中 → 独立抽，p = 0.5。读段 50（低）/ 25（高），走动 5（低）/ 10（高）。
  - 固定高或固定低 → 赢家。
  - 回表 → 表值。
  - The first pair's reading length is not drawn (Experiment 1.3.0): the day's own, with `pInterval` nil in its unit. Its walk is drawn as the others.

  第 7 对起复用第 6 对。
- 设置页覆盖的范围：读段 10–90 分钟，走动 1–30 分钟。
- 预排：读 → 走交替，直到 3 h 兜底，末段截断。

**更新节奏**：会话开始时一次定好整场。

**缺数据**：档缺失（未打分、临时、TRAVEL、haze 为全、陈旧、待打分）→ 按 Steady 的表值，再叠加已定案因子的赢家。

**代码位置**：`Sources/FocusSession/Rhythm.swift:20`；`Sources/FocusSession/FocusConstants.swift:13`；`Sources/FocusSession/FocusSessionMachine.swift:43`；`Sources/AppCore/FocusSessionService.swift:103`、`:509`；`Sources/Experiment/ExperimentPlanner.swift:18`、`:85`；`Sources/Experiment/ExperimentConstants.swift:19`；`Sources/Experiment/PersonalRhythm.swift:15`；`Sources/Experiment/ExperimentContext.swift:77`；`Sources/AppCore/AppCoreConstants+Screen.swift:51`

#### 读段倒计时细线（规格称「翻页进度」）

**画面上**：
- 坡线下方一条系统线性进度条，读段倒计时，线在缩短。
- 起点在小人当前位置，沿坡向前；最短 0.9 × 小人高，离坡线 0.16 × 小人高；超出坡顶时整段往回挪。
- systemSmall、systemMedium、accessoryRectangular、app 屏都画，accessoryCircular 不画。
- app 首页另有会话条目（D-UI-10 第 23 条）：读段画一页横线随时间写满，下面一行三档词，不出数字（A2）；结束在页脚的「End focus」（A1）。Live Activity 是线性条，灵动岛紧凑态是圆环。
- 所有地方都不显示数字。

**代表什么**：这一段读书还剩多少，只用形状表示。

**白话算法**：一根会慢慢变短的线，走完了就该起身走走。

**精确算法**：
- SceneFocusTimer.current(in:at:)：取快照会话时刻表里此刻所在的段。读段 → kind = reading，interval = [段起点, 段终点]，countsDown = true。
- 交给 ProgressView(timerInterval:countsDown:)，由系统按时钟推进，不需要 app 醒来，也不耗 reload。标签和当前值置空。
- 旁白：
  - 场景里的细线 accessibilityHidden，整张画的旁白不读进度。
  - app 会话条目的计时形状不读，读印出来的三档词。只有 Live Activity 的计时条读「读段进度」。
  - 计划 R-P6-4 要求的三档定性词（ProgressBucket / QualitativeProgressValue：刚开始、过半、快结束）已接到 app 的会话条目（印在画面上）与首跑的回填细线；场景细线与 Live Activity 还没接，系统可能仍读出自带的百分比（推断）。

**更新节奏**：秒级连续，由系统驱动。

**缺数据**：不在读段 → 场景不画细线。运动会话：场景细线和 Live Activity 都不给计时；app 会话条目画一条没有终点的小径。

**代码位置**：`Sources/SceneRendering/SceneFocusTimer.swift:37`；`Sources/SceneRendering/PlaceholderTimerTrack.swift:9`；`Sources/SceneRendering/PlaceholderLayout.swift:107`；`Sources/SceneRendering/PlaceholderSceneView.swift:17`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:129`；`App/Focus/SessionEntry.swift`、`App/Focus/SessionTimers.swift`；`Sources/AppCore/SessionProgress.swift:46`；`Widget/LiveActivity/FocusTimerBar.swift:12`；`Sources/AppPresentation/Common/ProgressBucket.swift:5`；`App/Notebook/QualitativeProgressValue.swift`

**规格与代码不一致**：
1. 规格要岩台旁的自定义「翻页」样式，代码改用系统线性样式，放在坡线下。原因是 iOS 26.2 模拟器实测时，timerInterval 驱动的进度交给自定义样式后不随时间走（实机清单第 14 项）。规格 10.6 也写了「不动则退回系统样式」。
2. R-P6-4 的进度定性旁白在场景细线与 Live Activity 上还没接线（app 已接）。

#### 走动段计时与位移

**画面上**：
- 坡线下同一条计时细线改为正计时（线在变长），长度覆盖小人这一段要走的路（从 travel.from 到 travel.to，最短 0.9 × 小人高）。
- app 满屏里小人每秒沿坡前移一次；开着「减弱动态效果」时，随每分钟一帧的时间线按分钟跳。
- 组件里小人不动，走动段结束的那条时间线条目一次跳到新位置。之后按真实步数刷新位置，可能比预期略前或略后。

**代表什么**：起身走几分钟，小人往坡上走一小段。这是动作 A「走 N 分钟」的分期投放。

**白话算法**：走动那几分钟，按每分钟 80 步的假设让小人往前走；走完再按你真实走的步数校正。

**精确算法**：
- Δu_walk = (ML_steps(steps₀ + 80 × 走动分钟) − ML_steps(steps₀)) / (ML_max − ML_min)。阶梯 = 结算里本人的微生命阶梯；还没结算时用 35 岁男的参照阶梯。
- steps₀ = 此刻实测步数 + 之前尚未走完的各走动段的预期步数。已经走完的段已在实测里，不重复加。
- 时间线内 u(t) = base.u + Σ（各走动段落在 [快照生成时刻, t] 内的已过比例 × Δu），钳到 [0, 1]。
- 小人是线稿时（佩戴不足、校准中等）不累积。
- 走动段结束时没有专门的 reload，按真实步数的校正要等下一次写快照。
- 会话内 A 的采纳信号：段内步数 ≥ 80 × 段长（分钟）。

**更新节奏**：app 满屏每秒；组件只在段端点。

**缺数据**：阶梯退化（max ≤ min）→ Δu = 0；小人是线稿 → 不动；库里还没有快照 → 线稿停在起点。

**代码位置**：`Sources/FocusSession/FocusSessionMachine.swift:141`；`Sources/FocusSession/FocusConstants.swift:40`；`Sources/AppCore/SceneService.swift:589`；`Sources/SceneEngine/SceneTimelineBuilder.swift:96`；`Sources/SceneRendering/SceneFocusTimer.swift:37`；`Sources/SceneRendering/PlaceholderFigureLayer.swift:15`；`Sources/AppCore/SceneInputsBuilder.swift:144`

**规格与代码不一致**：规格写「走动段内小人沿路径前进，位移由系统计时进度驱动」「走完 reload」。组件里只有细线在长，小人只在段末跳到新位置（WidgetKit 里小人不能连续动）；只有 app 满屏连续移动。走完也没有专门的 reload。

#### Live Activity / 灵动岛（含「几点转雨」）

> 2026-10-10 Field Notebook 第 6a 步按 D-UI-9 重画（样稿 focus-and-feeling p9、p10）：下面的「画面上」「缺数据」与代码位置是重画后的。

**画面上**：
- **锁屏**：笔记本的一条——纸色底（`activityBackgroundTint`，随系统外观取浅、深两档的纸）、15 pt 方格、杏色双页边线。
  - 页边栏：此刻姿势的小人 44×56，墨色，只有姿势（生成器出的记号 `figure-pose-read / walk / run / stand`：坐在石头上读书、走、戴头巾跑、站着等评分；画师的人设出来后只换资产）。没有坡、体型与精神头。
  - 第一行左边：小型大写的标签——专注中、起身走走、在运动、专注结束。英文为 Focusing、Walk break、Exercising、Focus ended（读段到 2026-12-25 为止叫「在读书」/ Reading，D-UI-25）。
  - 第一行右边：下一次天色转变，笔记本的天气记号（晴、多云、雨，墨色，不是多色符号）+ 次一档墨的词 + Reddit Mono 的钟点，如「15:30 转雨」。英文为「Rain at 3:30 PM」「Clearing at」「Clouds at」，词在钟点前。
  - 标签下那一句，此刻该做什么，无数字：专注到这一页写满、站起来走一走、你停下它就自己结束（与 app 首页会话条目的那一句同字，`WidgetCopyTests` 对着目录钉住）。收尾时是结束句（小一号，最多两行）；没有结束句而在等自评时是那一问「这一场过得怎么样？」（读屏藏掉这一句，只在评分的脸那一组上读一次）；都没有就只有标签。
  - 最下面：一条系统进度条，读段、走动段一律正计时、随时间填满（`countsDown: false`，不出数字，A2）；运动会话没有。读书会话的走动段在进度条下另放五张分段自评的脸（`RateSegmentIntent`）；收尾等自评时换成五张评分的脸（`RateFocusIntent`）。两组都是 `RatingFigureStrip` 的紧凑排法（脸 34×44、格高 56，词只给读屏），一次性控件，收尾后不出「已记下」（D-UI-10 第 16 条）。
  - 字号封顶 xLarge：锁屏那一条的高度由系统封顶 160 pt，超出从底下截掉，而底下是评分的脸。
- **灵动岛展开态**：与锁屏同样四部分——左上姿势小人（40×51）、中间标签与那一句、右上竖排的天色、底下进度条或评分的脸（`.island` 排法，脸 30×39、格高 44）。岛永远是黑底，墨按深色外观取（粉笔色）。底下放评分的脸时不写标签那一行。字号同样封顶 xLarge。
- **紧凑态**：左边永远是姿势小人。右边：读段和走动段是系统计时圆环（正计时）；没有计时器时（运动会话）换成下一次天色转变的天气记号，没有转换就空着；收尾时是笔记本的勾。
- **最小态**：姿势小人。
- 点任何地方都进 app 屏。会话结束后不显示天气。

**代表什么**：专注进行到哪一段；接下来 3 小时内精神「天气」会不会变、几点变；收尾时这一场有多长，并让你给自己打分。这是唯一带时刻的天气表达。钟点不算度量数字。

**白话算法**：专注一开始，就把「这一段」和「下一段」交给系统，到点系统自己换画面。顺带写上接下来三小时内天气什么时候会变，显示最近的那一个。

**精确算法**：
- **内容状态**：current 段、next 段、staleDate = current 段终点、posture、isEnded、costSentence、awaitingRating、upcomingWeather。
- **isStale**：视图在 isStale 时自己改画 next 段的姿态和进度（读段过期 → 走动，走动过期 → 下一个读段），不需要 app 醒来。它只往后看一段，再往后要等 app 更新内容。
- 运动会话是单段，到 4 h，没有计时。
- **收尾**：posture = standing，awaitingRating = 尚未自评。先 update 一次不带句子的内容；结束句算出后，带上句子执行 end；结束 + 15 分钟后撤下。
- **upcomingWeather**：
  - FocusSessionService.upcomingWeather(at:) 读最新场景快照。读不到或 emptySky 时为空；否则取 weatherTimeline 里 now < at ≤ now + 3 h 的转换（forecastWindow 固定，不校准）。
  - 这份列表随 LiveActivityContent 下发，时机有：会话开始、结束、checkTimeout（前台、后台、每次场景刷新之后各跑一次）、运动会话自动收尾。内容相同就不更新。
  - 自评时会话已经结束，Activity 已收尾，不再更新。
  - FocusActivityPresentation 按 at 升序取第一条。Since 29 October 2026 it takes only a change after the moment it is drawn for: the widget process's clock when the system renders the activity, and no earlier than `staleDate` when the content is stale.
  - The system redraws an activity only when its content changes or goes stale. An exercise session's content (one segment, no change until it ends) therefore goes stale at the first change ahead (`FocusSessionService.redrawingAtWeatherChange`) instead of at its timeout; reading and walking content keeps `staleDate` at the segment's end.
  - 紧凑态天气符号的无障碍标签是 SceneVocabulary.weatherWord（例如「下雨」），不带时刻。

**更新节奏**：开始时呈现。每次场景刷新顺带的兜底检查会刷新一次内容（按 == 去重）。收尾一次。

**缺数据**：快照读不到或天空空白 → 不显示天气；3 小时内没有转换 → 不显示；结束句还没算出，或不到一分钟 → 标签「专注结束」，等自评时下面是那一问，不等就只有标签。

**代码位置**：`Widget/LiveActivity/FocusLiveActivity.swift:20`、`:31`；`Widget/LiveActivity/FocusActivityLockScreenView.swift:12`、`:38`；`Widget/LiveActivity/FocusActivityDetail.swift:10`；`Widget/LiveActivity/FocusIslandRegions.swift:32`；`Widget/LiveActivity/FocusPoseMark.swift:9`；`Widget/LiveActivity/FocusCompactTrailing.swift:8`；`Widget/LiveActivity/UpcomingWeatherLabel.swift:11`；`Shared/Notebook/RatingFigureStrip.swift:21`；`Sources/WidgetCore/FocusActivityPresentation.swift:49`、`:91`、`:116`、`:133`；`Sources/WidgetCore/FocusActivityWeather.swift:17`、`:26`；`Sources/WidgetCore/WidgetCopy.swift:40`；`Sources/FocusSession/LiveActivityContentBuilder.swift:9`；`Sources/FocusSession/UpcomingWeather.swift:6`；`Sources/FocusSession/FocusConstants.swift:35`；`Sources/AppCore/FocusSessionService.swift:204`、`:397`、`:457`；`Sources/SceneEngine/SceneConstants+Forecast.swift:115`

**规格与代码不一致**：
1. 规格 10.6 家族表的 Live Activity 一行只写「姿态快照 + 会话进度」，没提天气。这个元素来自阶段 3 计划附录 B 第 5 条，规格里没有画面说明。
2. (Resolved 29 October 2026: the presentation drops changes at or before the moment drawn for. A reading or walking card can still show a passed change until its next redraw, the segment's end or the app's next update.)
3. 紧凑态天气符号的旁白只读「下雨」，不带时刻。读屏用户会把未来的转换听成此刻的天气。
4. 规格「锁屏与灵动岛显示同一姿态快照」与代码一致；但快照里的小人不带体型和精神头两轴（内容状态里没有），规格没提。

### 文字与外框

#### 锁屏一行 accessoryInline（坡度词、天气符号、「坡还没定」）

**画面上**：锁屏日期旁的一行，用 Label(text, systemImage:) 画。
- 天气 SF Symbol（晴 sun.max.fill / 多云 cloud.sun.fill / 雨 cloud.rain.fill）+ 坡度词「下坡 / 平地 / 上坡 / 很陡的坡」。英文为 Downhill / Flat / Uphill / Very steep (since 2 December 2026, D-UI-24; until then 平地 / 缓坡 / 上坡 / 陡坡, Flat / Gentle slope / Uphill / Steep)。
- 坡面虚线时，坡度词换成「坡还没定」（Hill not set yet；2026-12-25 前英文写 Slope not set yet）。
- 天空空白时不给天气符号。没有睡眠记录时两者同时成立，只剩「坡还没定」四个字。
- 组件占位时整行只有占位句，没有符号：「打开 Longroad」（没有场景、快照过期、库打不开），或「打开 Longroad 完成更新」（需要更新 app）。
- 不画场景，没有小人，没有字幕。

**代表什么**：用一行字说今天的坡和此刻的精神天气。一行字里画不出虚线，所以直说「坡还没定」，防止「缓坡」冒充今天的判断。

**白话算法**：把今天的坡度档换成一个词，天气换成一个图标；今天还没有判断，就说「坡还没定」。

**精确算法**：
- SceneWidgetInline：
  - 有占位 → symbol = nil，text = 占位句。needsAppUpdate → WidgetCopy.openToUpdate「打开 Longroad 完成更新」；noScene、stale、unavailable → openApp「打开 Longroad」。
  - 否则 text = sketch 含 dashedGround ?「坡还没定」: slopeWord(slopeTier)。
  - symbol = sketch 含 emptySky ? nil : SceneSymbols.weather(weather)。
- slopeWord (since 2 December 2026)：go 下坡 Downhill，steady 平地 Flat，care 上坡 Uphill，recover 很陡的坡 Very steep。

**更新节奏**：随组件时间线条目。坡度当天不变，天气符号按预先算好的转换时刻换。

**缺数据**：坡面虚线 →「坡还没定」；天空空白 → 不给天气符号；组件占位 → 只有占位句。

**代码位置**：`Widget/Views/AccessoryInlineView.swift:8`、`:9`；`Sources/WidgetCore/SceneWidgetInline.swift:18`、`:19`、`:25`、`:28`；`Sources/WidgetCore/SceneWidgetPlaceholder.swift:20`；`Sources/WidgetCore/WidgetCopy.swift:35`、`:36`；`Sources/SceneRendering/SceneVocabulary.swift:71`；`Sources/SceneRendering/SceneSymbols.swift:7`、`:9`；`Sources/SceneRendering/SceneCanvas.swift:5`

**规格与代码不一致**：规格 10.6（第 929 行）只写了「天气 SF Symbol + 坡度词」，只列四个坡度词，没有「坡还没定」。代码按「绝不用旧值冒充今日值」补了这个词，不冲突。

#### 年龄行（点小人 3 秒）

**画面上**：
- 点一下小人，出现 3 秒的一行字：「身体年龄 −3 岁」（英文「Body age −3 yrs」），或者「还在了解你的身体年龄」（Learning your body age）。
  - 负号是 U+2212，零差写作「±0」。Until 25 December 2026 the line was 「比实际 −3 岁 (35–39)」 (Your age −3 yrs (35–39)) and 「校准中」 (Calibrating); the first is still the stored form.
- app 屏：没有了（A4，2026-10-09）。身体年龄在首页的读数条目里、Notebook 的卡片上与「身体年龄」详情页，都直接显示。
- 组件 systemSmall、systemMedium、StandBy：小人身上叠一块透明的 Button(intent:)。点后年龄行占掉底部字幕那一行，字体 caption2 粗体，单行，放不下时最多缩到 0.7 倍，不截断。
- 锁屏 accessory 家族没有年龄行（整块深链）。
- 加 .privacySensitive()。
- 读屏：组件按钮有标签和提示（`WidgetCopy.figure`、`showAgeLineHint`）。app 里原来的「显示年龄」动作与无障碍公告（`AgeLineSpeech`）随点小人删了（第 6 步）。
- 这是画上唯一出现年龄数字的地方（app 的读数区在画面之外）。

**代表什么**：精确的身体年龄差：比实际年龄年轻或老几岁。

**白话算法**：这个数是每周更新一次的「差几岁」，有防抖，不会因为小波动来回跳。存储形的括号里是把各种不确定性算进去之后的年龄范围，还会按今早的状态（HRV、睡眠心率偏离平常的程度）往一个方向稍微放宽；it is stored and exported, not shown。还在校准期时只显示「还在了解你的身体年龄」。

**精确算法**：
- N = 本周周更的 displayedDelta（防抖后的整数）。actualAge = floor(档案年龄)。
- lower = actualAge + interval.lower，upper = actualAge + interval.upper。interval 是周更的 Δ 区间。
- 当日状态项 years = 0.25 × g × clamp(HRV 项 + RHR 项, ±1.5)：
  - HRV 项 = −2.5 × clamp(d_lnRMSSD, ±0.5)。
  - RHR 项 = 0.11 × d_RHR × √(1 − ρ²)。ρ 默认 0.5；最近 90 份输出里有 ≥ 42 对时，用个体的 |r|，夹在 [0, 0.9]。
  - g = P/(P + 0.15²)，P = (lnRMSSD 水平的 90% 可信区间半宽 / 1.645)²。
  - 所以 |years| ≤ 0.375。years > 0 时加到 upper，否则加到 lower，是单侧放宽。
- 两端按 half away from zero 取整。如果显示点 actualAge + N 被挤到括号外，就把那一端拉到显示点。
- 结算表存冻结的中文存储形，显示时解析回结构，按 app 语言渲染（AgeLine.display）。
- 显示 3 s：
  - app 屏没有点小人出的年龄行了（A4，例外 E2）：身体年龄在首页的读数条目里，直接显示（`App/Home/HomeEntries.swift`）。
  - 组件：ShowAgeLineIntent 在 widget 进程执行，只在 App Group 写「显示到 now + 3 s」的标志。WidgetKit 随后自动要一次时间线，展开器放两条条目：现在显示、3 秒后收回。不唤醒 app，不计 reload 预算。
- 手势：只剩组件上点小人出年龄行（ShowAgeLineIntent）；app 屏的单击 / 双击小人与场景都删了（A1、A4，Field Notebook）。
- 呈现类别不进年龄行：|显示 Δ| ≤ 4 持平、≤ −5 更年轻、≥ +5 偏老，只进报告与导出（DailyReport 的 BodyAgeSummary.presentation；no screen shows it since 25 December 2026）。

**更新节奏**：文字在每次结算时重写（每天 1–3 次）。N 和周区间只在周更时变，状态项每天变，所以括号端点可能逐日差 ±1。档案年龄过生日时，括号整体平移。点击后显示 3 s。

**缺数据**：
- 校准中 → 显示「还在了解你的身体年龄」，可以点。
- 还没有任何结算 → 空串，点小人没反应，组件也不叠按钮。
- 设置里「显示身体年龄」（Show body age）关掉（`hidesAgeLine`；以前的「关闭身体年龄」`bodyAgeOptOut` 也算关）→ 不显示：组件不写标志，展开时把文案从参数里拿掉（于是不叠点击区）；app 里没有身体年龄的条目、卡片与详情页。`bodyAgeOptOut` 为真时，结算里的年龄行直接置空。
- 存储形解析不了 → 原样显示。
- 状态项为 0、括号只按周区间的情况：TRAVEL；未打分；引擎输出或特征行缺失（.unavailable）；带 EXOGENOUS、TRAINING、TRANSIENT_IMMUNE 标签；行不满足 isDetectorEligible；当日没有 lnRMSSD 输出。
- 结算陈旧或待打分时，年龄行仍取最近一份结算的文字。

**代码位置**：`Sources/AgeEngine/AgeLineFormatter.swift:17`；`Sources/AgeEngine/AgeLine.swift:17`、`:74`、`:84`；`Sources/AgeEngine/AgeLineText.swift:11`、`:13`；`Sources/AgeEngine/StatusItem.swift:69`、`:102`；`Sources/AgeEngine/AgeParameters+Status.swift:17`、`:66`；`Sources/Ingestion/AgeService.swift:158`；`Sources/AppCore/SceneInputsBuilder.swift:49`、`:95`；`Sources/SceneEngine/SceneComposer.swift:94`；`Sources/SceneEngine/SceneConstants+Scene.swift:96`；`Sources/AppCore/AppPreferences.swift:53`；`App/Home/HomeEntries.swift`；`Widget/Intents/ShowAgeLineIntent.swift:16`、`:20`；`Widget/Views/HomeSceneView.swift:22`；`Widget/Views/SceneCaptionView.swift:14`；`Sources/WidgetCore/AgeLineFlag.swift:13`；`Sources/WidgetCore/AgeLinePreference.swift:19`；`Sources/WidgetCore/SceneWidgetPlanner.swift:32`、`:45`；`Sources/WidgetCore/SceneWidgetEntry.swift:96`、`:103`；`Sources/WidgetCore/SceneWidgetCaption.swift:19`；`Sources/SceneEngine/SceneTimelineBuilder.swift:117`；`Sources/AgeEngine/BodyAgePresentation.swift:12`；`Sources/AppCore/InsightsInputsBuilder.swift:21`

**规格与代码不一致**：
1. SceneService.showAgeLine(until:)（写快照并 reload(.ageLine)）在生产代码里没有调用方，只有 SceneServiceTests 调用它。app 用本地计时，组件用 AgeLineFlag；这条路径是计划原稿的，ShowAgeLineIntent 的注释已说明弃用。不影响画面，属于死代码。
2. 口径说明，不算偏离：规格 6.5 原文是状态项「只影响区间与方向提示」，代码的落实方式是按方向单侧放宽年龄行括号，不进不透明度用的半宽。另外，规格 6.5 的 HRV 项写了「z = d_t / 0.15」，代码不用 z，直接把 d_t 裁到 ±0.5 ln 再乘 2.5；上限 ±1.25 与规格一致。

#### 字幕行（总则）

**画面上**：
- 场景底部一行字，多数日子是空的。
- 组件：纸色胶囊，caption2 粗体，1 行，最小缩放 0.7，privacySensitive。它和年龄行、占位句共用这个位置，优先级为 年龄行 > 占位句 > 字幕。超长时按字素截断，末位换成「…」。
- While a focus session runs the widgets show the session's line in the subtitle's place (25 December 2026, D-UI-25): "Focus until 10:22 AM",
  "Walk until 10:32 AM", without a known end "Focusing", in a workout "Exercising" (`WidgetFacts.line(_:calendar:language:)`).
- app 屏：底部叠层行（subheadline、次要色、privacySensitive），会被其它提示抢位（见「app 屏叠层行」）。

**代表什么**：内容只能是三类：第 8 节的日动作（A / B / C / D / E 巩固句）、第 9.2 节的中性观察句（第一版没有）、系统状态句。急性层的任何状态都不写字幕行。

**白话算法**：每天早上结算后，如果有一件今天值得做的小事，或一条系统提示，就出现一行字；大多数日子空着。

**精确算法**：
- 写快照时：base.subtitle = 系统状态句 ?? 此刻的动作行 ?? ""。
- eveningSubtitle（当地钟面 20:00 起）：有系统状态句时为 nil（沿用基准）；否则取动作的晚间行。B、C 用晚窗文本；A、D、E 为 ""，即 20:00 清空；晚窗不属于今晚的也给 ""。
- 动作行 = 最新结算周期里最后一条有效决定在此刻的文字：此刻落在它的早窗或晚窗内时才有，按显示语言渲染。A 的「投放完成」也只在写快照时判断。
- 长度上限（CopyBudget）：systemSmall 中文 12 字、英文 22 字符，且在字幕字体下不宽于 12 个汉字；systemMedium 中文 20 字、英文 36 字符。文案测试保证代入极值参数也不超。
- 决定只在主 app 结算成功后、场景刷新之前做，每个周期一条。顺序：冷启动 → 急性 → 连续 2 天的冷却 → [t−13, t−1] 内已投放 ≥ 5 次的冷却 → 参数可得 → 优先级 D > A > B > C → 都没有就出 E。
- 措辞 = [t−60, t−1] 内该动作最近一次投放的措辞序号 + 1，轮换使用。
- 粘性：同一周期第一条上得了屏的决定会粘住，修正结算和迟到的数据都不换它。
- 安全降级：重算时急性激活、而第一条是 A / B / C → 追加一条替代（换成 D 或空行）。
- 决定时字幕被系统状态句占着（按结算的 isProvisional 或需重连判断），这条不算投放，由下一次上得了屏的结算重算替代。

**更新节奏**：决定每天 1–3 次，随结算。显示随快照写入和组件时间线（20:00 条目；快照有效到生成后第一个 04:00）。

**缺数据**：读库失败，或最新结算周期还没有决定 → 沿用基准（一般为空）。快照过了有效期 → 组件换成「打开 Longroad」占位。

**代码位置**：`Sources/AppCore/SubtitleComposer.swift:18`；`Sources/AppCore/SceneService.swift:506`、`:519`、`:536`；`Sources/SceneEngine/SceneTimelineBuilder.swift:53`；`Sources/AppCore/ActionLineReader.swift:34`；`Sources/ActionEngine/ActionSubtitle.swift:23`；`Sources/ActionEngine/ActionSelector.swift:21`、`:93`；`Sources/AppCore/ActionService.swift:304`、`:316`；`Sources/WidgetCore/SceneWidgetEntry.swift:103`；`Sources/WidgetCore/SceneWidgetCaption.swift:27`；`Widget/Views/SceneCaptionView.swift:13`；`Sources/VitalsCore/CopyBudget.swift:19`；`Sources/ActionEngine/ActionConstants+Cooldown.swift:11`；`App/Screens/SceneScreenModel.swift:138`

**规格与代码不一致**：app 屏读的是快照的 base.subtitle，不经时间线展开。20:00 的晚间切换（B、C 换晚间句，A、D、E 清空）要等下一张快照写入，才在 app 里生效；组件则按条目准点切换。

#### 字幕·动作 A「今天走 N 分钟」

**画面上**：「今天走 {N} 分钟」或「出门走 {N} 分钟」（英文「Walk {N} min today」「Take a {N}-min walk」；2026-12-25 起，D-UI-25）。N 是动作参数，不算度量。主要载体是读书专注的走动段；没有会话的日子写在字幕行。

**代表什么**：最近走得少了，今天补一段。

**白话算法**：满足任一条，就建议今天走一段：
- 最近步数在往下掉。
- 昨天和上一个计数日的生活方式「折算年龄」都偏高。
- 这一周的生活分数比你两个月的常态低一截。

时长按你平时的步数离目标差多少来算。

**精确算法**：
- **来源**（任一成立）：
  - stepsDrift：[t−6, t] 内行为层报过步数下降。
  - behaviorAge：今天和上一个计数日的表岁当量 Y 都 ≥ θ₂。Y = 步数当量（读活动步数）+ 短睡当量。上一个计数日往前 ≤ 14 天内找，遇到不达标的计数日就断开。θ₂ 规格初值 1.5 岁；首个打分日 + 60 天之后，按「每 30 天 ≤ 1 次」一次性校准，网格 {1.5, 2, 2.5, 3, 3.5}。
  - microlifeDip：最近 7 个计数日的微生命均值 < [t−59, t] 的中位数 − m₃。7 个计数日在 [t−13, t] 内找，要 ≥ 5 个；中位数要 ≥ 28 个。m₃ 规格初值 1.0，网格 {1, 1.25, 1.5, 2}。
  - 计数日排除 TRAVEL、TRAINING、EXOGENOUS、TRANSIENT_IMMUNE。
- **N**：
  - 累计打分夜 < 90，或典型步数样本不足 → 25。
  - 否则 gap = 目标 − [t−27, t] 非 TRAVEL 日的昨日步数中位数（≥ 14 天）。目标：< 60 岁 8,000，≥ 60 岁 6,000。
  - N = clamp(⌈gap / 100 / 5⌉ × 5, 15, 45)。gap ≤ 0 → 15。
- **开放**：首个打分日起第 42 天。急性激活日不出。
- **时窗**：决定在 12:00 前 → [决定, 20:00)。12:00 后才决定的没有字幕窗，不算投放。
- **投放完成**：当地日读书会话里已开始的走动段，截至此刻的累计分钟 ≥ N → 字幕清空。按计划时刻表计时，不看是否真走。这个判断只在写快照时做。

**更新节奏**：早上结算后决定；投放进度随快照刷新。

**缺数据**：参数取不到时用 25；没有会话的日子进度为 0。

**代码位置**：`Sources/ActionEngine/ActionConstants+Copy.swift:17`；`Sources/ActionEngine/ActionParameterCalculator.swift:19`；`Sources/ActionEngine/ActionConstants+Triggers.swift:16`、`:28`、`:58`；`Sources/ActionEngine/TriggerEvaluator+Derived.swift:34`；`Sources/ActionEngine/ActionConstants+Calibration.swift:26`；`Sources/ActionEngine/ActionSubtitle.swift:60`；`Sources/ActionEngine/WalkProgress.swift:12`、`:24`；`Sources/ActionEngine/ActionConstants+ColdStart.swift:10`

**规格与代码不一致**：WalkProgress.fraction（min(1, 已走 / N)，注释写「给 UI 画形状用」）已经实现，但没有任何视图调用它。A 的完成进度目前不上屏，只是字幕到点消失。

#### 字幕·动作 B「今晚 X 前躺下」

**画面上**：「今晚 {X} 前躺下」或「{X} 前上床」（英文「In bed by {X}」「Get to bed by {X}」）。中文 X 用 24 小时制，如「23:00」；英文如「11 PM」「10:30 PM」。

**代表什么**：昨晚睡得比平时晚很多，今晚回到你自己的规律时间。

**白话算法**：昨晚入睡比你两个月来的平常时间晚了一小时以上，就给一个今晚上床的钟点。钟点按你平时的睡眠中点和睡眠时长推出来。

**精确算法**：
- lateOnset：昨夜入睡比 [t−60, t−1] 入睡钟点的环形中位数晚 > 60 分钟。只认晚于；窗内有入睡的夜要 ≥ 14。
- X = 最近的 30 分钟格，取值为（[t−59, t] 睡眠中点的环形中位数 − 中位 TST / 2 + 30 分钟）。恰在两格正中时取早的那格。窗内主睡眠 < 14 夜，或有 TST 的夜 < 14 → 参数不可得，B 不出。
- TRAVEL：按每夜的当地钟点计算，自然落在目的地的钟点上。
- 开放：第 42 天。急性日不出。优先级排在 D、A 之后。
- 时窗：
  - 早窗：决定在 12:00 前，为 [决定, 20:00)。
  - 晚窗：[max(20:00, 决定), 次日 04:00)，不受 12:00 门限制。
  - 组件的 20:00 条目换成晚间行。

**更新节奏**：结算后决定；20:00 再渲染一次；次日 04:00 清空。

**缺数据**：历史不足 14 夜 → 不出。

**代码位置**：`Sources/ActionEngine/ActionConstants+Copy.swift:22`；`Sources/ActionEngine/ActionParameterCalculator.swift:34`；`Sources/ActionEngine/ActionConstants+Triggers.swift:63`；`Sources/ActionEngine/TriggerEvaluator.swift:123`；`Sources/ActionEngine/ActionSubtitle.swift:40`；`Sources/ActionEngine/ActionConstants+Subtitle.swift:16`；`Sources/ActionEngine/ActionLibrary.swift:29`

#### 字幕·动作 C「今晚提前 M 分钟上床」

**画面上**：「今晚提前 {M} 分钟上床」或「今晚早 {M} 分钟躺下」（英文「To bed {M} min earlier」「In bed {M} min sooner」）。actions-v1 的旧决定仍渲染为「今晚多睡 M 分钟」或「今晚补 M 分钟觉」。

**代表什么**：昨晚欠了觉，今晚早点上床补回来，不靠晚起。

**白话算法**：昨晚睡得比你需要的少半小时以上，就建议今晚提前上床。提前多少按欠的觉算，在 30 到 90 分钟之间。

**精确算法**：
- sleepDebt：sleep_needed − 昨夜 TST ≥ 30 分钟。TRAVEL 夜不出。
- sleep_needed：WHOOP 用它给的 sleep_needed。只戴 Apple Watch 时，取近 28 夜（不含当夜）TST 的中位数；窗内有 TST 的夜 < 14 时不评估。
- M = clamp(四舍五入到 10 分钟(sleep_needed − TST), 30, 90)。
- 另算一个钟点 = [t−59, t] 入睡的环形中位数 − M（不足 14 夜时为 nil）。它只用于采纳判定，不上屏。
- 优先级最低：同一天 B 也成立时出 B。
- 时窗同 B：早窗 + 20:00 到次日 04:00 的晚窗。

**更新节奏**：同 B。

**缺数据**：sleep_needed 或 TST 缺失 → 不评估。

**代码位置**：`Sources/ActionEngine/ActionConstants+Copy.swift:28`；`Sources/ActionEngine/ActionParameterCalculator.swift:50`、`:60`；`Sources/ActionEngine/ActionConstants+Triggers.swift:74`；`Sources/ActionEngine/TriggerEvaluator.swift:63`；`Sources/Ingestion/PersonalSleepNeed.swift:8`；`Sources/ActionEngine/ActionConstants+Priority.swift:13`

#### 字幕·动作 D「今天轻松点」

**画面上**：「今天轻松点」或「今天别太累」（英文「Take it easy today」「Keep it light today」；2026-12-25 起，D-UI-25，此前是「今天别上强度」「今天轻松点动」）。

**代表什么**：恢复还没跟上，或者连续两天负荷都很大，今天轻松些。

**白话算法**：满足任一条，就提醒今天别练强度：
- 心率变异性这几天掉出了你的正常范围。
- 昨晚单夜掉得很明显。
- 前两天的运动量都在你自己的前 10% 里。

**精确算法**：
- **来源**（任一成立）：
  - hrvBelowBand：引擎的 SWC 带判为「下方」。这是逐日带位置，不经滞回。
  - hrvDailyDrop：Kiviniemi 日级触发，且当夜 d_t(ln rMSSD) ≤ −0.23。
  - consecutiveHardDays：前两个白天的 strain 都 ≥ 个人 P90。P90 在 [t−59, t] 窗内算，要 ≥ 14 个样本；只戴 Apple Watch 时读白天活动能量。
- 急性激活本身不给 D。急性日只能出 D（它自己的来源成立时）或空行。
- **开放**：有 ln rMSSD 观测的夜 ≥ 19，与第 42 天无关。所以 D 可能在第 3–6 周就出现。
- 优先级最高。
- **冷却**：t−1 和 t−2 都投放过 D 时，今天不出（连续完全休息日 ≤ 2 天）；[t−13, t−1] 已投放 ≥ 5 次时不出。
- 只有早窗（决定在 12:00 前），20:00 清空。
- **载体**：ActionLibrary 把 D 的载体标为「坡度与节奏表」，但坡度和节奏表由今晨状态档决定，不读 D 的决定。所以 D 可以在平地（Go）日出现：画面坡是平的、节奏 50/5，只有字幕说「别上强度」；陡坡日也可能没有这行字。

**更新节奏**：结算后决定。

**缺数据**：没有引擎输出、带不可用、P90 样本不足 → 对应来源不可评估。

**代码位置**：`Sources/ActionEngine/ActionConstants+Copy.swift:38`；`Sources/ActionEngine/TriggerEvaluator.swift:26`、`:146`；`Sources/ActionEngine/ActionConstants+Triggers.swift:81`、`:91`；`Sources/ActionEngine/ActionConstants+ColdStart.swift:14`；`Sources/ActionEngine/ActionColdStart.swift:24`；`Sources/ActionEngine/ActionLibrary.swift:31`；`Sources/FocusSession/Rhythm.swift:20`

**规格与代码不一致**：规格载体表写「D：坡度与会话节奏表承载」，但这两者在代码里只跟状态档走，D 的触发不改变它们。画面上的「陡」和字幕上的「别上强度」是两个独立信号，可能不一致。

#### 字幕·动作 E（巩固句或空行）

**画面上**：好转的日子出一句巩固句，其余日子是空行（大多数日子如此）。

| 前一天的动作 | 巩固句 |
|---|---|
| C | 「昨晚睡够了，今天照旧」/「睡够了，照旧就好」 |
| A | 「昨天走够了，今天照旧」/「走得不错，照旧就好」 |
| B | 「昨晚睡得早，今天照旧」/「作息稳住了，照旧就好」 |
| D | 「缓过来了，今天照旧」/「歇好了，照常就行」 |

**代表什么**：昨天的建议你做到了，问题也消失了，今天照旧就好。空行表示今天没有要做的事。

**白话算法**：昨天给过的建议你照做了，今天那个问题也没了，就说一句「照旧」；否则什么也不写。

**精确算法**：
- 没有别的日动作可出时：如果昨天（t−1）投放了 X ∈ {A, B, C, D}、X 已判为采纳、今天 X 的全部来源都判得出且都不成立、今天不是急性日 → 出巩固句，按 (E, X) 分别轮换措辞。
- 否则是 E 空行。急性日恒为空行。
- A、B、C 在第 42 天前不开放；D 按 HRV 夜数开放。所以前 6 周是 E，外加可能出现的 D，以及 D 之后的巩固句。
- 只有早窗（决定在 12:00 前），20:00 清空。

**更新节奏**：结算后决定。

**缺数据**：今天 X 的来源判不出（不可评估）→ 不说巩固句。

**代码位置**：`Sources/ActionEngine/ActionConstants+Copy.swift:52`；`Sources/ActionEngine/ActionSelector.swift:140`、`:155`；`Sources/ActionEngine/ActionColdStart.swift:15`

#### 动作 W「本周补一次户外有氧」（不上字幕行）

**画面上**：场景和组件上都没有，只出现在星期日 20:00 的周通知里：「本周补一次户外有氧」或「这周出门快走或跑一次」（英文「Add one outdoor cardio session」「Get outside for a brisk walk or run」）。

**代表什么**：心肺能力长期在往下走（或很久没测到），这周安排一次够强度的户外有氧。

**白话算法**：长期看，你的最大摄氧量、步速变差，或走路心率变高、心率恢复变慢，或者四周没测到最大摄氧量，就在周日晚上的周报里建议一次。

**精确算法**：
- **来源**：
  - 长期层的变点：VO2 max、步速、步行平均心率走高、一分钟心率恢复走低。只认进了周报的通道，当前排除集为空。读送达前 28 天内的发现。
  - 或者 VO2 max 超过 28 天没有合格样本。
- **开放**：「无样本」来源从第 84 天起；长期层来源从第 182 天起（长期层启用）。
- **冷却**：上两周都发过，本周不发；[w−7, w−1] 已发 3 次，不发（只数实际送出的周报）。
- 措辞在 8 周内轮换。

**更新节奏**：每周一次（周日当地 20:00）。

**代码位置**：`Sources/ActionEngine/ActionConstants+Copy.swift:45`；`Sources/ActionEngine/ActionLibrary.swift:35`；`Sources/ActionEngine/ActionConstants+Weekly.swift:11`；`Sources/ActionEngine/ActionConstants+Triggers.swift:106`；`Sources/ActionEngine/ActionColdStart.swift:26`；`Sources/AppCore/AppCoreConstants+Notification.swift:111`、`:114`

#### 字幕·中性观察句（第一版不出现）

**画面上**：规格允许它出现在字幕行，但第一版没有任何产生方，永远不会出现。SubtitleKind.neutralObservation 只保留了类型。

**代表什么**：预留，一句不带建议的中性观察。

**白话算法**：第一版不产生。

**精确算法**：无。依据裁定 R-A3：B、C 照常写动作，W 走周报。

**代码位置**：`Sources/ActionEngine/SubtitleKind.swift:10`

#### 字幕·系统状态句

**画面上**：出现在字幕行，优先于任何动作：
- 「需要重新连接 WHOOP」（英文「Reconnect WHOOP」）。
- 「等待 WHOOP 打分」（英文「Awaiting WHOOP score」）。只戴 Apple Watch 的夜改说「等待昨晚的数据」（英文「Waiting on sleep data」）。
- 「今晚戴着表睡」 ("Wear your watch to bed", 25 December 2026): before the first settled night, from 14:00 on, unless this morning's sleep
  is on record. Until 14:00 the line says 「等待昨晚的数据」.

**代表什么**：今天的判断还没出来（数据未到、未打分或太旧），或者 WHOOP 断开了，需要重新授权。

**白话算法**：WHOOP 断了，先说「需要重新连接」；今天的数据还没打分，就说「等待打分」。

**精确算法**：
- needsReauth（WHOOP 令牌需要重新授权的标志行）优先于 isProvisional。
- isProvisional 成立的情形：
  - 结算为临时。没有报告时看结算；有报告时，看报告的 haze 原因里是否含「等待打分」。
  - 库里有比结算更新的周期，还没结算（今晨待打分）。
  - 最新结算距今 > 36 h（陈旧）。
  - 库里还没有任何结算。
- 结算周期号以 aw- 开头时，等待句换成「等待昨晚的数据」。
- 有系统状态句时，20:00 条目沿用它，不换成晚间动作。
- 动作服务判断当天的决定「上不了屏」时，只看结算的 isProvisional 和需重连两项，不看陈旧和待打分。

**更新节奏**：随快照写入。

**缺数据**：读不到重授权标志时，按没有处理。

**代码位置**：`Sources/AppCore/SubtitleComposer.swift:43`；`Sources/AppCore/AppCoreConstants.swift:73`；`Sources/AppCore/SceneInputsBuilder.swift:63`、`:103`、`:123`；`Sources/AppCore/SceneService.swift:506`；`Sources/AppCore/ActionService.swift:316`；`Sources/VitalsCore/AppleNightRecord.swift:68`

**规格与代码不一致**：还没有任何结算时，快照挂的周期号是「unsettled」，不以 aw- 开头，所以只戴 Apple Watch 的新用户也会看到「等待 WHOOP 打分」。progress.md 把它记为 T36 的已知缺口（「没有专门的第一晚文案」）。规格 10.6 要求只戴 Apple Watch 时不点名设备。

#### 「起身走走」通知与分段自评

**画面上**：走动段开始时的本地时间敏感通知。标题「起身走走」，正文「走 N 分钟」（N = 该走动段的整分钟数，至少 1；它是动作参数，不算度量）。被提示的走动段通知带五个后台自评动作：拖着腿 / 有点累 / 还行 / 挺好 / 精神抖擞（词取自 SceneVocabulary）。长按通知就能点，不拉起 app。

**代表什么**：提醒你起身，顺手给刚结束的那一段读书打分。

**白话算法**：每到起身时间发一条提醒，顺便问一句刚才那段读得怎么样。

**精确算法**：
- 每场最多 8 条，时刻 = 前 8 个走动段的起点。运动会话没有。
- 读段 k 后面紧跟的走动段 k，在实验计划判定「提示」时，带类别 notification.walk。
  - 提示概率 π = 1.0；设置里关了自评时为 0。
  - 跳过随机化的读书会话照样有提示决定。这个判定来自实验计划器给出的单元，没有注入计划器的组合里没有自评动作。
- 评分归到读段 k，喂给实验结局和精神预报标签 (since SceneEngine 3.7.0 the label is a `sessionRating` label: kept, but it does not calibrate or score the energy forecast)。同一读段只落一条；结束时的整场自评不会再给它落标签。

**更新节奏**：会话开始时一次预约；读书会话收尾时取消没发出的。

**缺数据**：通知权限没开 → 不出现。

**代码位置**：`Sources/AppCore/NotificationPlan.swift:18`；`Sources/AppCore/AppCoreConstants.swift:117`；`Sources/AppCore/AppCoreConstants+Notification.swift:49`；`Sources/FocusSession/FocusSessionMachine.swift:118`；`Sources/Experiment/ExperimentPlanner.swift:41`；`Sources/Experiment/ExperimentConstants+Prompt.swift:18`；`App/Adapters/NotificationResponseAdapter.swift:30`；`App/Focus/WalkBreakRating.swift`

**规格与代码不一致**：（已结清：app 内走动段的自评在首页的会话条目里，五个评分小人，`App/Focus/WalkBreakRating.swift`；Live Activity 走动段的分段自评按钮见 R-P6-11。）

#### 专注结束的那一句

Since 25 December 2026 (D-UI-28, `docs/plans/2026-12-25-coast-and-pages.md` section 4.8; FocusSession 3.3.0) it says only how long the session was. Until then it was the cost sentence (成本句), "Sat 95 min, HR a bit high, fast drop after walks".

**画面上**：一次性出现的一句话，不留在场景上；三处同一句。
- app 内：结束弹层卡片的第一行（`.cardHeadline`）；不到一分钟没有这一句，卡片从那一问开始。心率的数字在卡片下面收着的「See the numbers」里。
- Live Activity：收尾时标签「专注结束」下面那一句（里面没有心率，锁屏不遮）；没有时，等自评就问「这一场过得怎么样？」，不等就只有标签。
- 快捷指令的回话：只有这一句；没有时是「专注结束」。
- 示例：「专注了 1 小时 35 分」/ "You focused for 1h 35m"，「运动了 45 分钟」/ "You worked out for 45 min"。

**代表什么**：这一场有多长。不给专注打分。

**白话算法**：读书说读了多久，走动不算在里面；运动说从开始到结束多久。

**精确算法**：
- 结束句：读书取 ①，运动取起止之差，都四舍五入到整分钟；不满 60 分钟写分钟，满了写小时与分钟。
- 四个量照旧算、照旧存（`FocusCost`，随记录与导出）；「See the numbers」读 ①、②、④。
- 会话窗 = [start, min(结束, 兜底))。取起点落在窗内的 5 分钟心率桶，只查心率一列，栅格从会话开始起算。HR_base 和活动识别用的是同一个。
- ① 专注了多久 = 已发生读段的时长之和，四舍五入到分钟。
- ② 高多少 = 有心率桶的均值 − HR_base：≤ 5 →「和平常差不多」；> 5 →「比平常高」。
- ③ 一路往上 = 有心率桶对时间的最小二乘斜率（要 ≥ 3 桶），每 10 分钟多少 bpm。只存，不说。
- ④ 回落：
  - 对每个在截止前完整走完的走动段，在段终点到下一个走动段起点（或截止）之间，找第一个均值 ≤ base + 5 的桶，取它的起点 − 段终点（5 分钟粒度）。
  - 没回落、但已观察 > 10 分钟 → 用最后一个有心率桶的终点作为下界（判为慢）。
  - 多段取均值：≤ 5 →「5 分钟以内」；(5, 10] → 几分钟；> 10 →「几分钟以上」。
- 心率覆盖（有心率桶 / 会话桶）< 60% → 不说心率，也就没有「See the numbers」。
- 运动会话没有 ① 和 ④。
- 时钟检查要收尾而设备锁定 → 推迟到解锁。本人结束、HealthKit 锻炼交付收尾不推迟；这时如果 HR_base 需要现算而撞上锁屏，按不可得处理。

**更新节奏**：收尾时算一次，之后不再重算。

**缺数据**：HR_base 不可得或拉桶失败 → 空桶 → 那一句照说，没有「See the numbers」。不到一分钟 → 空串 → 弹层从那一问开始，Live Activity 只有标签「专注结束」（等自评时下面是那一问）。

**代码位置**：`Sources/FocusSession/FocusCostCalculator.swift`；`Sources/FocusSession/FocusConstants.swift`；`Sources/AppCore/Focus/SessionEndSummary.swift`；`Sources/AppPresentation/Focus/SessionEndFacts.swift`；`App/Focus/SessionEndSheet.swift`、`SessionNumbers.swift`；`Sources/WidgetCore/FocusActivityPresentation.swift`

#### 1–5 自评

**画面上**：五张脸，从难过到开心，点一下就行，没有数字（Since 25 December 2026: plain ink faces instead of five hikers, whom first-time users took for another person）。两个入口：
- app 的结束弹层与走动段的分段自评（2026-10-10 第 2、3 步起是 `RatingFigureStrip`，A3）：记号 `figure-rate-*` 加词「拖着腿 / 有点累 / 还行 / 挺好 / 精神抖擞」（SceneVocabulary.selfRatingWord）。「感觉怎样？」是同五张脸，词是它自己的「很差 / 不太好 / 还行 / 挺好 / 很好」（SceneVocabulary.feelingWord，since 25 December 2026, D-UI-25）。结束弹层上方问「这一场过得怎么样？」，下方有「Skip」。
- Live Activity 收尾与走动段的同五张脸（2026-10-10 第 6a 步起是 `RatingFigureStrip` 的紧凑排法，A3）：记号 `figure-rate-*`，只有脸，词只给读屏（SceneVocabulary.selfRatingWord）。

**代表什么**：你自己觉得这一段过得怎么样。它是个人实验唯一可靠的结局指标，也是精神预报（天气）唯一的校准标签。 Since 22 October 2026 (research handoff LP2, SceneEngine 3.7.0) it is stored as a `sessionRating` label and no longer calibrates or scores the energy forecast; only check-in energy answers do.

**白话算法**：专注结束时点一张脸表示感觉，点一次就记下。

**精确算法**：
- 取值 1…5。默认开，设置里可以关；关了以后弹层只有结束句和「好」。
- 以第一次点击为准，状态机忽略第二次。
- Live Activity 收尾保留 15 分钟。app 在保留期内，对没评也没跳过的会话补弹一次；跳过会记进 App Group。
- The Live Activity's five faces name their session (`RateFocusIntent.sessionID`): a tap is written only if that session is still the current one, so an old card cannot rate a newer session. A button without a session (from an older build) is dropped. Starting a session ends every other Longroad Live Activity at once.
- The app's end sheet waits while another sheet (settings, check-in, a detail page, the paywall) is up and opens once that sheet has closed, if its session is still the current one, ended within the 15 minutes, and has not been rated meanwhile.
- 只有本人结束的读书会话，其自评才落 forecastLabel（参考时刻 = 会话结束）。运动会话和 3 h 兜底收尾的自评不作为精神预报标签；归到的读段已经有分段自评时，也不再落。

**更新节奏**：每场会话结束时一次。

**缺数据**：不点 → 不记，不影响会话的四个量。

**代码位置**：`App/Focus/SessionEndSheet.swift`；`App/Focus/WalkBreakRating.swift`；`App/Screens/CheckInSheet.swift`；`Sources/SceneRendering/SceneVocabulary.swift:121`；`Widget/LiveActivity/RatingButtonsView.swift:10`；`Shared/Notebook/RatingFigureStrip.swift:21`；`Sources/FocusSession/SelfRating.swift:1`；`Sources/AppCore/SessionEndSummary.swift:36`；`Sources/AppCore/ForecastLabelRecorder.swift:30`；`Sources/AppCore/FocusSessionService.swift:170`

**规格与代码不一致**：app 弹层和 Live Activity 两个入口的符号和词不一致：第 3 档是「一般」对「还行」；第 4 档是 walk.motion 对 run；第 5 档是 run 对 arms.open。阶段 6 计划 T10 要求 RatingFaces 统一取自 SceneVocabulary / SceneSymbols，还没做。（2026-10-10：Live Activity 一侧已换成五个评分小人 `RatingFigureStrip`，第 6a 步，A3；app 弹层与打卡随第 3 步换成同一条，这一条随之关闭。2026-10-15 第 6 步：四处同一套，旧的 `RatingFaces` 与 `SceneSymbols.selfRating` 删掉，例外 E9——已关闭。）

#### 专注按钮与会话入口

**画面上**：
- **组件**：唯一的按钮，墨色胶囊。
  - systemSmall 和 StandBy 只放图标：开始是计时器，结束是方块 (the notebook's own marks `timer` and `end`, `Widget/Views/FocusButton.swift`; the open book went on 25 December 2026)，旁白读全称。
  - systemMedium 是图标 +「开始专注」或「结束专注」。
  - 锁屏家族、占位（快照过期的占位除外）、锁定时没有按钮。
- **app 屏**（Field Notebook，A1）：首页页脚一颗「Focus 40 min」(the minutes of the stretch it starts, with a timer for its mark; 「Start focus」 while a workout is recognised; D-UI-25 item 7)，按下即开始（没有取消窗），类型与组件的按钮同一条规则；会话中同一颗按钮原地变
  「End focus」，结束后弹出结束句和自评。画上没有手势，也没有读屏的自定义动作（按钮本身就是读屏的入口）。
- **快捷指令**：Start Reading Focus、Start Exercise Focus、End Focus 三条。

**代表什么**：开始或结束一段专注。

**白话算法**：在组件上点一下：没在专注就开始（你正在运动就开运动专注，否则开读书专注）；正在专注就结束。

**精确算法**：
- ToggleFocusIntent（LiveActivityIntent，在主 app 进程执行）带着按下那一刻按钮上的字：
  - 显示「结束」且有未结束的会话 → 结束（.user）。
  - 显示「开始」且没有兜底前的进行中会话 → 开始。
  - 状态已经变了 → 只刷新组件。
- 开始的种类：识别的当前态为运动 → 运动专注，否则读书专注。
- 按钮状态看会话行：end == nil 且没过兜底（读书 3 h、运动 4 h）。兜底时刻放一条条目，把按钮换回「开始」。
- 按钮引起的 reload 不计预算。

**更新节奏**：点击即时。

**缺数据**：会话行读不到 → 按没有会话，画「开始」。

**代码位置**：`Widget/Views/FocusButton.swift:16`；`Shared/Intents/ToggleFocusIntent.swift:13`；`Sources/AppCore/FocusToggle.swift:27`；`Sources/AppCore/FocusSessionService.swift:113`；`App/Focus/FocusToggleButton.swift`；`App/Screens/SceneScreenContent.swift`；`Sources/AppPresentation/Ports/FocusPort.swift`；`App/Intents/LongroadShortcuts.swift:11`；`Sources/WidgetCore/SceneWidgetFocus.swift:36`；`Sources/WidgetCore/SceneWidgetPlanner.swift:53`

**规格与代码不一致**：规格写「当前识别为运动或 HealthKit 有进行中锻炼 → 运动会话」。代码只看识别状态，不查进行中的 HealthKit 锻炼。

#### app 屏叠层行（字幕位置的优先级）

**画面上**：首页画下方「今天」一行的实际内容，按优先级从高到低：
1. （原来的「走向岩台 · 再点一下取消」随单击场景开读书删了，A1。）
2. 3 秒的临时提示：「没能开始，稍后再试」「没能结束，稍后再试」「自评没记上」。
3. 需要本人处理的胶囊按钮，点了进设置。内部顺序为「需要重新连接 WHOOP」>「连接 WHOOP」>「请在健康 app 设置生日与性别」。
4. 快照的字幕行。

权益锁定时这一行不显示；进行中的会话条目照样显示（R-P6-9）。

**代表什么**：把「你需要做的事」排在「今天的建议」前面。

**白话算法**：同一时刻只显示最要紧的一句。

**精确算法**：SceneScreenContent.statusLine 的 if-else 顺序。第 3 级由 WhoopConnectionState 决定：needsReauthorization →「需要重新连接」；notConfigured 或 credentialsSaved →「连接 WHOOP」；connected 时再看 needsProfile。

**更新节奏**：app 在前台时即时。快照每 60 秒重读一次，sceneRevision 变化时也重读。

**缺数据**：都没有 → 空。

**代码位置**：`App/Screens/SceneScreenContent.swift:206`、`:231`；`App/Screens/SceneScreenModel.swift:138`、`:264`

**规格与代码不一致**：
1. 当前是过渡实现。阶段 6 计划 T9 的 SceneChrome.resolve 表还没实现，计划中的顺序是：0 权益未判定、1 锁定独占、2 待开始、3 提示、4 设置、4½ 试用最后 24 h、5 首跑（「Getting your history from WHOOP」「Your first hillside arrives after tomorrow morning's score」）、6 字幕、7 空。
2. 只戴 Apple Watch、从未配置 WHOOP 的用户，第 3 级永远显示「连接 WHOOP」，所以在 app 屏上永远看不到动作字幕（progress.md T32 已知缺口 ④「UI 仍按 WHOOP 写」）。

#### 通知落点卡片

**画面上**：
- 计划：点开急性或周报通知进入 app 时，场景上浮一张卡片，显示通知的原标题和正文，下面有「有用 / 无关」（记下反馈后收起）和关闭（不记反馈）。卡片不存、不成列表；锁定时不显示。
- 代码：只有一个占位桩（ContentUnavailableView「Notification」），没有接线。

**代表什么**：让你在 app 里再看一眼那条提醒，顺手反馈它有没有用。

**白话算法**：点开提醒进来，画面上浮一张卡片，看完就收起。

**精确算法**：未实现（阶段 6 R-P6-12 / T9）。

**代码位置**：`App/Screens/NotificationLandingCard.swift:7`

**规格与代码不一致**：规格同步要等 T14；代码只有桩。

#### 场景屏外框（页眉设置按钮、会话条目、锁定卡）

**画面上**：
- 页眉左边是齿轮设置按钮，右边隔开是小型大写的日期（`App/Home/HomeHeader.swift`；右上角在画里留给天气）。
- 首页没有外链：「Open WHOOP」/「Open Health」在各详情页数据来源一节的来源行（`App/Home/Detail/DetailBlocks.swift`，D-UI-10 第 9 条，A7）。
- 专注中在读数上方多一条会话条目（D-UI-10 第 23 条）：段名 + 这一段从几点起 + 一句白话；计时只用形状（读段一页横线随时间写满、走动段「今天的路」上的标记往书那头挪、运动是没有终点的小径，`App/Focus/SessionTimers.swift`），下面一行三档词（Just started / Halfway through / Almost done），不出数字（A2）；走动段带五张脸的分段自评。没有「结束」按钮：结束在页脚的「End focus」（A1）。
- 权益锁定时（Field Notebook，D-UI-10 第 11 条）：线稿 + 锁定卡，没有读数与操作行；整幅画是一个按钮「What's included in Longroad」，开付费墙。
- app 满屏的天气是静态符号；规格 10.8 的云、风环境动画还没做。
- 库里没有快照或权益锁定时，用 noData：天空空白，画全线稿。
- app 屏每 60 秒重读一次快照，sceneRevision 变化时也重读，但不检查快照是否已过 04:00。前台刷新失败时，会继续画昨天的快照（天空停在最后一档）。

**代表什么**：设置的入口；会话条目说明此刻在专注的哪一段。深挖数据的出口在各详情页的来源行。

**白话算法**：固定的外框控件，不承载度量。

**精确算法**：
- SessionProgress.current：读段倒计时；走动段正计时；运动段为 [开始, 4 h 兜底] 正计时；已结束为 nil。
- 会话条目的计时形状不读，读三档词。
- 锁定原因：trialAvailable / trialEnded / refunded。权益还没判定时按不锁处理。

**更新节奏**：会话中每秒重画。

**缺数据**：没有会话就没有会话条目。

**代码位置**：`App/Screens/SceneScreenContent.swift`；`App/Home/HomePage.swift`；`App/Home/HomeHeader.swift`；`App/Home/LockCard.swift`；`App/Focus/SessionEntry.swift`；`App/Focus/SessionTimers.swift`；`App/Home/Detail/DetailBlocks.swift`；`Sources/AppCore/SessionProgress.swift:46`；`Sources/AppCore/AppCoreConstants+Screen.swift:27`；`Sources/AppCore/SceneScreenFrame.swift:17`、`:55`；`App/Screens/SceneScreenModel.swift:98`

**规格与代码不一致**：
1. （已结清：锁定叠层先在阶段 6 做完，Field Notebook 起换成锁定首页的锁定卡 `App/Home/LockCard.swift`。）
2. 规格 10.8 的环境动画在 app 屏上还没接入。这是美术未到位，不是规则冲突。
3. 规格 10.6「绝不用旧值冒充今日值」在组件上靠 04:00 有效期落实；app 屏没有这道检查。

#### 场景旁白（读屏）

**画面上**：不可见。VoiceOver 读整张画，按以下顺序拼接：
1. 坡度词。
2. 天气：「晴 / 多云 / 下雨」（英文 Clear / Cloudy / Rain）。
3. 小人在做什么，如「小人在走路」。
4. 位置三档：「刚出发 / 走到半路 / 快到坡顶」，以 u = 1/3、2/3 为界。
5. 精神头四档：「精神头足 / 平稳 / 有点低 / 很低」, and since LP4 Step C "spirits not known yet" / 「精神头还不知道」 when unknown or not assessed.
6. 「前方有一段虚线」（有投影时）。
7. 「坡还没定」（坡面虚线时）。
8. 「小人还是线稿」（小人是线稿时）。

灵动岛紧凑态的天气符号也用同一个天气词作无障碍标签。

**代表什么**：让读屏用户得到和看图一样多的信息，不多也不少。

**白话算法**：把画面上的每个要素换成一个词读出来，不读数字。

**精确算法**：
- SceneVocabulary.accessibilityLabel 按上面的顺序拼接，各段之间用对应语言的分隔符：
  - 坡度词总是先读。
  - 有天气且不是 emptySky 时才读天气。
  - 小人是线稿时不读位置。
  - 精神头: from `SceneParameters.spiritReading` when present (`SceneVocabulary.spiritWord(for:language:)`: the band's word, the unknown word without a band; a predicted band reads like a reported one, the Energy readout says "estimated"); without a reading (the rollback, snapshots before 3.11.0, illustrations), 四档 Spirit 精确匹配；匹配不上时，按眼睛亮度取最近的一档。
  - 体型不读。年龄只在「显示年龄」动作里给出。
- 整张画是一个读屏元素（children: .ignore）。坡下的计时细线不发声；分层叠画时，只有背景层发声。
- 专注进度：
  - app 会话条目读三档词（计时形状不读）。
  - Live Activity 读「读段进度 / 走动段进度」。
  - R-P6-4 要求的三档定性进度值（刚开始 / 过半 / 快结束）在 Live Activity 上没有接上，系统可能会读出百分比（推断）。

**更新节奏**：随画面变化。

**缺数据**：天空空白时不读天气；线稿态读「坡还没定」「小人还是线稿」这类词。

**代码位置**：`Sources/SceneRendering/SceneVocabulary.swift:16`、`:43`、`:45`、`:49`、`:94`、`:103`、`:138`、`:161`；`Sources/SceneRendering/SceneView.swift:41`；`Sources/SceneRendering/PlaceholderTimerTrack.swift:30`；`App/Focus/SessionEntry.swift`；`Widget/LiveActivity/FocusTimerBar.swift:18`；`Widget/LiveActivity/FocusCompactTrailing.swift:19`

**规格与代码不一致**：
1. 坡面虚线时，旁白先读一次「缓坡」，再读「坡还没定」，两句同时出现。锁屏单行在同样情况下只说「坡还没定」，两处处理不一致。
2. 年龄校准中的线稿小人，画面上画出了位置和投影，旁白却不读位置。
3. R-P6-4 要求计时进度的 accessibilityValue 读三档定性词。ProgressBucket 和 qualitativeProgressValue 已经写好，但没有任何进度视图使用。

#### systemSmall（含主屏天气符号）

**画面上**：
- 整个场景铺满画布：天空按天气着色，右上角是天气符号（中心 (0.84W, 0.17H)，边长 0.20 × 短边），坡线按真实屏幕角度画，另有虚线投影、小人和专注计时细线。
- 左下是字幕胶囊（≤ 12 个汉字或 22 个英文字符），右下是专注按钮（只放图标）。
- 点小人（透明按钮）→ 年龄行替换字幕 3 秒。点其余区域深链到 longroad://scene。
- 背景层（天空、坡、天气符号）和小人层分开叠放，只有小人层加了 .widgetAccentable()。所以在着色模式下，天气符号和坡同一种色调，小人是另一种色调。

**代表什么**：一眼看全：今天的坡、走到哪了、精神天气、此刻在做什么、今天的一件小事。

**白话算法**：app 先把一整天要换的画面算好，组件到点自己换图，不用每次都叫醒 app。

**精确算法**：
- 时间线条目 = {现在} ∪ 天气转换时刻 ∪ 会话段端点 ∪ 当地 20:00 ∪ 年龄行收回时刻 ∪ 会话兜底时刻（按钮换回「开始」）。相邻内容相同的条目去重，最多 48 条。
- 有效期到快照生成之后的第一个当地 04:00；终点补一条过期占位作为锚点（policy 为 .atEnd）。
- 不做肢体动画（关键帧相位为 0），小人不连续移动。
- widgetRenderingMode 不是 fullColor 时，一律按单色渲染，信息只靠形状。
- 天气符号是 SF Symbol，hierarchical 渲染，前景用墨线色 ink。
- 由时间推动的姿态变化没有对应条目：坐满 10 分钟、E(t) 衰减、到入睡前 30 分钟。

**更新节奏**：时间线条目预先算好，不耗预算。显式 reload 的规则：
- 结算：每天最多 3 次。
- 姿态或位置：距上次放行 ≥ 10 分钟，且当天最多 24 次。
- 会话开始和结束、HealthKit 运动结束、年龄行：一律放行，只计数。
- 组件按钮引起的 reload：不计预算。

**缺数据**：见「组件占位线稿与锁定」。

**代码位置**：`Widget/Views/SceneEntryView.swift:25`；`Widget/Views/HomeSceneView.swift:18`、`:22`；`Widget/SceneWidget.swift:28`；`Widget/Views/LayeredSceneView.swift:19`、`:29`；`Sources/WidgetCore/SceneWidgetPlanner.swift:32`、`:48`；`Sources/SceneEngine/SceneTimelineBuilder.swift:13`；`Sources/SceneEngine/SceneConstants+Scene.swift:114`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:155`、`:157`；`Sources/SceneRendering/PlaceholderLayout.swift:47`；`Sources/SceneRendering/PlaceholderBackdrop.swift:15`；`Sources/SceneRendering/SceneSymbols.swift:9`；`Sources/SceneRendering/SceneCanvas.swift:7`；`Sources/WidgetCore/WidgetCoreConstants.swift:13`；`Sources/AppCore/ReloadBudget.swift:45`；`Sources/AppCore/AppCoreConstants.swift:16`

#### systemMedium

**画面上**：
- 同一张场景横向拉宽：坡从 x = 0.08 画到 0.80，天气在右上角（中心 (0.91W, 0.20H)，边长 0.22 × 短边）。
- 路径更长，虚线投影完整。
- 字幕上限为 20 个汉字或 36 个英文字符。
- 专注按钮是图标加文字「开始专注」或「结束专注」。
- 没有任何数据布局。

**代表什么**：同 systemSmall，只是更宽。

**白话算法**：同 systemSmall。

**精确算法**：时间线和交互同 systemSmall，只有构图常量和字幕上限不同。

**更新节奏**：同 systemSmall。

**缺数据**：同 systemSmall。

**代码位置**：`Widget/Views/SceneEntryView.swift:14`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:162`；`Sources/SceneEngine/SceneConstants+Scene.swift:107`

**规格与代码不一致**：规格写「岩台可见」，代码里没有岩台。

#### StandBy

**画面上**：没有单独的视图。系统在 StandBy 里显示的就是 systemSmall，画法完全相同。容器背景（纸色）会被系统移除，所以天空直接画在场景里，一直铺到边缘（contentMarginsDisabled）。

**代表什么**：同 systemSmall。

**白话算法**：同 systemSmall。

**精确算法**：SceneEntryView 的 default 分支就是 systemSmall。夜间 StandBy 属于非全彩渲染，按单色画。

**更新节奏**：同 systemSmall。

**缺数据**：同 systemSmall。

**代码位置**：`Widget/Views/SceneEntryView.swift:25`；`Widget/Views/SceneContainerBackground.swift:6`；`Widget/Views/LayeredSceneView.swift:19`；`Widget/SceneWidget.swift:29`

#### accessoryRectangular（锁屏矩形）

**画面上**：
- 坡、小人姿态快照、右上角天气符号（中心 (0.88W, 0.30H)，边长 0.38 × 短边，是各画布里占比最大的），单色 vibrant。
- 代码还额外画了虚线投影和专注计时细线。
- 没有字幕行，没有年龄行，没有按钮，整块深链。
- 占位时右上角压一行「打开 Longroad」；需要更新 app 时写「打开 Longroad 完成更新」。占位的天空总是空的，所以有位置放这行字。

**代表什么**：在锁屏上看今天的坡、此刻的姿态和精神天气。

**白话算法**：同一张画的缩小单色版。

**精确算法**：
- LayeredSceneView(canvas: .accessoryRectangular, focusTimer:)。
- 构图：坡在 x = 0.07–0.74，坡脚 y = 0.90，坡顶留白 0.04，小人 0.5 × 短边。
- 锁屏画布强制单色（drawsMonochrome）：不填天空、不填坡色，所以雨天坡面变暗在这里看不到。

**更新节奏**：同 systemSmall 的时间线。

**缺数据**：画占位线稿，右上压占位字（caption2，单行，最小缩放 0.6）。天空空白时不画天气符号。

**代码位置**：`Widget/Views/AccessoryRectangularView.swift:11`、`:13`、`:14`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:167`；`Sources/SceneRendering/SceneRenderContext.swift:49`；`Sources/WidgetCore/SceneWidgetPlaceholder.swift:20`、`:34`

**规格与代码不一致**：规格只列「坡 + 小人姿态快照 + 天气符号」，代码多画了虚线投影和计时细线。这是多出的元素，不冲突。

#### accessoryCircular（锁屏圆形）

**画面上**：
- 系统圆形底。整个小人固定在 (0.42, 0.60)，尺寸 0.52 × 短边。占位小人的精神头靠前倾角、身高和头旁的高光星表达。
- 右上角是天气符号（中心 (0.74W, 0.24H)，边长 0.26 × 短边）。
- 单色。没有坡，没有投影，没有计时，没有字。整块深链。
- 占位时也不压任何字，只有线稿小人。

**代表什么**：在锁屏上看精神头和精神天气。

**白话算法**：只剩小人和天气。

**精确算法**：
- LayeredSceneView(canvas: .accessoryCircular)，叠在 AccessoryWidgetBackground 上。
- PlaceholderLayout.showsGround = false：圆形不画坡，不画投影，不画计时细线。
- 小人忽略位置 u，放在固定中心。视图不传 focusTimer。
- 锁屏画布强制单色，所以没有天空渐变。

**更新节奏**：同 systemSmall 的时间线。

**缺数据**：天空空白时只画小人；占位时画线稿小人。

**代码位置**：`Widget/Views/AccessoryCircularView.swift:10`、`:13`；`Sources/SceneRendering/PlaceholderLayout.swift:53`、`:65`；`Sources/SceneRendering/SceneTheme+Placeholder.swift:172`；`Sources/SceneRendering/SceneRenderContext.swift:49`；`Sources/SceneRendering/PlaceholderBackdrop.swift:15`

**规格与代码不一致**：
1. 规格写的是「小人头像（精神头可读）」，代码画的是整个小人的姿态符号。美术定稿时要定下来用头像还是全身。
2. 这个组件完全不表达坡度，坡度只能靠锁屏单行的坡度词或其它家族看到。

#### 组件占位线稿与锁定

**画面上**：
- 所有占位共用同一张全线稿：缓坡角度的虚线坡、空天空、停在起点的线稿小人、持平体型、站着看路、Steady 精神头。
- 字幕位置写一句话，最多两行，不加 privacySensitive：
  - 「打开 Longroad」：从没打开过 app、还没有快照、快照过期、或容器暂时打不开。
  - 「打开 Longroad 完成更新」：版本不符，或快照解不开。
- 只有「快照过期」这一种占位保留专注按钮。
- 权益锁定：同一张线稿 +「打开 Longroad」，没有按钮，不能点小人。
- 组件库预览（gallery）是一张示意画：缓坡、晴、走在路上、前方一段虚线。它不是任何人的数据。

**代表什么**：「今天还画不出」。绝不拿旧值冒充今天的值。

**白话算法**：组件读不到今天的画，就画一张没描完的草图，请你打开 app。

**精确算法**：
- 快照有效到生成之后的第一个当地 04:00；过了就换成过期占位。会话进行中时，在兜底时刻再补一条条目，把按钮换回「开始」。
- 容器打不开 → 30 分钟后重试。其余占位的 policy 为 .never，等 app 显式 reload。
- 还没有快照、但有进行中的会话 → 画线稿 + 会话姿态 +「结束」按钮。
- 试用期内的时间线，在试用结束时刻换成锁定条目。

**更新节奏**：按情形，见上面各占位的 policy。

**缺数据**：它本身就是缺数据时的画面。

**代码位置**：`Sources/WidgetCore/SceneWidgetPlaceholder.swift:20`、`:29`、`:34`；`Sources/WidgetCore/SceneWidgetEntry.swift:44`、`:65`；`Sources/WidgetCore/SceneWidgetLoader.swift:49`、`:85`；`Sources/WidgetCore/SceneWidgetPlanner.swift:40`、`:111`；`Sources/WidgetCore/SceneWidgetTimeline+Entitlement.swift:12`；`Sources/WidgetCore/WidgetCopy.swift:35`、`:36`；`Sources/WidgetCore/SceneWidgetCaption.swift:19`；`Widget/Views/SceneCaptionView.swift:17`

**规格与代码不一致**：阶段 6 计划 T11 要求的锁定占位（新原因 .locked + WidgetCopy.locked）还没实现。计划原文是「Unlock in DualVitals / 在 DualVitals 里解锁」，改名后应为 Longroad。现在锁定时仍显示「打开 Longroad」。

## 设计要注意的

### 一、同一个数画了好几遍（重叠与冗余）

1. **显示档同时驱动三样东西** (four until LP4 Step C took the spirit off it, 10 November 2026)：坡度、静坐 ≥ 10 分钟时的「歇着」（三个条件之一）、专注节奏表（Go 50/5、Steady 40/5、Care 30/10、Recover 25/10）。
   - The spirit follows current energy instead; the double reading "steep road, tired figure" is now only drawn when the energy really is low.
   - accessoryCircular 没有坡; since Step C its figure shows the energy now, not the morning tier, and acute days show there only through the weather and the resting pose.accessoryInline 没有小人，只剩坡度词。精神头四档在圆形组件里必须单独读得出来。
2. **不读显示档的两样东西**：
   - 动作 D 的「带下」来源读引擎的逐日带位置，不经滞回，也不经显示规则（R-A5）。
   - 动作引擎的「急性激活」= 当夜黄灯，或 7 天内有未撤销的红色。它和 likely 接近，但多了黄灯。

   所以字幕「今天别上强度」和坡度可能不一致：平地日也可能出这句，陡坡日也可能没有。画面上的「陡」和字幕上的「别上强度」是两个独立信号。
3. **体型、年龄行、不透明度来自同一个每周 Δ，但节奏不同**：
   - 体型：指数平滑，半衰期 4 周，约 5 周的滞后。
   - 年龄行：防抖后的整数（连续两周同侧，或指标变化超过 MDC95 才改），括号还随每天的状态项微动。
   - 不透明度：直接用当周区间的半宽，周与周之间会跳。

   用户可能同时看到「年龄行刚变成 +5、还没拄杖」，或者「已经拄杖、年龄行还是 +4」。
4. **体型档和呈现类别的冲突**：|显示 Δ| ≤ 4 在详情层叫「与同龄人持平」，但体型在 Δ = ±2.5 时已经是年轻一级或偏老一级（偏老一级 κ 0.35，明显弓背，背包 0.9）。年龄行照样显示精确数字。美术和文案要决定「持平」区间内身板的差异做多明显。
5. **一个倾斜角混了两个轴**：占位渲染把体型的前倾（κ × 40° × 0.5）和精神头的仰角（× 0.5）叠在同一个倾斜角上。真美术要把脊柱弯曲（体型，几个月才变）和颈部仰角（精神头，每天变）分开画，否则两个轴读不出来。
6. **坡面虚线和天空空白有共同的触发**：没有主睡眠记录，或结算陈旧（> 36 h）。两者会一起出现，此时睡眠项也归 0。
7. **运动后的双重信号**：
   - 长或高强度锻炼之后，天空约 85 分钟内不晴；静坐时画「歇着」（E > 0.1，公式上约 62 分钟）。
   - 「歇着」只在写快照时判断一次，要等下一次刷新才会消失，不一定准在 62 分钟。
   - 只认最近一次运动：之后哪怕识别到一次一般运动，前一次的 E 也会清零，雨可能突然停。
8. **线稿有三个来源、两种行为**：
   - 佩戴不足、步数读不到：u 钉在 0，不画投影。
   - 年龄校准中：照常随步数走，前面照画投影。

   三种来源都用 0.55 的淡度，走动段里也都原地不动。规格 10.6 的线稿态（第 945 行起）要给美术一个能区分这两种用法的说法。
   Closed 9 November 2026 (SceneEngine 3.10.0, Roger): the sketch has one source and one behaviour, none of today's data, at u = 0;
   calibration only locks the body and low wear changes nothing in the picture.
9. **不透明度 0.7 和线稿 0.55 只差 0.15**，要靠描边形状区分，不能只靠透明度。

### 二、没有画面的东西

1. **只经显示档进入画面的四个内部量**：「有点不对劲」、急性黄灯 / 红色、置信、当日冻结。画面上不出任何预警文字、符号或颜色，美术不需要为它们准备资产。显示档规则只做两件事：把 Go、Care 往 Steady 收；把 likely 往 Recover 推。
2. **急性黄灯和红色在 7 日窗不足或带未建立时，画的是虚线，不是陡坡。** likely 也不能把「无档」变成陡坡。
3. **天气背后的数（R(t) 与 S、C、W、E、κ·D）、个人校准、记分卡都不上屏。** 记分卡的文案已经写好，但还没接到方法页；方法页承诺的「赢不了会照直说」（R-P7-I22 ③）还没兑现。
4. **中性观察句第一版不产生；动作 W 只出现在周通知里。**
5. **算了但没画的**：动作 A 的完成比例 WalkProgress.fraction；进度旁白的三档定性词。
6. **旁白不读体型**，年龄只在「显示年龄」动作里给出。
7. **美术要准备的清单**：
   - 四个坡角：同一块草坡纹理按 0 / 5 / 11 / 18° 裁切。
   - 一个虚线坡（无档）。
   - 精神头四档：程序转动切件。
   - 五姿态 × 五体型（规格 10.8），含拄杖和背包。
   - 小人线稿：两种用法（停在坡脚的、会走的）。
   - 体型锁（持平）。
   - 三种天气，加一张空天空。
   - 组件占位线稿。
   - 岩台（如果保留）。
   - 统一的一套五档自评小人。

### 三、与已定决策的冲突或张力

**小人是主角**
1. **新用户头几周，主角以「没画完」的样子出场。** 年龄校准至少要 21 个打分夜和 4 个 SRI 有效周；没有 VO2 或步速来源的人要 8 周以上。同期前 28 个打分夜坡也是虚线。常见组合是「虚线坡 + 会走的线稿小人 + 体型锁」，首屏线稿的观感必须好看。
2. **只用 iPhone、不戴手表的人**：佩戴判为不足，小人永远是停在坡脚的线稿。
3. **线稿小人在专注的走动段里不动**，包括年龄校准期的新用户。
4. **Live Activity 和灵动岛的小人只有姿态**，体型和精神头固定为持平和 Steady。accessoryCircular 是「头像」还是全身，还没定。accessoryInline 没有小人。
5. **「坐着读书」一个姿态两种意思**：专注读段，或普通静坐 ≥ 10 分钟（开会、开车也算）。岩台在代码里不存在。设计岩台前要先定两件事：它是不是「专注」的标志；它跟着 u 走，还是固定在某处（现在坐姿画在 u 点）。
6. **姿态切换不准点**：站 → 坐、坐 → 歇、歇 → 坐都没有时间线条目。组件上最坏要等下一次数据交付（约每小时一次）并且 reload 放行。如果美术给这些切换设计过渡，要知道它们在组件里不准时；要准时需要改代码，在快照里加条目。
7. **跑完步走路回家时，小人仍在「戴头巾跑」**；坐下后先站约 10 分钟，再坐或歇。规格要的是「摘头巾变回走路」。
8. **字幕位置被多方抢用**：组件里是 年龄行 > 占位句 > 字幕；app 里是 待开始提示 > 临时提示 > 设置胶囊 > 字幕，阶段 6 还要再加锁定、试用将尽、首跑几档。（Field Notebook 起 app 里是首页的「今天一行」，按 `SceneChrome.resolve` 排；待开始提示随 1.5 秒取消窗删了。）
9. **自评小人两个入口的符号和词不一致**，要统一成一套。（2026-10-15 已统一：`RatingFigureStrip`，A3。）

**手绘美术**
1. **D-UI-3 让程序做的部分**：坡角裁切、精神头切件转动、雨丝、坡面变沉。规格 10.8 的「神态覆盖层（4）」已被取代，规格没同步。
2. **叠在手绘上的程序线条**：坡面虚线、投影虚线、计时细线。计时细线是系统 ProgressView，因为自定义样式在模拟器里不随时间走；规格允许退回系统样式。这些线条的风格要和手绘协调。
3. **锁屏单色、着色模式、StandBy 夜间只剩形状**：
   - 三枚天气符号要靠剪影区分。
   - 虚线坡和实线坡只差线型、线宽（1.5 pt 对 2.5 pt）和不透明度 0.6。
   - 锁屏单行现在用 Label(text, systemImage:)，也就是系统符号。
   - 着色模式下只有小人层是 widgetAccentable，天气符号和坡同色，小人另一色。
4. **「天空不表示时刻」和「黄昏天空」**：规格 10.1 写天空不表示时刻，D-UI-3 的素材清单却有「白天与黄昏两张天空」。如果黄昏天空按钟点切换，就违背 10.1，也会和雨的「沉」混在一起。需要明确它只用于深色主题，还是按时间切换。规格 10.8 的天空资产表（4 坡度 × 3 天气 × 浅深）也没有「空天空」这一态。
5. **占位色板的明暗和「沉」不一致**：深色主题雨天天顶（#545E79）比晴（#232A40）亮，浅色主题多云（#DDE3EC）比晴（#C9CFE6）亮。定稿时雨天应该整体更暗。
6. **雨不能画得像警报**：典型日 20:00 起下雨，一直下到入睡，多数日子傍晚都在下雨。
7. **下午会不会下雨，分界非常陡**：午后峰值离雨线只差 0.013。复算显示，少睡约 45 分钟（7.25 h），整个下午就从多云变成雨。睡 8.5–9 h 的日子，17 点前后会多出 20–65 分钟的短晴，多换两次档。用户可能觉得「天气说变就变」。
8. **0.7 的不透明度是多数人的常态**：没做 VO2 实验室校准的典型用户，α 都在下限 0.7。0.7 要设计成「正常而克制」，不能看起来像出错。
9. **app 满屏的云、风环境动画还没做。**

**小人年龄中性**
1. **和年龄中性一致的部分**：体型只表达差值（70 岁 Δ = −3 和 30 岁 Δ = −3 是同一个身板）。位置 u 和年龄、性别无关，只有 ≥ 60 岁时步数节点平移（8,000 步到顶）；动作 A 的目标也按 60 岁分 8,000 / 6,000。
2. **有张力的部分**：「偏老」用弓背、碎步、重背包、拄杖表达，这些都是通用的衰老意象。Δ = +2.5 就已明显弓背（κ 0.35），偏老二级还拄杖，小人可能被读成「一个老人」，而不是「这个人的身体偏老」。需要 owner 定：保留这些意象但控制幅度，还是改成不指向年龄的「负重」表达（例如背包重量、步幅）。
3. **年龄数字在画上只在一处出现**：组件里点小人 3 秒的年龄行（只有差几岁，privacySensitive）；app 在画面之外的首页身体年龄条目、Notebook 卡片与详情页给年龄（D-UI-8、A4，25 December 2026 起直接显示）。设置里只有一个「显示身体年龄」：关掉藏的是组件的这一行与 app 里的数；以前存下的「关闭身体年龄」（`bodyAgeOptOut`）还同时让体型锁持平、α = 1、不画校准线稿、年龄行为空，后台照算。
4. **基准年龄和步数、睡眠时长无关**：它们只进微生命和位置。「走得多」不会让身板变年轻，两条轴互相独立。身板只受 VO2 max、睡眠 RHR、SRI、步速（≥ 50 岁才计分）影响。

### 四、会影响设计稿的缺口与疑似缺陷

1. **「今日习惯入睡时刻」按 now 所在的当地日计算**（推断，测试只覆盖 12:00 前钟点的换算），过了午夜就滚到下一晚：
   - 「歇着」午夜后不成立；入睡晚于 00:30 的人永远不成立。
   - 虚线投影在午夜后会外推近一整天。
   - 天气时刻表的终点用的是同一个量，建议一起核实。
2. **今晨待打分时，位置起点沿用上一份结算的睡眠项**（推断，测试没有断言位置）。
3. **心率回退可能显示一场假雨**（推断，未经实机验证）：回退取「当地零点起第一个心率桶」，夜里戴表睡觉的人早上可能被当成 00:00 起床。
4. **app 屏没有 04:00 有效期**：前台刷新失败时会继续画昨天的快照。
5. **Live Activity 的「几点转雨」**：紧凑态旁白只读「下雨」，不带时刻。(A passed change is dropped at the next redraw since 29 October 2026; a reading card redraws at the segment's end.)
6. **只戴 Apple Watch 的人会看到点名 WHOOP 的文字**：还没有结算时字幕是「等待 WHOOP 打分」；app 叠层「连接 WHOOP」一直占位，所以永远看不到动作字幕。这和「不点名设备」冲突。夜间来源从 WHOOP 换到 Apple（或反过来）按更换处理，也还没实现。
7. **TRAVEL 期间昼夜相位的过渡没有实现。**
8. **阶段 6 的 T4–T14 未完成**：落点卡片、锁定叠层、分段自评条、Live Activity 分段自评按钮、组件锁定句、完整的叠层行表、R-P6-4 进度旁白。
9. **记分卡没有上屏**；方法页写 20 条，代码要 21 条。
10. **旁白的两处问题**：坡面虚线时先读「缓坡」再读「坡还没定」；年龄校准中的线稿小人有位置，旁白却不读。
11. **旧注释与死代码**（容易误读）：
    - InsightsConstants+OffSignal 的旧常量（全仓无引用）。
    - `StatusTier.swift:11` 把带下写成 Recover。
    - BodyShapeState.caneOn 的旧拐杖阈值。
    - SceneService.showAgeLine(until:) 只有测试调用。
    - DailySettlement.statusTier 在无档日写的是兜底值，不是「无档」。
