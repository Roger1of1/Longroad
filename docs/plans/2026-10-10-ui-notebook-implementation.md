# Field Notebook UI 实施计划

> 2026-10-10。把阶段 6 的灰盒 UI 整体替换为 Field Notebook 风格（D-UI-9）。依据：交接说明 [2026-10-09-ui-notebook-handoff.md](2026-10-09-ui-notebook-handoff.md)、
> 决定 [ui-design-decisions.md](../specs/ui-design-decisions.md)（D-UI-8、D-UI-9、本计划写入的 D-UI-10）、样稿 [ui-mocks/](../specs/ui-mocks/index.html)、
> 元素总表 [ui-scene-elements.md](../specs/ui-scene-elements.md)。实施前的逐屏调研（样稿 ↔ 现有代码 ↔ 端口 ↔ 资产 ↔ 文档）在
> [research/2026-10-09-notebook-ui-maps/](../research/2026-10-09-notebook-ui-maps/)（九份地图 + 一份完整性批评），写代码时以它们为细节来源。
>
> **owner 2026-10-09 授权「一波大的直接把这个更新完成」**：不等计划过目，按本计划一口气做完；第 3 节标「实施缺省」的条目是 owner 不在时按已有裁定
> 定的，回来可逐条改。只在 owner 的 Mac 全绿后才合入 main。

## 1. owner 的 12 个回答（2026-10-09）

| # | 决定 |
|---|---|
| A1 | 只留首页「Start focus」按钮开始专注（按此刻状态选类型：识别为运动 → 运动，否则读书；会话中原地变「End focus」）；删掉单击画面开读书、双击开运动 |
| A2 | 专注计时不出数字：读书横线随时间填满一页、走动段挪「今天的路」标记、进度只用词（Just started / Halfway through / Almost done）；修订 D-UI-9 那一句 |
| A3 | 五个评分小人统一用于专注结束自评、分段自评、打卡、Live Activity；先用脚本生成的小人，画师人设出来后只换资产 |
| A4 | 首页身体年龄默认遮住（Tap to show）；设置里两个开关不变；详情页区间只写数值；去掉点小人看年龄 |
| A5 | 锈红 #9A3A2A 只用于「删除全部数据」 |
| A6 | 锁定卡的解锁先开付费墙（R-P6-8）；锁定时首页只画线稿（R-P5-B6） |
| A7 | 「Sign in with WHOOP」用墨色按钮、不放 WHOOP 标志；来自 WHOOP 的读数标「Data by WHOOP」 |
| A8 | 引导页码不带总数 |
| A9 | 坡度英文说法改用 resistance |
| A10 | 身体年龄校准期给最可能的预测：显示 AgeEngine 每周已算的中心值与区间，标「Early estimate」、置信刻痕一道；详情页列四道校准门满足了几道 |
| A11 | 回填历史：一句定性话 + 一条随回填填满的细横线，不出数字 |
| A12 | 深色版「Start focus」用描边 |

## 2. 硬规则的例外（一次列清）

交接说明只许「视图层 + 端口字段 + AppPresentation 纯函数」。A1、A4、A10、A11 与样稿本身越过这条线的地方，按下表做，其余一律不动：

| # | 例外 | 理由 |
|---|---|---|
| E1 | `FocusPort.startFocus()` 去掉类型参数（适配器调 `focus.start(kind: nil)`，与组件按钮同一规则）；`SceneScreenModel` 换成 `startFocus()` / `endFocus()`，删 `tap(_:onFigure:)`、待开始读书、年龄行三组成员 | A1、A4 |
| E2 | 删 AppCore `GestureArbiter`、`TapKind`、`SceneScreenFrame.showsAgeLine`、`AgeLineSpeech.announcement` 与 `SceneScreenFrame` 的 `pendingReadingStart` 参数，删 FocusSession 的 `FocusConstants.sitDownCancelWindow`（常量，不改引擎输出），连同各自的测试 | A1 不留待开始引信（D-UI-10 ⑵），这些在 A1、A4 后没有调用者 |
| E3 | `ScenePort.backfillProgress()` 替换 `backfillPhase()`；`ScenePort` 给出「最新快照是否未结算」；`SceneChrome.firstRun` 改为按「没有已结算快照」判 | A11；T36 之后首跑两句已不可达 |
| E4 | `InsightsPort.latestAgeWeekly()`（关闭身体年龄时为 nil）；`Package.swift` 让 AppPresentation 与它的测试显式依赖 AgeEngine | A10 |
| E5 | AppCore 新的只读访问器 `SceneService.todayDetail(at:)` → `ScenePort.todayDetail()`（今天的步数、5 分钟桶、按此刻步速推到睡前、步数上限、习惯就寝、预报的右端）——全部复用 `SceneInputsBuilder` 现有算出的量，测试钉住与 `PositionMapper` 的投影逐位相同 | 样稿「Today's road」与天气图 |
| E6 | 新的 `@Observable @MainActor HomeReadoutsModel`（AppPresentation）读 Insights / Scene / Experiment / HealthAccess / Settings 端口，供首页四条读数与四个详情页 | 现有模型都不读 `InsightsPort` |
| E7 | AppCore `MethodsContent` 文案：改掉讲点小人、单击开始、「校准中不显示」的段落与过时的 SRI 系数；加新的一节「身体年龄怎么算」（`MethodsTopic` 加一个 case） | A1、A4、A10；样稿 § 10 |
| E8 | WidgetCore `WidgetCopy` 加 Live Activity 的几句 | 样稿 Live Activity |
| E9 | SceneRendering 的 `SceneSymbols.selfRating` 在 Live Activity 一步之后没有调用者：同一提交删掉（只删符号，画面不变） | A3、无死代码 |
| E10 | 纯函数放在 `Sources/AppPresentation/Readouts/`，文件只 import 纯包（Foundation、VitalsCore、Insights、AgeEngine、SceneEngine、FocusSession），云端另搭探测包编译、跑它们的测试 | AppPresentation 只能在 Mac 上编，这样读数逻辑在云端就能验 |

## 3. D-UI-10：实施缺省（owner 不在时定，回来可改）

1. **设计系统分两处**：`Shared/Notebook/`（app 与 widget 都编：令牌、字体与字号、图标枚举与 `MarkImage`、评分小人条）与 `App/Notebook/`（只有 app 用的组件）。
   字体与图标资产放 `Shared/`（Live Activity 也要），两个 target 都注册字体。（交接说明原写 `App/Notebook/`、字体只进 app；Live Activity 用同一套小人与字体，只能放 `Shared/`。）
2. **不留 1.5 秒待开始引信**：按「Start focus」即开始（A1「保持极简、减少手动操作」）；类型在开始时由识别结果定，不再预告。
3. **年龄**：`hidesAgeLine` 保持原义——为真时首页没有身体年龄这一条（组件照旧隐藏年龄行）；默认值不改。首页的遮挡是每次进入首页的视图状态（默认遮住，Tap to show 显出，
   详情页「Hide on Home again」再遮上），不存盘；早期估计同样遮住。`bodyAgeOptOut` 为真时首页只有三条读数、没有身体年龄详情页。
4. **校准期的身体年龄图**：只画最新一份（「No age line yet」+ 早期估计的点与区间）；四道门逐条打勾。
5. **置信刻痕**只给坡度（`DailyReport` 的置信）与身体年龄早期估计（一道）；天气、今天的路、已出正式值的身体年龄不画。天气的「less sure after 6 PM」不做。
   (Amended 20 November 2026, Roger: no confidence marks or confidence words anywhere in the UI; the early estimate says "Early estimate" in words only. See D-UI-9's rules in `docs/specs/ui-design-decisions.md`.)
6. **天气标题**：「Clear / Cloudy / Rain until <时刻>」；没有下一次转变时「<天气> for the rest of the day」。
7. **身体年龄的标题**按 `BodyAgePresentation`（±4 年内说 on par，≥ 5 年才说 younger / older，R-P7-33），不照样稿写「3 yrs younger」；
   「What moves it」只写影响（helps / adds years / not counted），不写「neutral」，有血压读数时列上收缩压（no longer since AgeEngine 3.7.0, 2 November 2026: body age has no blood pressure row）。
8. **今天的路**的说明照实写（固定的步数台阶与睡眠不足 6 小时的起点扣减，不是「和你平常比」）。
9. **数据来源行**照实写：只戴 Apple Watch 的人屏上不出现 WHOOP；来自 WHOOP 的读数在详情页写「Data by WHOOP」。
10. **预报记分卡**用 `ForecastScorecardCopy` 的结论句（比坚持法好 / 不明显 / 不如 / 样本不够）。
11. **锁定首页**：线稿 + 整幅画是一个按钮「What's included in Longroad」开付费墙 + 锁定卡（解锁也开付费墙），没有读数与操作行；
    但进行中的专注照常显示会话条目与「End focus」（R-P6-9）。
12. **付费墙与试用一步**：试用按钮留在条款下面的正文里，不放固定底栏（App Store 3.1.1：大字号下底栏会盖住条款；UI 测试钉住「条款在按钮之上」）。
    购买完成照旧自动关；引导里「试用已开始」那一页不做。
13. **设置**仍是弹层；「You」仍是一页（巡览与测试的锚点不动）。夜间来源切换照旧用系统确认框。
14. **打卡**：记下后照旧收起（`CheckInTests`）；「标错了，删掉」做成一个小的钢笔链接。
15. **通知落点卡片**：不加送达时刻（不改 AppCore 类型），只写日期能从 id 推出的部分。
16. **Live Activity**：结束后不显示「Noted: Good」（ActivityKit 结束后内容冻结）；走动段保留分段自评按钮，画成五个小人。
17. **引导**：沿用 `TourPage` 的示例（陡坡、下雨、读书），说明文字按示例改；天空一页说「next few hours」（`onboarding.tour.*` 不许数字）；
    第三页改为「Start focus, then take a walk」；页码只写「page N」、刻痕只画走过的；WHOOP 的开发者凭据表单（正式版本来的连接方式）按本系统设计
    （字段行、Reddit Mono 输入、钢笔下划线、「Connect WHOOP」在页脚）；「connected」不带时刻。
18. **字串**：英文一律句首大写（sentence case，整个目录一次改）；读数区新开键前缀 `home.` 与 `detail.`（允许数字，数字一律占位符，
    来源中立规则一并覆盖）；`scene.` 等原有前缀仍不许数字。R-P6-4「旁白不读度量数字」的适用范围同样收窄到画面本身。
    例外：App Intents 的英文句子键与 Siri 短语、`InfoPlist.xcstrings`、组件库里的组件名照 Apple 的标题式大写不改（Shortcuts / Siri / 系统的元数据，
    改意图的键会断元数据抽取）；句中的 Apple 与 WHOOP 功能名、产品名「Longroad Unlock」、StoreKit 商品名照旧；隐私政策（须与 `docs/privacy-policy.md`
    逐字相同，仍写 Delete All Data / How I Feel 与标题式的节名，待 owner 两边一起改）也照旧——与 `ui-design-decisions.md` 的 D-UI-10 一致。（第 1b 步做完：目录 123 个键；读数区只有 `detail.source.*` 可以点名 WHOOP，守门 `ReadoutCatalogTests` 与 `tools/strings.py`。）
19. **图标**：`check` 取引导 / 设置样稿那一版（seed 331），`walk` / `run` 取专注样稿的主角；`arrow-hill` 不做。
20. **深色**：锈红与 `--edge` 按同色相另配、过 4.5:1；深色的主按钮除「Start focus」描边外都是实心。
    第 1b 步定的值（令牌表 `tools/notebook-icons/tokens.json`，推导写在各令牌的 `why`、摘要在 D-UI-10）：锈红夜里 `#D29389`（同色相、降饱和度，夜弹层上 5.6:1），
    `--edge` 夜里是夜里 `ink-3` 的 .8（夜纸上 4.0:1，非文字 ≥ 3:1）；「增强对比度」把 `ink-3` 抬到 `ink-2`、`edge` 抬到不透明。
21. **截图巡览与无障碍审计**加深色的首页与一个详情页；读数条目与今天一行一律可折行，不单行截断（审计的伪语言一轮会抓截断）。
22. **UI 测试的数据**：DEBUG 专用的样例 Insights 来源（只在 `-DVUITest` 下装上，发布构建里没有，`tools/check-release-harness.sh` 加查它的名字），
    让截图与审计看得到读数而不是「not yet」。实施时扩为也答画面快照、未结算标志、回填进度、今天的步数细节与预报记分卡（`UITestReadouts`）：
    T36 之后前台刷新即使没有结算也写快照，库里的夹具留不住。
23. **A2 的边界**：「then walk 5 min」是计划不是计时、结束弹层的事实行是读数，都可出数字。
24. **A1 的边界**：「HealthKit 有进行中锻炼」别的 app 的锻炼读不到，按识别结果定；规格 10.5 记一句。

## 4. 统一的命名

| 东西 | 名字 |
|---|---|
| 开始 / 结束按钮 | 一个视图；空闲时标识 `scene.startFocusButton`、会话中 `focus.endButton`；键 `focus.start`「Start focus」与 `focus.end`「End focus」；删 `scene.action.*` |
| 四条读数 | 标识 `scene.entry.{slope,weather,bodyAge,road}`，身体年龄显出 `scene.bodyAgeReveal` |
| 详情页 | `detail.sheet`、`detail.close`、`detail.{slope,weather,bodyAge,road}`、`detail.calibrationGate.<key>` |
| 引导页码 | 键 `onboarding.page %lld`「page %lld」（第 6 步起值是「Page %lld」：英文句首大写定成守门，见 D-UI-10），标识仍 `onboarding.progressDots` |
| 试用条款 | 一个 `TrialTerms` 组件，带 `paywall.terms` 与 `paywall.price` 标识，付费墙与引导共用 |
| 端口 | `InsightsPort.latestAgeWeekly()`、`ScenePort.backfillProgress()`、`ScenePort.todayDetail()`、`FocusPort.startFocus()` |
| 纯函数 | `Sources/AppPresentation/Readouts/`：`TodayReport`、`SlopeReadout`、`WeatherReadout`、`BodyAgeFigures`、`EarlyBodyAgeEstimate`、`CalibrationChecklist`、`BackfillFill`、`ConfidenceTally`（removed 20 November 2026）、`DataSourceRows`、`MicroMarkDomain`、`SleepWindow`、`WeekIndexDate`、`TodayLineLabel`、`HomeLayout`；`Focus/`：`SessionEndFacts`、`FocusPanelState.nextWalkMinutes`；`Paywall/`：`TrialDates` |

## 5. 步骤

每步若干个提交，提交信息中文（`feat(app): …（D-UI-9）`），每步结束可编译、可运行、不留半新半旧的屏；被取代的旧视图与样式件在同一提交删掉。

| 步 | 内容 | 删掉的旧件 | 云端能验的 |
|---|---|---|---|
| 0 | 本计划、D-UI-10、调研地图入库；`progress.md` 记一行 | — | — |
| 1a | `tools/notebook-icons/`（一个笔压模型、一个生成器、`--check` 与 `--verify-mocks`）→ `Shared/Notebook.xcassets`；四种字体与各自的 OFL 许可进 `Shared/Fonts/`，两个 target 的 Info.plist 注册；`NotebookFont`（`Font.custom(_:size:relativeTo:)`）与 `NotebookMark`；源码守门加 `Shared/` 与字体文件的豁免；新测试 `NotebookMarkCatalogTests`、`NotebookFontTests`；`linux-check` 跑 `--check` | — | 生成器逐字节、字体 PostScript 名、守门 |
| 1b | 令牌（浅、深）与通用组件：页面底纹与页边栏、读数条目、详情页框、置信刻痕、斜线阴影、铅笔圈、按钮（实心、描边、钢笔链接、锈红）、横线行、索引卡、页脚；`#Preview` | — | 守门 |
| 1c | 端口 E3–E5（E1、E2 随第 2 步），`HomeReadoutsModel`，`Readouts/` 纯函数与测试，假端口，DEBUG 样例数据来源与新的启动场景 | `GestureArbiter`、`TapKind` 等（E2） | 纯函数在探测包里编、跑 |
| 2 | 首页：画（胶带固定）+ 今天一行（含回填细线）+ 四条读数 + 开始 / 结束按钮 + 会话条目 + 四个详情页 + 首跑、校准中、只戴 Apple Watch、锁定四种状态 | `SceneChromeLine`、`BottomLinks`、`FigureHitArea`、`AgeLineOverlay`、`SettingsButton`、`SessionPanel`、`SegmentRatingStrip`、`LockedOverlay` 与相关守门豁免 | 字串守门 |
| 3 | 专注结束弹层（半高详情页）、分段自评、打卡（高弹层）、通知落点索引卡、五个评分小人 | `SessionEndSheet`、`RatingFaces`、`CheckInSheet` 旧版、`NotificationLandingCard` 旧版 | 字串守门 |
| 4 | 付费墙、试用条款、设置（各页）、走动节奏表、数据页与锈红删除弹层、方法页（含新 § 10 与记分卡结论） | `App/Paywall/*`、`App/Settings/*`、`App/Methods/*` 旧版 | `MethodsContentTests`、字串守门 |
| 5 | 引导（复用第 4 步的连接、健康、档案、地区、条款组件） | `App/Onboarding/*` 旧版、`OnboardingHeader`、`OnboardingProgressDots` | `OnboardingCatalogTests` |
| 6 | Live Activity 与灵动岛；深色巡览与审计；`App/Chrome/` 里被取代的全部删掉（`ChromeColors`、`ChromeMetrics`、`FloatingGlassControl`、`SectionCaption`、`FootnoteText`…）；规格、D-UI-9、阶段 6 计划的裁定、README 同步 | 旧 Live Activity 视图、`SceneSymbols.selfRating` | 全部守门、Linux 全量 |
| 7 | 验证：Linux 全量与探测包；多路静态编译审查（每条发现另一路反驳）；推送；Mac 一轮 | — | — |

## 6. 验证

- **云端**：`tools/linux-check/run.sh`（字串、字体、图标、动态字体与来源中立守门，纯包）；`Readouts/` 纯函数的探测包；`tools/notebook-icons/build.py --check`。
- **静态审查**：只能在 Mac 上编的部分（App、Widget、Shared、AppPresentation、AppCore 的改动）按区域派审查员逐行对声明，每条发现另派一路试图反驳；
  SwiftUI 的长表达式拆成显式类型的小视图（类型检查超时会让整个 target 编不过）。
- **owner 的 Mac**：`cd ~/Longroad && git pull && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow`。看：全量测试、app 与 widget 零警告
  （新资产与字体第一次过 actool）、UI 测试全过、`docs/ui-screenshots/` 里的新截图与样稿逐屏对照。第一轮很可能有编译错误，按推回的提交信息修、再跑。
