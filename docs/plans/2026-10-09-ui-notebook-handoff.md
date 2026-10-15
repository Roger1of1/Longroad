# Field Notebook UI 实施交接

> 2026-10-09，设计讨论会话写给实施会话。目标：把 app 的灰盒 UI（阶段 6）**整体替换**为 owner 定稿的 Field Notebook 风格，结构保持干净——替换，不并存。
> 设计依据：决定 [docs/specs/ui-design-decisions.md](../specs/ui-design-decisions.md)（D-UI-1…9）、样稿 [docs/specs/ui-mocks/](../specs/ui-mocks/index.html)、元素与算法 [docs/specs/ui-scene-elements.md](../specs/ui-scene-elements.md)。

## 1. 先读

1. 仓库根目录 `CLAUDE.md` 与 `docs/progress.md`（交接纪律、提交格式、Mac 验证方式）。
2. `docs/specs/ui-design-decisions.md` 的 D-UI-8（app 内画面之外出具体数值，点开有介绍；默认英文、保留简体中文）与 D-UI-9（Field Notebook 的全部规则）。
3. 样稿，用浏览器打开 `docs/specs/ui-mocks/index.html`（五个标签）：
   - `field-notebook.html` 首页与四个详情页（坡度、天气、身体年龄、今天的路）——**owner 定稿，按原样实现**；
   - `focus-and-feeling.html` 专注全流程、分段自评、专注结束、打卡、通知落点卡片、Live Activity 与灵动岛；
   - `first-launch.html` 引导；
   - `unlock-settings-methods.html` 付费墙、锁定、设置、走动节奏表、数据页、方法页；
   - `night-and-home-states.html` 深色令牌与深色首页 / 详情页、首页四种状态（首次运行、年龄校准中、陡坡加雨、只戴 Apple Watch）。
   每页末尾的「How this extends the system」列出了新增组件与图标；样稿的 `:root` 是颜色与字体令牌的原始值（深色在 night 页）。
4. `docs/specs/ui-scene-elements.md`：每个读数背后是什么、缺数据时怎么画。

## 2. 结构规则（保持干净）

- **替换，不并存**：每重做一屏，同一提交删掉被取代的旧视图与旧样式件；不留开关、不留 legacy 分支、不留没人用的组件。收口时 `tools/ui-strings-legacy.txt` 为空、全仓没有死键。
- **设计系统集中一处**：新建 `App/Notebook/`，只放令牌（浅 / 深）、字体与字号（`Font.custom(_:size:relativeTo:)`，跟随动态字体）、图标、通用组件（页面底纹与页边栏、读数条目、详情页、置信刻痕、斜线阴影、铅笔圈、按钮、横线行）。`App/Chrome/` 里被它取代的（`ChromeColors`、`ChromeMetrics`、`FloatingGlassControl`、`SectionCaption` 等）删掉；`AccessibilityID` 保留（可挪进 `App/Notebook/`，标识符的值不改）。阶段 6 计划 R-P6-5 的玻璃用量随之作废，系统弹层照常。
- **只换视图层**：`Sources/AppPresentation` 的视图模型与端口、`AppCore`、各引擎不动。读数与详情页只读现有端口——`InsightsPort`（报告、序列、周报、关联、一致率）、`ScenePort`、`ExperimentStatusPort` 等。缺字段时先在端口加字段，判定写成 `AppPresentation` 里的纯函数并单测；不新造算法、不改任何数。
- **画不动**：首页画区域继续用现有 `SceneView` / `SceneRendererRegistry`。手绘美术与动画在另一条线（D-UI-3…7、`docs/plans/2026-10-08-ui-animation-plan.md`），本任务不碰 `Sources/SceneRendering`。组件（Widget）画面不改；Live Activity 与灵动岛最后一步按样稿改。（2026-10-15 记：组件上点小人的年龄行照旧保留，只在 app 内取消，D-UI-10 第 3、4 条。）
- **图标只有一个来源**：样稿里的图标是脚本生成的 SVG 路径（`docs/specs/ui-mocks/src/*/`，笔压模型在 `strokes.py`）。把生成脚本收进 `tools/notebook-icons/`，导出为资产目录里的矢量图（模板渲染），导出的文件不手改。
- **字体**：Alegreya Sans、Alegreya Sans SC、Reddit Mono、Reenie Beanie 随 app 打包（核对 OFL 许可并随附许可文件），只注册在 app target。（**修订（D-UI-10 第 1 条）**：Live Activity 用同一套字体与小人，字体与记号放 `Shared/`、两个 target 都注册。）
- **文案**：一律走 String Catalog 语义键（`tools/strings.py`），en 值取样稿原文，zh-Hans 同步翻译；样稿里的示例数据不进文案。
- **测试与无障碍**：保留现有 `AccessibilityID`（UI 测试认它们）与旁白规则（R-P6-4）；截图巡览（`UITests/ScreenshotTourTests`）按新屏更新；无障碍审计不新增排除项。

## 3. 开工前要问 Roger 的未决问题（带推荐缺省）——已答（2026-10-09，D-UI-10）

样稿评审提出、尚未定的。推荐缺省优先沿用已有裁定（Roger：新定义建立在已有定义之上）。Roger 2026-10-09 逐条答了（最后一栏，与推荐缺省不同的是第 1、4、9、10、11 条）；推荐缺省一栏留作记录。

| # | 问题 | 推荐缺省 | Roger 的回答 |
|---|---|---|---|
| 1 | 专注怎么开始：首页「Start focus」按钮，还是现有的单击画面开读书、双击开运动 | 保留按钮与单击画面；按钮按此刻状态选类型（同组件按钮）；去掉双击 | A1：只留「Start focus」按钮（按此刻状态选类型，会话中原地变「End focus」）；删单击画面开读书、双击开运动 |
| 2 | 专注计时出不出数字（D-UI-9 写了 Reddit Mono 计时，规格 10.5 / 10.6 是不出数字） | 不出数字，只用横线随时间填满；修订 D-UI-9 这一句 | A2：不出数字；读书横线填满一页、走动段挪「今天的路」标记、进度只用词 |
| 3 | 五个评分小人统一用于专注自评、分段自评、打卡 | 统一；画师人设出来后按人设重画 | A3：统一（结束自评、分段自评、打卡、Live Activity）；先用脚本生成的小人，人设出来后只换资产 |
| 4 | 首页身体年龄默认隐藏（Tap to show）与设置里两个开关；详情页「About 2 yrs either way」 | 默认隐藏；设置保留「关闭身体年龄」与「首页显示」两义；区间只写数值（35–39），不写 about | A4：默认遮住（Tap to show）；两个开关不变；详情页区间只写数值；去掉点小人看年龄 |
| 5 | 删除全部数据用新增的锈红 #9A3A2A | 采纳，只此一处 | A5：只用于「删除全部数据」 |
| 6 | 锁定卡上的解锁直接进购买，还是先开付费墙；锁定时首页画什么 | 先开付费墙（R-P6-8 单一购买路径）；只画线稿，不画上次的场景（R-P5-B6） | A6：先开付费墙；锁定时只画线稿 |
| 7 | 「Sign in with WHOOP」按钮要不要用 WHOOP 品牌样式 | 先查 WHOOP 合作方品牌规范；无硬性要求则用本系统的墨色按钮、不放 WHOOP 标志 | A7：墨色按钮、不放 WHOOP 标志；来自 WHOOP 的读数标「Data by WHOOP」 |
| 8 | 引导页码带不带总数（重复步数页是条件页） | 不带总数 | A8：不带总数 |
| 9 | 坡度的说法用 effort 还是 resistance | 沿用已发布英文文案的 effort | A9：resistance |
| 10 | 年龄校准中显示剩余时间（about 3 more weeks） | 不加新规则，显示已满足的条件数（2 of 4 checks） | A10：给早期估计（中心值与区间，标 Early estimate、一道刻痕），详情页列四道门满足了几道 |
| 11 | 回填历史显示天数进度 | 按 R-P6-24 只给一句定性话，不给进度与数字 | A11：一句定性话 + 一条随回填填满的细横线，不出数字 |
| 12 | 深色版「Start focus」实心还是描边 | 描边，让画保持主角 | A12：描边 |

## 4. 分步与验收

0. **计划**：在 `docs/plans/` 写实施计划（任务、动到的文件、测试名），问完第 3 节，给 Roger 过目再动手；`docs/progress.md` 记一行。（2026-10-09 问完，计划是 `2026-10-10-ui-notebook-implementation.md`；Roger 授权不等过目、一口气做完。）
1. **地基**：`App/Notebook/`（令牌浅深、字体字号、图标管线、通用组件与预览）。
2. **首页**：画 + 今天一行 + 四条读数 + 四个详情页（接端口）+ 首次运行、校准中、只戴 Apple Watch、锁定四种状态。
3. **专注与感觉**：专注全流程、分段自评、结束页、打卡、通知落点卡片。
4. **引导**八步。
5. **付费墙、锁定、设置、方法页**。
6. **收口**：深色、Live Activity 与灵动岛、本地化、截图巡览、无障碍审计、删光旧件。
7. **验证与合入**：纯逻辑包先在云端 `tools/linux-check/run.sh` 过；app 由 Roger 在 Mac 上跑 `tools/mac-close-out.sh`（全量测试、app 与 widget 零警告、UI 测试全过）；新截图与样稿逐屏并排给 Roger 看；按 `CLAUDE.md` 更新 `progress.md` 并合入。

每一步一个或几个提交，提交信息中文（`feat(app): …（D-UI-9）`）；每步完成都可编译、可运行，不留半新半旧的屏。
