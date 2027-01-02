# UI 设计决定记录

> 与 owner Roger 的 UI 设计讨论（分支 `claude/ui-design-discussion`，2026-10-07 起）。每条：问题、Roger 的决定、理由、影响。
> 实现由另一个会话按本文件去做；本文件与规格冲突处，以本文件较新的条目为准，规格在实现时同步。

## D-UI-1 美术的参照作品（2026-10-07）

- **问题**：10.8 节定了「日本插画海报」的方向，但 Roger 心里的画面一直落不到纸上；10.6 节的卡通色板与 10.8 互相矛盾。需要一个能指着说「就是这个」的参照。
- **Roger 的决定**：以游戏 **Old Man's Journey**（Broken Rules，2017）为最理想的参照——**人物的造型**与**背景的画风和刻画**都按它的方向走。
- **理由**：侧视角、人沿着层层山坡走一条长路，与「坡是主对角线、人在线上」的构图和 Longroad 的题意一致；人物背包、拄杖的造型与 10.2 节体型轴的背包与拄杖天然对上；画风安静、不靠文字讲故事，合「看一眼就懂」。
- **只借风格，不复制资产**：人物、场景按这个方向重新画，不描摹、不取用原作素材。
- **影响**：规格 10.8（调子与人物两条按此改写，待后续条目定细节）；10.6 的卡通色板作废（配色令牌待重定）；阶段 6 计划 R-P6-6 的美术接缝不变。
- **待定**：与原作相冲突的几处（主角是老人 vs「体型只表达差值、避免老头式冒犯」；横屏宽景 vs 竖屏与小组件；原作偏慢 vs「画面偏静」的修正意见），见后续条目。

## D-UI-2 最终画面由人来画，不用代码画（2026-10-07）

- **问题**：用代码实时画的山坡场景（风格实验室第一版，HTML canvas）能不能作为最终美术的路线，或至少逼近 Old Man's Journey 的观感。
- **Roger 的决定**：不能。代码画的人物「太粗糙」，草地不像草地，背景有「AI 塑料感」，与原作的画风和手绘精细度完全搭不上。最终画面要有风格、要像人做的。
- **理由**：画面是 app 最大的卖点；几何图形加纸纹到不了手绘的笔触、形体与细节层次（10.8 节原本就写了「这种风格不能用几何图形拼出来」）。
- **影响**：
  - 规格 10.2「参数化矢量人物、SwiftUI `Canvas` + `Path` 描边 2.5 pt」与 10.6 的卡通色板不再是最终画法，只保留数据映射（坡度、天气、位置、体型、精神头、姿态各自对应什么）。
  - 风格实验室（代码原型）降级为只定交互与动效节奏的工具，不再用来评判画风。
  - 阶段 6 计划 R-P6-6 的美术接缝不变：最终渲染器换进 `SceneRendererRegistry`，屏幕不改。
- **待定**：由谁画、用什么工具与运行时、预算与排期，正在调研（下一条）。

## D-UI-3 由同学主笔，分层背景加人物切件（2026-10-07）

- **问题**：没有外包预算，Roger 自己不会画，最终画面由谁画、画多少。
- **Roger 的决定**：找学美术的同学来画；先给画师一份不讲技术的合作说明（[Longroad 美术合作说明](https://claude.ai/code/artifact/d4c23a09-4d0d-49c3-a55c-43db53e30234)，仓库副本 [docs/artifacts/art-collaboration.md](../artifacts/art-collaboration.md)），由画师试稿起步。
- **分工**：同学主笔（只用一人，保证风格统一）；Roger 当美术指导（挑人、看稿）；AI 代理当技术美术（需求说明、模板、接入渲染、动起来、组件静帧）。
- **压缩资产量**（取代规格 10.8「资产形式」里约 24 + 4 + 25 + 4 + 25 张的估计）：
  - 背景只画一套分层：白天与黄昏两张天空、太阳、4–6 朵云（含下雨云）、3–4 层远山、2–3 条雾、草坡纹理、坡沿线、小路、岩石、5–6 簇草。天气的雨丝与坡面变沉由程序做。
  - 四档坡度由程序按角度裁同一块草坡纹理（0°、5°、11°、18°），不分别画。
  - 人物画成约 14 块切件，加 3 个背包、围巾、书、头巾、手杖、约 5 个手脚替换形、5 张姿势参考图；体型五档与精神头四档由程序转动切件表达，不画多套。
  - 组件不另画：app 用同一套画渲染静帧。
- **流程**：试稿一张（缓坡、晴、走路，竖版 1320 × 2868 像素，分层，先交铅笔小稿）→ 整套背景 → 人物；分阶段付费，约定修改轮数；画师承诺不用 AI，app「关于」页署名，画只给 Longroad 用、可进画师作品集。
- **影响**：规格 10.2「骨架与实现」（改为手绘切件 + 代码骨骼，五套骨架共享关节命名的设计保留）、10.8「资产形式」；阶段 6 计划 R-P6-6 的渲染器接缝承接新渲染器。
- **待定**：骨骼放在代码里（推荐，不依赖任何人会动画软件）还是 Rive / Spine 编辑器（要看同学是不是学动画的）；同学人选与试稿结果。

## D-UI-4 动画要丝滑，绑定全部由代码做（2026-10-08）

- **问题**：人物动画要多流畅；骨骼与变形放在代码里，还是走 Rive / Spine 编辑器（D-UI-3 的待定项）。
- **Roger 的决定**：
  - 动画要**丝滑流畅**，宁可多花时间。
  - 没有额外的动画或绑定人才：骨骼、动作、次级运动、网格变形**全部由代码（AI 代理）做**，不用 Rive / Spine 编辑器，也不另请绑定师。
  - 在现有条件下选一种代码最擅长、能做到业界顶尖的风格；画师按代理给的构思与规格去画。
- **理由**：画师非技术背景，不会动画软件；代理不会操作图形界面编辑器。代码能做到的是逐帧连续的骨骼运动、动作曲线、两节腿 IK、弹簧次级运动与网格变形（SpriteKit `SKWarpGeometryGrid` 或 Metal 着色器），丝滑主要取决于这些，而不取决于逐帧张数。
- **影响**：
  - 调研报告第 5 节修订 4 的「一拍二、约 12 fps」作废：人物主动作按屏幕刷新率（60 / 120 帧）连续播放。
  - 同节「升级 B：Spine 网格变形加物理、另请绑定师」作废；网格变形与物理改由代码做，列入后续档位。「升级 A：下半身逐帧」不再是默认退路（与丝滑相冲），是否保留待人物风格定后再议。
  - 「走路循环试验关」保留，判的是动作手感；由代理出版本、Roger 真机看、反复迭代。
  - 规格 10.2「骨架与实现」：关节、关键帧仍沿用 12 关节命名；渲染改为位图零件 + 代码骨骼（D-UI-3 已定）。阶段 6 计划 R-P6-6 接缝不变。
- **待定**：人物采用哪种风格才能在代码绑定下做到顶尖（下一条）；对画师的绘制规格。

## D-UI-5 人物要有细节，否决纸剪影（2026-10-08）

- **问题**：为了让代码绑定做到顶尖，代理提议人物走「纸剪影」（平涂色面、内部少线、明暗由代码打光）。
- **Roger 的决定**：否决。纸剪影没有细节，不合 Old Man's Journey 的风格；人物要保留手绘细节（轮廓线、衣褶、体积、上色笔触）。
- **画师的现有风格**（Roger 给的作品截图）：iPad 绘制的动漫同人插画，比例写实，线条自信、有轻重和排线，上色是带纹理笔刷的柔和渐变，手部结构扎实，光感偏暖。线条与上色功底可以直接用；动漫的标志（大眼、发丝、脸部刻画）在本项目里本来就不画（不画脸、戴帽子）。
- **影响**：技术路线改为「带细节的手绘零件 + 代码网格变形」，细节靠网格跟着弯，而不是靠少画来回避；对画师的绘制规格（明暗怎么画、细节放哪、线稿怎么分层）待下一条定。D-UI-4 的丝滑要求与「全部由代码绑定」不变。
- **待定**：具体的目标风格与参照作品；画师的绘制规格。

## D-UI-6 目标风格：Old Man's Journey 的画面，手绘零件加网格变形（2026-10-08）

- **问题**：否决纸剪影（D-UI-5）之后，人物的目标风格与技术路线。
- **Roger 的决定**：人物造型与画面按 Old Man's Journey 走，用画师自己的线条与柔和上色来画；技术上走「带细节的手绘零件 + 代码网格变形」（Child of Light 一路，凭记忆，待核实）。动作要比原作更顺（有评测说原作动画「不算流畅」）。
- **理由**：保住 Roger 要的细节；用上画师现成的线条与上色功底；丝滑由代码的动作曲线、IK、弹簧次级运动与网格变形兜底，不需要另请人。
- **画师要收的**：线条更轻、更断续，往铅笔感靠；上色往水彩湿边走；不画脸、戴帽子，动漫标志自然去掉。
- **影响**：对画师的绘制规格与分步实施写进实施说明书 [ui-animation-plan.md](../plans/2026-10-08-ui-animation-plan.md)。

## D-UI-7 取消眼睛亮度 ε；Old Man's Journey 只作参照（2026-10-08）

- **问题**：人物不画脸以后，精神头的「眼睛亮度 ε」（规格 10.2 精神头表）没有载体；代理提议改成帽檐下的一点微光。另外，D-UI-6 的「按 Old Man's Journey 走」要照搬到什么程度。
- **Roger 的决定**：
  - 不要眼睛光，也不要替身。精神头只靠头部仰角、抬脚高度、步频表达。
  - Old Man's Journey 是参照，不是照搬：借它的造型方向与画面气质，人物和动作按我们自己的需要定（例如动作走手绘零件加代码变形，而不是原作的逐帧）。
- **影响**：
  - 规格 10.2 精神头表的 ε 列与「ε 是眼睛高光的不透明度」一句作废；`Spirit.eyeBrightness` 在渲染里不再使用，字段去留由实施会话按「不改编码就不动」处理并同步规格。
  - D-UI-6 的「按 Old Man's Journey 走」读作「参照」。
  - 实施说明书第 8 节第 1 条结清；动作灰模去掉帽檐下的微光。

## D-UI-8 app 内的画面要比组件多一层：每个画面元素配上它的具体数值（2026-10-09）

- **问题**：app 屏现在只是把组件的画放大（规格 10.6「打开 app 只有这一屏」、R-P7-1「数字只在详情层」），灰盒外框粗糙、太复杂。
- **Roger 的决定**：
  - app 里的画面不能和组件一样「只是一张画」：app 要给出组件画面背后的**具体数值**——每个画面元素（坡度、天气、身体年龄、今天走到哪等）配一个量化读数；**点进数字**有具体的介绍。
  - 同时保持简洁，不是只摆几个数字：图标和细节要有**自己的风格**、经过打磨。
  - UI 全英文。
- **理由**：组件负责「一眼」，app 负责「为什么」；Roger 要用户惊叹预测准，数值与解释是证据。
- **影响**：
  - 修订规格 10.6「无数字原则」与 R-P7-1 的适用范围：**组件与 app 屏上的画**仍不出度量数字；**app 屏画面之外**的读数区出数字（数据取 Insights 的 `DailyReport` 等现有详情层契约，见 [ui-scene-elements.md](ui-scene-elements.md)）。这一条是对已有定义的**修订**，不是新增数据。
  - 阶段 6 的场景屏（T9）与外框要按新的版式重做；具体版式、图标风格待定（下一条）。
- **语言**（Roger 2026-10-09 补）：「全英文」= 默认英文；设计稿一律英文；简体中文本地化保留为第二语言（规格 11.8 不变）。
- **待定**：版式与视觉风格方向。
- **10 November 2026 (LP4 Step C, LP4-D7 at its default):** the figure's spirit gets its readout, a fifth Notes entry
  "Energy" after the weather (idle only, like the slope) with its own page: the band in words, "Noted 2:40 PM" for an answer or
  "Estimated" for the body's prediction, until when it holds, and on a strain day that the figure is kept steady. No number is
  shown for the answer and the measure is `privacySensitive`. The summary line under the verdict is unchanged.

## D-UI-9 app 外框风格定为 A「Field Notebook」（2026-10-09）

- **问题**：D-UI-8 之后，app 内（画面之外的读数、详情页、图标）用哪种风格。三个英文方向的样稿：A Field Notebook、B Trail Markers、C Station Stamps（[样稿页](https://claude.ai/artifact/D61DTA8ud54PUmM17x2Q6e)，仓库副本 [docs/artifacts/home-directions/](../artifacts/home-directions/index.html)）。
- **Roger 的决定**：用 A，**按样稿原样**（「所有的都挺理想」）；代理提议的「减掉格线、胶带、手写」不采纳。暂定，后续可再调。
- **A 的规则**（样稿第「Design rules」节，原文英文）：
  - 字体：Alegreya Sans 正文（句中用旧式数字）；Reddit Mono Light 所有量出来的数值（零不带斜杠，读起来像记录不像代码）；Alegreya Sans SC 条目标签；Reenie Beanie 手写批注，每屏至多两处，不承载必须读懂的信息。字体都来自 Google Fonts，内置进 app 前核对许可。
  - 颜色：石墨墨色字，冷调笔记纸（不是奶油色），杏色双页边线；钢笔蓝只标「能点的」或「app 替你标的」；数据色块取自画面：晴 = 杏、多云 = 淡紫、雨 = 灰蓝；珊瑚只在画里的人身上，外框不用。令牌见样稿 `:root`。（2026-10-09 补，D-UI-10：锈红 #9A3A2A 只用于「删除全部数据」，深色另配同色相、对比够的值；深色「Start focus」用描边。实施后令牌的唯一来源是 `tools/notebook-icons/tokens.json`。）
  - 图标：32 格网格上画成填色形状（不是描边），落笔约 1.8、收笔约 0.5 的笔压；圆形收笔略过头；每个图标至多一个实心点，不填色、不打阴影；24 pt 与 72 pt 同一粗细。由脚本生成（`field-notebook-src/strokes.py`、`build.py`），脚本是设计系统的一部分。
  - 读数条目：每个读数是一条带日期的记录，四部分固定——小型大写标签加记录时刻、一句白话、量值行（数值、微缩图、上下文）、箭头；三列对齐。微缩图就是详情页图表的缩影。
  - 细节：淡印方格；图标挂在页边栏；一条胶带固定画；今天的档位用铅笔圈；斜线阴影表示「你平常的范围」或「已隐藏」；置信用三道计数刻痕加一个词，不用彩色徽章；数据是印刷体，只有「人做的记号」是墨水手绘。（Amended 20 November 2026, Roger, on the confidence tally and its words: "直接删掉把握大小这个说法，用户要确定性" (delete the notion of how sure the app is; users want certainty). The three marks and the words High / Medium / Low confidence are gone from the UI, with D-UI-10 item 5 (implementation plan, section 2). The engine's confidence still decides the slope's display rule: low confidence holds flat or uphill at gentle, and the Recovery page says so without the word ("There isn't enough data yet, so the slope holds at gentle."). The body age's early estimate keeps its two words, "Early estimate" / "早期估计", without the mark, as a quiet label: Roger agreed that a number that will change later must say so.）
  - 其他屏：专注 = 一张干净的方格纸，页边放打开的书；**计时是形状、不出数字**（读书 = 一页横线随时间填满；走动段 = 「今天的路」上的标记挪向书；运动 = 一条没有终点记号的小径），进度只用词（Just started / Halfway through / Almost done，旁白同词；amended 28 November 2026, Roger, the UI text audit's L13: in the app's session card the words are no longer printed, the filling shape is the progress, and they are the shape's VoiceOver value, "Reading progress, Halfway through"; the Live Activity is unchanged）；打卡 = 五个评分小人（感觉）+ 五个小方框（精力）+「身体不适」一行；设置 = 页边图标加横线行，不用系统灰色分组列表；组件仍只放画。（2026-10-09 Roger 答实施交接第 2、3 问修订，D-UI-10：原「计时用 Reddit Mono Light」「一条横线加三个答案」作废；规格 10.5 / 10.6 本来就不出计时数字。）
- **影响**：阶段 6 的场景屏（T9）、专注（T10）、打卡、设置（T6–T8）、方法页（T12）的外观按 A 重做；样稿与图标脚本存于 `ui-mocks/field-notebook.html`、`ui-mocks/src/home/`。规格 10.6「app 屏」节与阶段 6 计划 R-P6-5（Liquid Glass 用量）待实施时同步。（2026-10-15 实施第 6 步已同步：规格第 1、3、6.4、10.2、10.5、10.6、10.7、14 节，阶段 6 计划 R-P6-4、R-P6-5、R-P6-9、R-P6-22、R-P6-24 等标了作废 / 修订。）
- **待定**（2026-10-09 已结）：深色版见 `ui-mocks/night-and-home-states.html`，样稿没有的深色值按 D-UI-10 第 20 条推出；身体年龄首页默认隐藏已定（D-UI-10，A4）；其余各屏样稿已出（`ui-mocks/`）。

## D-UI-10 实施前的 12 个回答与实施缺省（2026-10-09 / 10）

- **Roger 的 12 个回答**（交接说明第 3 节，2026-10-09）：只留「Start focus」按钮开始专注、删单击 / 双击；计时不出数字（修订本文件 D-UI-9「计时用 Reddit Mono」一句）；
  五个评分小人统一；首页身体年龄默认遮住、两个开关不变、去掉点小人看年龄；锈红只用于删除全部数据；锁定先开付费墙、只画线稿；WHOOP 按钮用墨色、不放标志，
  WHOOP 的读数标来源；引导页码不带总数；坡度说 resistance；校准期给早期估计（中心值与区间、四道门）；回填一句话加细线；深色「Start focus」描边。
- **A2 and the end sheet, amended 28 November 2026** (Roger, after the before and after mockups of the UI text audit, L13 and
  L14; his words: "首先那个开始专注的现在就挺好，然后那个就是专注结束页专注时的进度，这个 UI 做的还是有点，就是有点令人困惑……但是专注功能不是我们的主推功能，我们主推是动画，所以也不用改太多。那目前这样的话就就先改吧"): on the session card the progress word is the timer shape's VoiceOver value only, and the next step
  stands alone under the shape ("Then walk 5 min", no leading "·"); on the session-end sheet the cost sentence ("Sat 95 min, HR a
  bit high, fast drop after walks") and the caption "What this session cost your body. It isn't a score." are gone, and the
  three facts open the card (the sheet's "Focus ended" label and times are its heading for VoiceOver). The cost sentence is
  still computed (spec 10.5) and still ends the Live Activity. Nothing else in focus changes: "Start focus" and its first-use
  lines stay (L3; the button's words until 25 December 2026, D-UI-25 item 7). (Since 25 December 2026 the sheet opens with one
  sentence again, how long the session was, and the facts are behind "See the numbers": D-UI-28.)
- **实施缺省**（Roger 外出时授权一口气做完，按已有裁定定的 24 条，回来可逐条改）与对「只换视图层」的 10 个例外：见
  [Field Notebook UI 实施计划](../plans/2026-10-10-ui-notebook-implementation.md) 第 2、3 节。
- **第 18 条（英文一律 sentence case）的例外**：App Intents 的英文句子键与 Siri 短语（`App/AppShortcuts.xcstrings`、`Shared/Localizable.xcstrings`
  里的「Start Reading Focus」等）、`InfoPlist.xcstrings` 与组件库里的组件名（`WidgetCopy.displayName`「Hillside Walker」）照 Apple 的标题式大写不改——
  它们是 Shortcuts / Siri / 系统的元数据，改意图的键会断元数据抽取；句中的 Apple 与 WHOOP 功能名（Sleep Focus、Time Sensitive、iCloud Backup、
  WHOOP Journal…）、产品名「Longroad Unlock」、StoreKit 商品名（`Longroad.storekit`，App Store Connect 的元数据，界面不显示）与隐私政策
  （须与 `docs/privacy-policy.md` 逐字相同）也照旧。
- **第 20 条的深色值（第 1b 步定，2026-10-10，回来可改）**：令牌表 `tools/notebook-icons/tokens.json` 是唯一来源（生成 colorset，`NotebookColorTests` 核对值与对比度）。
  样稿没有深色的几个这样推：**锈红** `#D29389`——与浅色 `#9A3A2A` 同色相（8°），饱和度 .57 → .45、明度 .68，夜纸上 6.3:1、夜弹层上 5.6:1，作实心按钮时夜纸色的字 6.3:1；
  过 4.5:1 的同色相值必然与人物的珊瑚同一明度，降饱和度让它读作修正墨（只在设置的数据页与删除弹层，离画面远），按下 `#D8A197`、内环夜纸色 .28。
  **`--edge`** 夜里取夜里 `ink-3` 的 .8（浅色的 edge 本就是 `ink-3` 的 .8）：夜纸上 4.0:1、夜弹层上 3.6:1。**禁用的主按钮** `#D3D2CD`（粉笔往夜纸挪一成，同浅色 `#3A4150` 的做法）；
  **索引卡横格** 夜里方格的蓝 .10（与浅色一样淡，约 1.2:1）；**画与卡片的软影** 夜里没有（夜里靠更亮一档浮起来）。「增强对比度」只抬两档：`ink-3` → `ink-2`、`edge` → 不透明的 `ink-3`。
- **第 7 条与坡度标题的落地（第 6 步记，2026-10-15）**：首页身体年龄的标题按 `BodyAgePresentation` 的呈现类别（|Δ| ≤ 4「On par with your peers / 与同龄人持平」，
  ≥ 5 才说「N yrs younger / older than your peers」），比的是同龄人，不照样稿写「3 yrs younger than 40」（那是拿实际年龄比，且 Δ = −3 按 R-P7-33 属持平）；
  早期估计同一个分类器，前面标「Early estimate」。坡度的标题照样稿写「坡名 · 档名」（「Gentle slope · Steady」，`home.slope.title.*`），四档的名字与动词在首页
  坡度详情的四档表里只写一次（`detail.slope.tier.*`，中文「稳着来」「悠着点」），价值说明与走动节奏表引同一份。画的旁白与锁屏一行仍用 `SceneVocabulary` 的坡度词
 （「Steep」不带 slope，SceneRendering 不动），读数区与画的说法因此略有出入，不算错。
- **第 18 条的收尾（第 6 步，2026-10-15）**：句首大写定成整张目录的守门（`UIStringCatalogTests.englishValuesStartUppercase` 与 `tools/strings.py check` 同规则）：
  英文值不以小写字母开头，例外只有跟在数后面的单位（显式清单）、以占位符开头的值与 iPhone。样稿里小写的印戳与小注（「page 3」「connected」「from Health」
  「default 50」「today」「stops」……）一并改成句首大写；第 17 条与计划第 4 节写的「page N」随之是「Page N」。
- **Type below 11 pt and Bold Text (3 November 2026; Roger's approval of the same day to the fixes that need no taste call):**
  the time stamps and page numbers (`stamp`, Reddit Mono) are 11 pt, not the mock's 10.5, Apple's minimum for text; every role is
  11 pt or more (`NotebookTextStyleTests.rolesAreAtLeastElevenPoints`). Under Bold Text each role takes the next heavier face the
  app bundles: Alegreya Sans Regular → Medium, Reddit Mono Light → Regular; the faces with no heavier sibling (Alegreya Sans
  Medium, Italic and SC Medium, Reddit Mono Regular, Reenie Beanie) stay as they are, never a synthesized bold
  (`NotebookFont.role(for:_:)`, `Face.bolder`). Sizes and the look at the default setting are otherwise unchanged.

## D-UI-11 app 图标：人手绘，大色块人物 + 从背后看向远方（2026-10-10）

> Renumbered from D-UI-10 when `claude/ui-design-discussion` was merged into the Field Notebook branch on 22 October 2026: D-UI-10 already names the implementation answers above.

- **问题**：app 图标怎么做才有苹果味又有自己的风格。代理生成的两轮图标样稿（[第一轮](https://claude.ai/artifact/PXEG8PBBmWH8ksWX9Z3eBa)：仿玻璃的海报 / 一笔山路 / 山脊徽章；[第二轮](https://claude.ai/artifact/CY3N7RrixYt8kHVQqj2NfK)：纯色几何；仓库副本 [docs/artifacts/](../artifacts/README.md)）都被否：「AI 味太重」「太丑」。现有图标（卡通小孩、紫色鸭舌帽、绿坡、红心）也要换。
- **Roger 的决定**：给了两张 Old Man's Journey 的参照图，要的是：
  - **人物用大色块**：像原作人物那样，每个部位一块主色，只用一两级明暗，不靠描边，靠形状和剪影说话；比例概括（躯干与背包是大块、头小、腿收窄），身体前倾、迈步。
  - **镜头从背后看向前方**：人在前景（左下、略带裁切），我们从他身后看出去；前方是开阔的风景，层层远山伸向远处的山峰——「一路向前」。
- **只借风格，不照搬**：人物仍按 D-UI-1 / D-UI-7——看不出年纪的成年人、戴帽子、背背包、不画脸，不是原作的白胡子老人；图标里**不放手杖**（手杖在画面里是「身体偏老」最差一档的记号）；珊瑚只出现一处，在人身上。
- **怎么做**：代理不再生成图标图形（两轮都带 AI 味）。图标由画师手绘，与场景画同一只手；代理负责拆成 Icon Composer 的分层、调四种外观（默认、深色、透明、着色）、测 29 pt 起的小尺寸、放上主屏比对。排在画师试稿通过之后；上架前的过渡期先用现有图标或纯文字占位。
- **影响**：阶段 6 计划 R-P6-33 里加入的现有图标作废待换；给画师的合作说明要加「图标」一节（待 Roger 确认画师接这件事）。
- **镜头只用于 app 图标**（Roger 2026-10-10：「只是 app icon」）：app 主画面保持侧视不变（坡角就是今天的状态读数，人物骨骼按侧视做，D-UI-3…7）。
- **The icon itself (Roger, 28 October 2026, "这是新的logo，改好"):** Roger supplied the illustrator's hand-painted icon: the figure's face close up, a hand shading its eyes to look far ahead, in the yellow jacket and red scarf, on the notebook grid. It replaces the from-behind view proposed above and the placeholder icon of R-P6-33. It ships as the single 1024 × 1024 image (`App/Assets.xcassets/AppIcon.appiconset`, converted from Roger's JPEG to an opaque PNG without other changes); the dark, clear and tinted appearances are not made yet.

## D-UI-12 Less text, a clearer hierarchy: Home leads with the verdict, onboarding in 5–6 pages, labels one step larger (23 October 2026)

- **Problem:** after seeing the Field Notebook build, Roger: "Field Notebook style stays; the problem is too much text and a flat hierarchy." Home gave the picture, the "Today" sentence and four equal four-part entries the same weight; onboarding had ten pages; the small-caps labels and the ink-3 margin labels and stamps were too small and faint on a phone.
- **Roger's decision (approved in principle; screenshots go to him before it is final):**
  1. Home leads with the one-line verdict: the picture and the "Today" sentence are the first read; slope and weather become one line each (tap opens the same detail pages); body age (weekly, veiled) moves to the bottom with "Tap to show" kept; today's road stays.
  2. Onboarding is cut from ten pages to five or six: the three "picture" pages become one; Health, profile and notifications merged or shortened where safe; trial and finale stay.
  3. Labels one size larger and darker, keeping the look.
- **As built on `claude/ui-refresh`** (details and the page list in `docs/progress.md`, "UI refresh"): the verdict sentence 19.5 → 24 pt italic with more room around it; slope and weather as compact lines (icon, sentence, number, chevron); order slope, weather, today's road, body age. One tour page (one example picture, three rows: slope, sky, Start focus then walk); "About you" is a section of the Apple Health page; notifications, night data, duplicate steps, trial and finale unchanged; six pages in the usual public flow (five when already entitled, seven when WHOOP writes steps). Small-caps labels +1 pt (header 16, entry 13.5, margin 12.5); margin labels and stamps ink-2. The Live Activity keeps the mock's 12.5 pt label (its height is capped at 160 pt).
- **Supersedes:** in D-UI-9's rules for readout entries, "every readout is a dated record of four parts" now holds for today's road and body age on Home; slope and weather are one line on Home and keep the four parts on their detail pages. The ink rule's "time stamps and margin labels in ink-3" becomes ink-2. The mock's type sizes for these labels and for the "Today" sentence. D-UI-10 item 17's three tour pages become one; item 3 (body age veiled by default, two switches) is unchanged.
- **Open:** see the open questions under "UI refresh" in `docs/progress.md` (body age as a full entry at the bottom rather than one line; the tour's dropped two-sentence bodies; the notifications page kept).

## D-UI-13 The picture follows the illustrator's painting: watercolor, her figure, no hat or backpack (24 October 2026)

- **Problem:** the illustrator delivered a first painted figure (a layered PSD: a young person walking right, yellow coat, red scarf, brown trousers, dark shoes, a face; watercolor colour with a thin dark contour). Roger saw it on Home in mock-ups at two sizes.
- **Roger's decision:** "Make the sun, and the background with it, in a similar watercolor-doodle style; every rule follows this painting (no backpack, no hat)."
- **What that settles:**
  1. **Style reference:** this painting, not Old Man's Journey (D-UI-1, D-UI-6, D-UI-7's reference). Watercolor fill with pooled pigment and a thin, slightly broken dark contour, for the figure and everything around it.
  2. **The figure is hers, as painted:** with a face (D-UI-5 and D-UI-7's "no face" no longer hold), no hat, no backpack. D-UI-3's parts list (hat, three backpacks) and the animation plan's layer names give way to the pieces she delivers.
  3. **Sun and background in the same manner:** sky washes for clear, cloudy and rain, a hill wash, a sun with doodled rays, a cloud, rain strokes, light and dark. Until she paints them, they are generated procedurally to match (`tools/watercolor-art/build_scene_art.py`); D-UI-2's "drawn by a person" still stands for the final art, and her paintings replace the generated pieces file by file.
- **As built (24 October 2026):** `WatercolorRenderer` draws every picture (Home, the onboarding tour's example, the Home Screen and Lock Screen widgets) with the placeholder's geometry and palette decisions (`PlaceholderLayout`, `PlaceholderPalette`), so every parameter reads as before; the placeholder stays as the fallback when the art cannot be read. Her PSD becomes five pieces (legs, torso with arms, head, scarf end, scarf collar). Body: the upper body bends at the hip by κ (as the placeholder leaned); no cane (below). Spirit: the head turns about the neck (up for Go, down for Recover). Posture: only walking is painted, so running leans, resting slumps and reading holds a book until she paints those poses. App-screen motion: the walk's bob, the breath and the scarf's swing. Monochrome families: ink silhouettes. Sketch states: colourless, lower half faded. The hill's line is drawn in pencil (warm near-black; chalk in the dark). Details in `docs/progress.md` ("Watercolor picture").
- **Affected:** spec 10.2 (axis one: ρ backpack and the stride σ have no carrier in the painted figure; κ and the cane remain), 10.8 (style and assets); D-UI-1, D-UI-3, D-UI-5, D-UI-6, D-UI-7 as above; the animation plan's part list and painter's spec (`docs/plans/2026-10-08-ui-animation-plan.md`, sections 4 and 6).
- **Roger, same day (after the first watercolor build):** "This is the young figure, so there is no cane; with a cane, the older figure is used. This build is only to see the effect. The poses and everything else, the app icon included, will be supplied." So: the body tiers will choose between painted figures by age, and the cane belongs to the older figure's painting; this figure never carries one. Until the older figures exist every tier draws this one and κ alone carries the body axis. The other poses, the older figures, the body-age mark and the app icon come from the illustrator; nothing to decide now.

## D-UI-14 Two layers: a clear public Home, a hand-made notebook layer one tap deeper (26 October 2026)

- **Problem:** Roger, after the watercolor build: "On Home I don't want too much information at once; tapping should reveal more, in a more hand-written feel. The main part shown to the general public should have clearer, more definite lettering. When you tap in to see how it works, use a more hand-drawn approach."
- **Roger's decision** (the four recommendations, accepted the same day; mock-ups go to him before implementation):
  1. **Home shows little:** the picture, the date, the one-sentence verdict, one short summary line (slope, sky and today's road in plain words) and the two actions (Start focus, How do you feel?). The readouts with their numbers (slope, weather, today's road with steps and sleep) and body age (still veiled, "Tap to show") move one tap deeper, into the notebook layer.
  2. **Clear lettering on Home:** the public layer uses the system font (SF Pro; PingFang SC in Chinese) through text styles, upright, with no italics and no letter-spaced small caps. The notebook layer keeps Alegreya Sans.
  3. **Hand-made notebook layer:** the tap-open layer and the detail pages ("how it's figured") get more hand-drawn treatment: inked underlines, circles, arrows and brackets, pencil-like charts, margin notes in Reenie Beanie (English). Body text stays readable.
  4. **Chinese gets no handwriting face:** in Chinese the hand-drawn feel comes from marks and drawings only (Roger: "中文可以不搞，不需要").
- **Supersedes, once built:** D-UI-8's "every picture element has its value on the app screen" (the values stay in the app, one tap deeper); D-UI-12 item 1's Home rows (slope and weather lines, today's road and body age entries on Home). D-UI-9's notebook style stays for everything past Home.
- **After the mock-ups (Roger, 26 October 2026, "都按建议"):** Roger saw the mock-ups (`docs/specs/ui-mocks/home-clarity/`) and accepted every recommendation:
  - **Item 2 revised: Home uses Alegreya Sans, upright** (mock A2), not the system font. Mock A1 used the system font for comparison. What made the old Home hard to read was the italic verdict and the letter-spaced small caps, not the face. Upright Alegreya is as clear at these sizes and shares the painting's and the paper's hand, so Home reads as one page (Roger: no "strange fusion of mechanical and hand-drawn"). Sizes: verdict 30 pt, summary 17 pt, date 18 pt. Chinese words render in PingFang either way.
  - **The Notes section** unfolds in place on Home (mock D).
  - **The hand-drawn slope detail** (mocks E and F) is the model for the detail pages. Before it ships, its plain-words conclusion is checked against the engine.
  - **Margin notes:** up to three per screen on detail pages; two elsewhere, as before (D-UI-9).
  - **The picture joins the page as "painted on the page" (variant P1, Roger: "第一种可以").** The tape goes; Roger found it unnatural. The watercolor has no frame: it ends in ragged wash edges with a slightly darker wet rim, and the notebook grid shows faintly through it. The widgets are unchanged. The variants are in the mock-ups' "Picture" tab.
- **Status:** implementation on `claude/home-clarity` ([plan](../plans/2026-10-26-home-clarity-plan.md)).

## D-UI-15 A yellow notebook pad with white torn scraps for the information (27 October 2026)

- **Problem:** Roger, drawing over two screenshots (`docs/specs/ui-mocks/yellow-pad/roger-sketch/`): "To emphasise the information, change the other parts to a yellow notebook background paper; the Start focus button at the bottom left is a bit abrupt — refine it away."
- **Roger's decision** (27 October 2026; "其实荧光不需要了就做出框的效果，其他都按建议"):
  1. **The page is a yellow pad** wherever the notebook paper is used (one paper token), with the faint grid and the double margin rule; dark mode gets a matching warm dark pad.
  2. **The information sits on white scraps with torn edges** ("the box effect"): for now on Home (the picture, the verdict block, the Notes entries, the two actions) and on the detail pages (one scrap per section).
  3. **No highlighter.** The sketch's marker strokes are dropped; the words stay plain, and D-UI-14's marks (the ring on today's tier, the double underline) stay.
  4. **The picture is painted on its own white scrap** (mock P-B): multiplied straight onto the yellow pad, the sky would turn green-grey.
  5. **Start focus is a pen-blue outlined button on a scrap** (mock S1) instead of the dark filled block, in light and dark alike; "How do you feel?" stays a pen link on a scrap.
- **Mock-ups and build notes:** `docs/specs/ui-mocks/yellow-pad/` (README: tokens, edge parameters, contrast, how the app builds each element).
- **Revision (Roger, 27 October 2026, after the first mock-ups):** "The yellow I marked was only an example — it should look like a real yellow notebook. The contrast is too abrupt and not natural; the UI is too fragmented." So: a pale cream-yellow pad as the main background; the white pieces as the visual centre, set apart by soft shadows rather than colour contrast; the picture sunk into the pad (a shallow well with an inner shadow) instead of on its own scrap; fewer, larger pieces. The first mock-ups move to `png/v1/`; the revised ones replace them.
- **Second revision (Roger, 27 October 2026, after the v2 mock-ups):** "The yellow still feels fluorescent; make it vintage. Don't put a square box around the dug-out picture, keep only the dug-out trace, or the two overlap. The white islands needn't be square; when Notes opens they shouldn't be joined, and the icons on the left should be white too; make unity and separation neat." So: an aged, vintage pad with low chroma, never fluorescent; the picture's recess follows the painting's own wash edge, with no rectangular well; pieces with soft rounded corners, aligned on shared edges with equal gaps; with Notes open each entry is its own piece and holds its icon. v2 moves to `png/v2/`.
- **Roger's answers on v3 (27 October 2026, "a，卡片里面，可以"):** pad A, "aged cream" `#F2EBDA` (sheet `#F5EFE1`), over the recommended B; the margin icons inside the entry cards (not on separate chips); the rest of v3 approved. Light `ink-3` stays `#5F6677`, since the mock's `#646C7E` is 4.43:1 on pad A.
- **Every screen in this form (Roger, 28 October 2026, pointing at the Home and slope screenshots: "全都改成这种形式啊"):** the weather, road, body-age and first-run detail pages, Methods, Settings and its pages, the paywall, the lock and landing cards, the check-in, session-end and delete-all sheets, and onboarding put their information on the same white cards. The pen-outlined button (S1) is the primary style app-wide, with a rust outline for destructive actions; tape is gone everywhere (`TapedFrame` and its tokens removed), and the onboarding example is painted into the pad like Home's picture. When nothing is painted yet (first run, locked, focus before the first data) the sketch sits on the pad with no recess, since the recess is the trace of the painting.
- **Supersedes, once built:** D-UI-9's paper colour and printed rules between detail sections; the D-UI-12/D-UI-14 primary button style on Home.

## D-UI-16 The figure walks: the illustrator's parts on a code skeleton, walk C (24–28 October 2026)

- **Background:** on 24 October 2026 Roger reviewed a parts lab (`examples/character-parts-lab/`, then only on `claude/character-parts-lab`) that drives the illustrator's first PSD, cut into 20 parts at the joints, with a code skeleton and curve bending. That branch recorded its decisions as a second "D-UI-13"; they are renumbered here.
  - **Route:** a code skeleton with mesh and curve bending, not Live2D; Spine only as a fallback; no exception to the 8 October dependency rule.
  - **The art:** this art is the canonical figure ("这个画目前就是正统"), with a face and no hat or backpack.
  - **The motion** after five rounds of feedback: no hunched or furtive walk, a natural stride, joints that "bend naturally rather than swing mechanically", at most 30 fps ("上限是30帧率").
- **Roger's decisions (28 October 2026):**
  1. **"基于原作人物的腿设计应该是稍微大幅度地走路":** three variants were made (A the lab as it was; B +15 % stride; C +30 % stride at a quicker beat, both landing on a straighter stance leg). Roger chose **C** ("c版本走路最自然选那个"). The numbers are in `examples/character-parts-lab/walk-variants.json` and the lab README, "Walk variants".
  2. **Placement:** how the figure travels through the picture is left for later ("画里走的形式不要管先"); it walks in place at its spot on the hill.
     (Decided on 25 December 2026 for the scene Home, where the person is drawn frames: the road moves back under the steps, D-UI-27.)
- **In the app:**
  - `FigureRig` is a pure Swift port of the lab's walk, matching it within 0.01 px.
  - SceneRendering draws the 20 parts as adaptive strips: 3 px tolerance, about 184 strips a frame.
  - The walk runs at 30 fps on Home; widgets and Reduce Motion get a still.
  - Postures other than walking keep the drawn pose until their clips exist.
- **Next (Roger, 28 October 2026):** humanlike actions — sit down and stand up, scratch the head, stretch, and more later — as keyframed clips over the procedural walk.
  - **The approach:** crossfades, IK targets, automatic secondary motion (scarf and hair follow-through, breathing, blinks) and part swaps for hands and faces.
  - **Tools:** an action editor in the lab, and a Mac tool that drafts clips from reference video with Apple's Vision framework. No third-party SDK in the app.
  - **Art:** the illustrator's step 2 parts brief (`docs/ui-artist/step2-parts-v2.html`) lists the parts these actions need.
- **When actions play (Roger, 30 October 2026, the recommendation he let stand):** a **stretch when a focus session ends**, then
  the figure walks on.
  - Sitting down to read waits for a new seated drawing with the book from the illustrator; the head scratch during long reading
    waits for a reading pose on the skeleton. Neither is wired.
  - In the app (SceneRendering's `RigPoseSource`, the handoff `docs/handoffs/figure-animation.md`): on the app screen only, and
    only when the scene draws walking after the session; widgets and Reduce Motion keep their stills.
- **The figure alive (Roger, 4 November 2026, "全面开干" to the proposal):** standing and resting animate, the trigger table is on,
  and the smooth-player review's recommendations are adopted (SceneRendering 3.8.0;
  [figure-alive notes](../research/2026-11-04-figure-alive.md)).
  - Standing breathes (`idle_breathe`, cyclic, with the layered idle) and, while it idles, plays the recommended table: a look
    around, a nod or a shift of weight every 20–40 s (seeded), the library's stretch when a focus session ends while it stands.
  - Resting breathes the same way, quietly (no picks): the picture has no seat where the figure stands, so it does not sit.
  - Running and reading keep the drawn pose (no run cycle; reading is seated and there is no seat).
  - Nine library clips take their calmer or smoother variants (`wave` with `overlap: 1`); `pick_up_eye_half` is not taken.
  - Widgets and Reduce Motion keep stills; standing's and resting's still is now the stand.

## D-UI-17 The picture follows the real time of day in both appearances; Dark appearance darkens only the page (9 November 2026)

- **Problem:** Roger's iPhone is in Dark appearance. At 8:58 in the morning Home's picture showed a dark navy sky with the sun
  (`docs/ui-screenshots/home_en_dark_default.png` beside `home_en_light_default.png`, the round on `61eb5240`), which he read as
  "night mode in the daytime". Until then the appearance chose the picture's palette: the light art in Light, the `-dark` art
  (spec 10.8's "dark version: the sky redrawn, deep gray-blue to dark gold") in Dark, at every hour. The picture had no notion of
  the time of day.
- **Asked** whether, in Dark appearance, the picture's sky should follow the real time of day (a daytime sky in the daytime, only
  the paper and the cards around it dark), **Roger answered:** "按真实时间，现在这个完全没有体验感，我想看看真实用起来的感觉"
  ("By the real time. Right now there is no sense of experience at all; I want to see how it feels in real use").
- **The rule:**
  1. **A painted picture is lit by the local time of day, in both appearances:** the art as painted by day, a dusk and a night
     as it gets dark, a dawn in the morning. The appearance colours only the page, the cards and the chrome around it.
  2. **What each time looks like** (fixed civil hours on the phone's clock; the app asks for no location, so it knows no sunrise
     or sunset): day 07:30–16:30, the painting exactly as before; from 16:30 a warm glow over the sky and the hill, strongest at
     18:00, the sun orange, sinking a little and gone by 18:45; from 18:00 the night painting (the former Dark art) comes down from
     the top of the sky, the horizon keeping its warmth longest, the pencil turning chalky; night 19:45–04:45 with a crescent moon
     and three small stars in the sun's place and the figure in a slightly cool light; the dawn the same in reverse, paler and
     pinker. Under cloud and rain the glow is muted. Every change eases over 45–105 minutes, so nothing jumps.
  3. **Unchanged:** a full sketch (no settlement yet, locked: pencil on the page) and the monochrome pictures (Lock Screen, tinted
     widgets) keep the appearance's paper and ink; their weather silhouette follows the time (the sun by day, the moon by night).
     The onboarding tour's example is an example, not the user's now: it stays in the day's light, its notes in the day's ink.
  4. **On the dark pad** the daytime painting must not end in a hard bright edge: in Dark appearance the recess's shadow also
     fades the wash into the pad on every side (an 8-pt soft inner edge, chosen from three on the side-by-side renders).
  5. **Widgets** follow the same rule at each timeline entry's time; the timeline gets entries on the twilights' half hours
     (about 13 a day) inside the same timeline, so they ask iOS for no more reloads than before.
- **As built** (9 November 2026, for the work branch `claude/sleepy-meitner-fcf9up`; SceneRendering 3.11.0): `SceneDaylight` and
  `SceneRenderingConstants.Daylight` (the hours), `WatercolorArt.Daylight` (the colours), `SceneRenderContext.daylight` (Home passes
  its clock's moment each minute, a widget its entry's date), `WatercolorBackdrop`, `SceneTheme.picture`, the moon
  (`tools/watercolor-art/build_scene_art.py`, procedural until the illustrator paints it), the dark recess mask
  (`build_wash_recess.py`). Renders of six times in both appearances: [ui-mocks/sky/](ui-mocks/sky/README.md); the screenshot
  tour's `home-sky0900`, `home-sky1800`, `home-sky2200` show the app at 09:00, 18:00 and 22:00 in Light and Dark.
- **Supersedes:** spec 10.8's "dark version" of the sky, which becomes the night's painting; the asset form's "× light and dark"
  becomes "× day and night". D-UI-13's sky washes and sun gain a moon in the illustrator's list (D-UI-2: the final moon is hers).
  D-UI-10 item 20's dark tokens stay for the page and the cards.
- **Open (Roger's call when he has seen it on the phone):** the hours (a seasonal shift would need no location: the month gives
  the season, though not the hemisphere); whether the figure's night light is wanted; whether a Light-appearance night picture
  wants the same soft edge on the light pad.

## D-UI-18 Raised by craft: the figure is the picture's subject; paint breathes, ink writes, paper settles (10–11 November 2026)

- **Request:** Roger, 10 November 2026: "现在用你的判断来升级审美与动画（包括人物和app UI）" ("upgrade the aesthetics and the
  animation, the figure and the app's UI, by your own judgment"), "你觉得不合理的地方规矩也能改" ("rules you find unreasonable
  may change too"), "主要显得顶尖设计而且没有ai味道" ("above all it should read as top-tier design, with no AI flavour"); on
  11 November, "按之前的思路" to carry the plan on.
- **The lead's reading** (the Claude session that leads the figure's animation; every decision below is the lead's under that
  mandate and is Roger's to overrule):
  1. The Field Notebook (D-UI-9, 12, 14, 15) is distinctive and was iterated by Roger. It is not restyled.
  2. What reads as machine-made is elsewhere: the picture (an empty sky over a slab of ground with a small figure, on scenery
     that is procedural stand-in art); an interface in which everything appears at once and nothing behaves like a material;
     and small craft defects (edges that miss each other, marks drawn through words, uneven weights between the languages).
  3. "No AI flavour" is met by craft and restraint, not by more effects: each material moves in one way, nothing bounces, glows
     or loops for show, and no image is generated. D-UI-2 holds: only procedural work on the illustrator's pixels and on the
     stand-in washes, until she paints the scenery.
- **Decisions:**
  1. **Picture 2: the figure is the subject** (SceneRendering 3.20.0; [picture 2 notes](../research/2026-11-10-picture-v2.md)).
     On Home the child stands 34 % of the frame's height (26 % before) on a ground line a fifth of the way up, so the hill is a
     band and the sky has room. Every body is drawn at one scale, so the grown-up (41 %) stands taller than the child as the
     illustrator drew them: height is the first cue of age, and the daily age changes the body from one morning to the next. The
     sky's piece keeps to the half of the sky the figure is not in and moves across with a soft dissolve, never a jump. A pool
     of ground pigment from the hill wash lies under the feet. The sky moves gently: the sun's rays breathe and turn, a cloud
     sways about its place but always half covers the sun (the weather must stay readable), rain falls, stars dim and return.
     No new code-drawn scenery.
  2. **The figure's postures** (SceneRendering 3.19.0). Running plays a run with arms swinging from the shoulder. Resting and
     reading sit on the ground, the book in hand only while reading, with picks that suit a seated figure. The scarf hangs from
     its knot and moves in the breeze; the hair stays with the head (Roger, 9 November 2026: "围巾动的很不自然，头发没必要动");
     the lines where the parts join are softened. Standing keeps the lively tables Roger approved on 10 November. All of it on
     the child, the grown-up (his coat lies on the ground when he sits) and the older man (his cane in the run and on the seat).
  3. **The notebook's motion language** ([notebook-motion.md](notebook-motion.md), `NotebookMotion`): three materials, one
     behaviour each, everything else still.
     - *Paint breathes:* only the picture moves continuously.
     - *Ink writes:* what the pen drew appears as written, once (a chart's line in about 0.7 s, then its marks, then the margin
       note and its arrow), and then stays.
     - *Paper settles:* cards and sheets arrive over 6 pt on a critically damped spring of about 0.38 s, rows 35 ms apart;
       nothing overshoots.
     - *Stamps press:* the pen-outlined buttons scale to 0.97 under the finger, their ink a shade deeper.
     - *Measured numbers settle:* a card's hero readout comes to rest from 92 % of its value in 0.45 s; small numbers and ages
       do not animate (an age is an identity, not a measurement). *Gone on 25 December 2026 with the hero readouts themselves: the
       pages answer in words (D-UI-28).*
     - *One orchestrated moment:* the opening on a cold launch (the picture blooms like a wash, then the verdict and the actions
       are laid down), under 1.3 s, behind one modifier so it moves with Home's layout.
     - Reduce Motion turns all of it off; the UI tests run in a still mode (`-DVMotion off`), so their screenshots do not move.
  4. **Craft.** The design QA pass over every screenshot ([design QA note](../research/2026-11-10-design-qa.md)): 23 findings,
     18 fixed, nine judgment calls decided there with their reasons.
- **A hard limit, not open to the lead's judgment:** the picture draws at most 30 frames a second (D-UI-16, "上限是30帧率").
  The lead proposed up to 60 while someone is watching; Roger, 10 November 2026: "这个不能改，这是硬限制" ("this cannot
  change; it is a hard limit"). Nothing here changes the picture's frame-rate policy (30 fps while the figure is in sight, 15
  under Low Power Mode or serious heat, a still at critical heat, nothing while out of sight), and the notebook's motion never
  drives or speeds the picture's clock.
- **Withdrawn by the lead:** calmer standing picks (every 10–22 s). Roger had found the figure "不够在手机里活动度，感觉有时候卡住了"
  on TestFlight 1594.2 and approved the lively tables on 10 November; those stand.
- **Not done, on purpose:** a figure that answers a tap. Home's layout and what its picture's parts open are under discussion
  between Roger and the main-line session (10 November 2026: Home "有点不知所云", no visual focus; proposals up to a full-screen
  picture with tappable parts), and a response of the figure belongs with that decision.
- **For the illustrator** (D-UI-2: the final scenery is hers): her brief's fourth batch lists the whole scenery (four skies, the
  ground and its line, the sun as disc and rays, the moon and stars, clouds near and far, rain, far ridges, grass and stones, a
  rock to sit on), a hanging scarf tail and the five rating figures without hat and backpack. It waits for Roger's word on
  timing. Also wanted from her (figure-animation handoff): the grown-up's coat as front and back panels, the older man seated
  with his cane.

## D-UI-19 Product v3: the scene is the cover, the notebook is underneath; plain names lead (13 November 2026)

- **Request:** Roger, 13 November 2026, before going to sleep: "熬夜加班吧整个app的UI设计，交互方式，用户数据中心和所有指标都拉到
  一个行业顶尖高度，把整个app当做你的自己的产品，代码库当作自己的产业，家。去维护升级" ("raise the whole app's UI design, its
  interaction, the place where a person's data lives and every metric to the top of the industry; treat the app as your own
  product and the code base as your own home"). The lead reads "用户诗句中心" in his message as 用户数据中心. It answers what he
  said on 10 November ("Home direction, under discussion" in docs/progress.md): Home is hard to read ("有点不知所云"), a tap leads
  to pages without a visual focus, some people dislike notebook-style apps, and his own idea was to let the background show
  the state.
- **Status:** the lead's decisions under that mandate, each Roger's to overrule; Roger approved the direction on 13 November
  2026 after using the prototype, with three points (D-UI-20). Built on `claude/product-v3`, merged into the work line
  `claude/sleepy-meitner-fcf9up` on 17 November 2026 (`8ee8de5d`), so the Beta TestFlight builds made from that line since then
  carry it (the scene Home as their default); not in `main` (status corrected 20 November 2026, outside review A-31). The plan, with the diagnosis and
  what was built or left out, is [docs/plans/2026-11-13-product-v3.md](../plans/2026-11-13-product-v3.md); the design source
  is the interactive prototype in [ui-mocks/product-v3/](ui-mocks/product-v3/) (both languages).
- **Decisions:**
  1. **The picture is the interface.** The scene Home is the watercolor picture edge to edge, with nothing of the notebook on
     it: no paper, no cards, no margin rule. A person who does not care for notebooks sees a painting and one sentence. This
     takes D-UI-14's "clear public Home" one step further and keeps its second layer whole. As built (SceneRendering 3.21.0,
     `SceneComposition.fullScreen`): on a 402 x 874 pt screen the ground's low end is at 0.707 of the height, the child stands
     196 pt tall with every body at the one common scale, and the slope's line spans 0.214 to 0.786 of the width. The figure
     walks the inner part of that line, so that every body's furthest frame (the running older man, the seated grown-up) stays
     16 pt inside the screen. The framed picture, every widget and the frame-rate policy are as in 3.20.0.
     **21 November 2026 (SceneRendering 3.27.0, the UI plan's change 4):** the ground's low end is at 0.75 of the height, the
     figure with it, and keeps 112 pt over the foot's top (lower on 375 x 667 and 390 x 844 pt screens); the figure keeps its
     size and the sky's piece its place (`docs/reviews/2026-11-21-ui-plan-scene-home.md`).
     **1 December 2026 (D-UI-23):** with the notes gone (item 3), the picture carries the date, the verdict and the Notebook's
     handle, and nothing else; the composition is unchanged (the 112 pt over the foot are the handle's now).
  2. **One sentence first.** The verdict is the largest thing on Home, at the top of the sky; one line under it says why in
     plain words ("Recovery is steady, and your energy is clear until 2:39 PM."). It replaces the line that named the picture's
     code ("Gentle slope · Clear · 62% of today's road").
     **28 November 2026 (Roger, after the before and after mockups of the UI text audit, L1; D-UI-22):** the why line is
     removed. It said again what the Recovery and Energy notes say on the same screen; the notes, tied to the picture, are the
     why. The verdict stands alone, and the text block over the picture is measured, so its freed height is the notes'.
     **1 December 2026 (D-UI-23):** the notes went too (item 3), so nothing on Home says why: the verdict stands alone on the
     picture, and the why is one tap away, in the Notebook's Today cards. The text block is still measured: where it would come
     down onto the figure (a large text size) it scrolls in a view that ends above the figure (`SceneTextColumn`).
  3. **The picture explains itself.** **Superseded on 1 December 2026 by D-UI-23.** Roger, on the Beta: "人上面有那个 energy you
     today recovery 那些东西，完全就是就是一个累赘，完全就是遮住的，一点用都没有。那一块要整个去掉，就整个 app 给它做的干净一点" (the
     Energy, You today and Recovery things over the figure are a burden, they only cover it and are of no use at all; remove that
     whole block and make the whole app cleaner). No note stands on the scene Home since then, in any state: the same readings
     are the Notebook's Today cards (item 4), each opening the same page. The sky's piece and the figure still open the Energy
     page and today's age by touch; they stay hidden from VoiceOver, which reaches the pages through the Notebook's button. The
     words' ink and its check stay for the verdict and the handle, in two zones (the sky's middle went with the notes); the
     least is now 4.63 to 1, the date's quieter ink under rain at dusk, and the handle's caption holds 5.01 to 1 where it
     stands now. What this item decided on 13 November 2026, as history:
     Four annotations stand on the picture, each a plain name and one or two short lines, each
     a button to its page: **Energy** beside the sky's piece, **You, today** beside the figure's head, **Recovery** under the
     low end of the slope, **Day so far** under its high end. The sky's piece and the figure are buttons too. D-UI-8 asked that
     each element of the picture carry its value; this is that, in words a new person knows. The words are in the ink that
     suits the sky behind them: ink by day, chalk by night, changed zone by zone with a soft veil, and the contrast is measured
     over the washes (`tools/watercolor-art/check_scene_ink.py`; the worst case is 4.52 to 1).
  4. **The notebook is where the data lives.** One tap (or a swipe up) opens the Notebook over the picture, on the notebook's
     paper with its cards and hand notes (D-UI-9, 14, 15 unchanged). **21 November 2026:** a handle on the sand between the
     ground notes and the strip shows the swipe (a short grabber and, until the Notebook has been opened three times, "Swipe up
     for the Notebook"; unchanged by Roger's look at the text audit on 28 November 2026, L4); a tap on it opens the Notebook too;
     the header's button stays the control VoiceOver meets (Roger: "同意加把手"). **1 December 2026 (D-UI-23):** with the ground
     notes gone, the handle stands between the ground line's low end (or the figure's lowest reach) and the strip, and the
     Notebook is the one place the readings are. **Today** holds every reading in one anatomy, by time
     scale: now (Energy), today (Day so far), last night (Recovery; You, today), longer (Body age, veiled until shown).
     **Last 7 days** (named "This week" until 21 November 2026, when Roger renamed it: it is a rolling seven days, review
     A-19) is a ledger: seven columns, one row a reading, today's column washed in pen blue, a dashed line for the
     person's own usual.
  5. **Every metric in one anatomy.** The plain name and where it is in the picture (the picture's part dropped from that line on
     28 November 2026, item 6); the state in words, against the person's
     own usual; the number; one drawing of the number against "your usual"; "What it means today" in one or two sentences; the
     record as a chart that answers a finger (a cursor, the value and its day, a tick of haptics a point; on Recovery a choice
     of 7, 28 or 90 nights); the facts as rows; the method and the data source folded away. Energy is one page (now, and the
     rest of the day).
  6. **Plain names lead; the picture's words are the gloss.** Recovery / 恢复 (the slope), Energy / 精力 (the sky), Day so far /
     今天走到哪 (the road), You, today / 今天的你 (the figure), Body age / 身体年龄. The picture's words stay as the second
     word of a label and in the onboarding's tour of the picture.
     **28 November 2026 (Roger, the UI text audit's L6 and L12):** the picture's words are no longer a gloss. The Notebook's
     cards show the plain name alone (no "the sky", "the slope"), the Recovery card has no picture word under its state ("Gentle"),
     the week's rows read "You" and "Recovery", and each metric page keeps the first sentence of its line under the title and
     drops "In the picture: …". The tour's example carries Home's own notes for its state ("Recovery · Strained", "Energy ·
     Clear until 2:40 PM") instead of "Slope · Steep today" and "Sky · Next few hours"; its slope card keeps "The
     slope is today's resistance" and the four tiers' words, and its sky card keeps the three skies without its title ("The
     sky is the next few hours").
     **1 December 2026 (D-UI-23):** the tour's example carries no notes either, so the tour shows what Home shows: the picture
     and "Example". The slope card keeps its sentence and the four tiers' words; the sky card keeps its three skies with their
     words (Clear, "Focus now"; Cloudy, "A dip ahead"; Rain, "Take a walk"), still without a title.
  7. **Everything against yourself.** The band named "your usual" is the one recurring drawing: on the notebook's cards, on the
     pages and in the week's ledger. It follows the foundation Roger adopted on 10 November.
  8. **How it ships.** The Notebook and the new pages are for everyone. The scene Home is behind a switch until Roger has
     seen it on a phone: on by default in the Beta configuration (a row in Settings brings the classic Home back), absent
     from Release, selectable in DEBUG (`-DVHome scene`) for the UI tests. First run, the locked Home and every state
     without a painted picture keep the classic Home.
     23 November 2026 (UI plan lane 3 part 2, U-1 steps 1 and 2): the scene Home draws its own first run, morning
     without a sleep record and entitlement-pending seconds, so the Settings row and its stored choice are gone: the Beta and
     Internal builds always draw the scene Home; Release still draws only the classic Home; DEBUG keeps `-DVHome`, classic
     by default, until step 3.
     28 December 2026 (D-UI-34): Release draws the scene Home too; no build a person gets has the classic one.
     24 November 2026 (a follow-up): the first run can paint (an unsettled snapshot paints its sky once this morning's main
     sleep is in the store). Its words then take the painting's ink by daylight (D-UI-17), and so do the pen's marks in their
     column, the two quiet links and the backfill's rule (its track that ink, faint): pen blue and the printed rule belong to
     paper (`SceneHomeSketch.Plan.penTakesWordsInk`; the prototype's `?state=painted`).
     1 December 2026 (D-UI-23): no state of the scene Home has notes (a morning without a sleep record had those with a
     reading); a settled morning differs from the first run in its words and links, its handle, and the taps on the sky's piece
     and the figure (`SceneHomeSketch.Plan.pictureOpensPages`). Since 25 December 2026 (D-UI-25) the first touch on a part
     answers in the headline and the second opens its page; the property keeps its name.
- **Unchanged:** the watercolor picture and the illustrator's figure (D-UI-13, 16), no generated imagery (D-UI-2), the fonts,
  the pen blue, the paper and its cards one level down (D-UI-15), D-UI-18's motion language, and the picture's hard limit of
  30 frames a second (D-UI-16; Roger, 10 November 2026: "这个不能改，这是硬限制"). No engine output, stored byte or frame-rate
  policy changes.
- **Open for Roger:** the direction itself; the plain names in both languages; whether the scene Home becomes everyone's
  default after he has seen it on a phone; which rows the week's ledger should carry.

## D-UI-20 After Roger's look at product v3: notes tied to the picture, a calm figure, the scenery to be painted (13 November 2026)

- **Roger, 13 November 2026, after using the prototype of D-UI-19:** "方向可以" (the direction is fine), "总体思路是可以的，所以
  就可以照着这个思路继续做" (carry on along it), with three points:
  1. "现在的地图背景，然后以及地面，还有那个天气都非常的不好…首先你告诉我一下需要画什么" (the background, the ground and the
     weather look poor; first tell me what needs painting).
  2. "这个人物得去掉有一些莫名其妙的动作，比如说走着走着突然蹲下来，就是非常不自然" (the figure must lose its inexplicable
     actions; for example it walks along and suddenly squats, which is very unnatural).
  3. "在主 UI 上，它这些标记啊什么的，可能有点缺乏重心，或者是莫名其妙…把这些笔记做的融入自然，然后别人又能看到" (the marks
     on the main screen lack a focal point and feel arbitrary; make the notes part of the picture, and still visible). "按行业
     顶尖标准做吧，我只是给你提点建议…你就一条龙做好就行" (do it to the top of the industry; these are suggestions; do the whole
     thing end to end).
- **Status:** the direction of D-UI-19 is approved by Roger. What follows are the lead's decisions on his three points, each
  his to overrule. Built on `claude/product-v3`; not yet run on a Mac or seen on a phone.
- **Decisions:**
  1. **The scenery is to be painted, and this is the list** ([art brief](ui-mocks/product-v3/art-brief/README.md); the
     illustrator's Chinese copy is the fifth batch of the parts document). Six skies (clear, cloudy, rain, each by day and by
     night) on a portrait canvas of 1320 x 2868 px whose top 29 % stays calm for the words; two grounds; the sky's pieces (sun,
     moon, cloud, rain cloud, stars) as separate transparent files; optional scenery (far hills, grass, stones, a milestone
     for "Day so far"). The figure is not repainted. Until her files arrive the stand-in washes stay (D-UI-2: nothing is
     generated). It replaces the fourth batch, which was sized for the framed picture.
  2. **A note is one line, tied to what it names** (the scene Home's notes, second version). **Superseded on 1 December 2026 by
     D-UI-23:** Roger removed the notes from the scene Home ("人上面有那个 energy you today recovery 那些东西，完全就是就是一个累赘，
     完全就是遮住的，一点用都没有。那一块要整个去掉，就整个 app 给它做的干净一点": they are a burden, they cover the figure, remove the
     whole block and make the app cleaner). Their readings are the Notebook's Today cards; the rule that nothing covers the
     figure stays, for the text column (`SceneTextColumn`: it scrolls above the figure where it would reach it). As decided on
     13 November 2026, as history: Each note is a quiet name and its
     value ("Energy · Clear until 2:39 PM", "Recovery · Steady", "Day so far · 62%"); the figure's note is its sentence alone
     ("An old-timer's day"). A thin leader with a dot ties it to its subject: the sky's piece, the figure's head, the slope's
     line, the feet. No chevrons and no second lines: the focus time left, the milliseconds and the steps moved to the
     notebook, so Home says what things mean and the notebook holds the numbers. The verdict stays the one large thing; the
     notes gather round the figure, which gives the screen its centre. Placement is a rule with tests (the sky's note rises
     beside its piece when a tall figure stands near and never crowds the verdict; the two notes on the ground stand on
     different halves of the road); when they do not fit, the notes become a list, and nothing ever covers the figure
     (放不下就用列表，但任何时候都不挡人; reworded 28 November 2026 with Roger's agreement, his words on the text audit:
     "那目前这样的话就就先改吧". It read "every state on five screen sizes has a clear place for every note", 「每种情况都给每条文字一个位置」,
     which stopped holding strictly on 26 November 2026, when the notes began to keep off the figure's whole reach).
     VoiceOver keeps full sentences. Since 20 November 2026 (outside review A-1) "never crowds the verdict" is measured, not assumed: the text block
     over the picture and the strip at the foot are measured, and when a note has no clear place between them (a small screen,
     a three-line verdict, a notification's card, a large text size) or the text size is an accessibility size, the notes leave
     the picture and stand as a list under the verdict that scrolls (`SceneAnnotationLayout.arrange`; "under the why line"
     until 28 November 2026, when the why line went, D-UI-19 item 2).
  3. **The figure does nothing without a reason** (SceneRendering 3.22.0). What Roger saw: after ten minutes of sitting still
     the scene's posture becomes reading or resting, both seated on the ground since 10 November, and the figure went from a
     stride to the lowering clip in 0.03 s; and Home acted the sitting out again on every launch. Now:
     - while it walks or runs it only walks or runs;
     - a change of level is bridged: the stride stops on a planted foot, the figure stands for a beat (about 0.85 s), then
       lowers itself; from a seat it rises, stands a beat, then steps off;
     - Home never acts out a change nobody watched: when the picture comes into sight the figure is already in its posture;
     - standing, four calm gestures remain (a look around, a shift of the weight, a deep breath, a look up at the sky), the
       first within 2 to 4 s and then every 6 to 14 s (the older man 8 to 16 s). The kick at a pebble, the shrug, the head
       scratch, shading the eyes, the nod and the idle stretch are gone. The deeper breath and the breeze between gestures stay
       as they were: they are what answered "it sometimes feels stuck" (9 November), and the stillest second of a standing
       minute still moves.
     - the lowering hands over to the seat without the near hand crossing a gap (14 November: on the steepest slope the hand
       overshot and the forearm tore for a tenth of a second; `sit_ground_down`'s near hand now ends where the knee is on a
       middle slope, and the probe watches the hand-over and the rise on every slope).
     The engine's decision of the posture is unchanged (SceneEngine is untouched). This narrows the lively standing table Roger
     approved on 10 November; his words of 13 November are the reason.
  4. **A pose is judged by eye on every body and every slope, not on the child alone.** Checking item 3 showed that the resting
     seat of the grown-up and the older man is wrong on the steeper slopes (an arm over-folded, the limb's strips fanned at the
     shoulder or the elbow), and has been since Release began drawing those bodies (SceneRendering 3.19.0): the seam check
     gated the child only and the contact sheet showed the gentle slope only. From now on a posture's evidence is a sheet of
     the three bodies on the four slopes at the phone's scale, and the probe's seam check gates every body. The state of that
     fix is in `docs/progress.md`.
  5. **An action is ours to animate: what it brings out is repaired or hidden (14 November 2026).** Roger, after the seat and
     the new actions: "这个姿势还是穿透模型了，你要深度理解每个部位的作用，适当补充（隐藏）一些部位来让动画动作变得丝滑。现在这些动作还远远不够，
     过于僵硬，你要当作自己的动画一样去做" (the pose still cuts through the model; understand what each part does and add or hide
     parts so the motion is smooth; the actions are far from enough and too stiff; treat it as your own animation), then
     "主要是你要修补（隐去）一些根据特定动作儿发生的细节，这要你完全理解人物与动作。目前这个还是像木偶一样" (mainly repair or hide the details
     a given action brings out, which takes a full understanding of the figure and the action; it is still like a puppet).
     The lead's decisions, his to overrule:
     - an action is judged as an animator would judge it: films at 0.1 to 0.2 s and 2x close-ups of what Release draws, on
       three bodies and four slopes; a check that passes is not the look;
     - what an action brings out is sorted (what was underneath and is now in the open; joints at deep bends; contacts and
       props; cloth; motion) and cured by a rule in the rig that the pose drives, not by a key in one clip, wherever a rule
       can do it;
     - cloth is cloth: the long coat hangs from the hips to the ground and is no plate on the thigh; the scarf's tail falls
       once it has lost its support;
     - a prop stays in the hand for a reason: the older man keeps his stick to sit (he lowers himself on it, it leans on his
       shoulder while he sits, he draws himself up on it); the reader looks at the book they hold, and the book is drawn as
       a book;
     - an action has weight and an order: the lowering and the rise are choreographed from sheets (a look down and a breath
       first, the hand to the ground before the hips land, a give at the landing; rising, hips, then chest, then head), and
       the idle gestures are keyed from beats with the eyes leading;
     - the illustrator's art is repaired only with her own pixels (the arm's shadow lifted out of the child's coat with her
       own wash, recorded as interim; D-UI-2 holds), and the art brief asks her for the part painted evenly.
     What is in and what is still open: `docs/progress.md`, "The figure as our own animation".
- **Left for later, said plainly:** the stretch at a focus session's end still starts from a stride without a bridge (a cued
  moment with its own path); the stop takes 0.4 to 1.3 s (the
  player's own, not retuned); rising from a seat to walking takes 5 to 6 s in all, which may feel slow on a phone; the leaders
  arrive with their notes rather than being written stroke by stroke (moot since 1 December 2026: the notes and their leaders
  left the scene Home, D-UI-23).
- **Unchanged:** D-UI-19's structure (the scene Home behind its Beta-only switch, the notebook, the pages), the 30 frames a
  second cap and every frame-rate constant, no generated imagery.

## D-UI-21 The figure as drawn frames: AI-made imagery allowed for the figure's animation, a prototype first (16 November 2026)

- **Roger, 16 November 2026,** after the round of D-UI-20's decision 5: "我感觉这条思路不论做得再丝滑，还是通过一个骨架驱动，但是
  如果你直接做成那种风格统一的动画，然后根据画师的原版去推断其他角度长什么样，然后直接把它做成活灵活现的动画，当然也要遵守一些
  我们软件的限制，这样的话是不是会好一点？…不如用 AI 的分析和预测去补齐这个矩阵，而不是说去在骨架上打磨" (however smooth it
  gets, it is still parts driven by a skeleton; make animation in one style directly, infer the other angles from the
  illustrator's originals, keep the app's limits; let AI analysis and prediction fill in the matrix instead of polishing the
  skeleton). Asked whether "no AI imagery" should be opened for the figure's animation: "需要放开，我感觉骨架路线优化的再好也是
  人偶的感觉" (it has to be opened; however well the skeleton route is optimised it still feels like a puppet). He named the
  tool, Dreamina on his own account, asked for a prototype example ("按你的最优思路做好拿一个proto例子给我看"), and set who does
  what: "基础干活让opus，fable来定方向计划" (Opus agents do the basic work; the lead sets direction and plans).
- **Status:** the exception is an owner decision. The method below is the lead's proposal and is judged on the prototype;
  nothing in the app changes until Roger has seen it.
- **What changes in D-UI-2:** for the figure's animation, frames may be made by an AI model from the illustrator's
  originals. D-UI-2 stands for everything else (the scenery, the icon, the UI's own drawing; since 25 December 2026 one
  more picture is allowed, the coast behind the person, D-UI-27). Open, Roger's to settle:
  whether generated frames ship as they come or after the illustrator has corrected and approved them (the lead recommended
  the second).
- **The illustrator's agreement:** Roger, 16 November 2026: "她已经同意" (she has agreed to her originals being used as the
  reference). The research of that day found that without a written agreement the copyright in her paintings stays with her
  (mainland China, the United States, the EU alike) and that the generator's terms take a broad licence over what is
  uploaded, so the lead recommended a short written note of her agreement (which tools, credit, whether she approves the
  frames, whether her work may be used for training); whether to write one is Roger's to decide.
- **Why the lead agrees about the ceiling:** every part is one fixed painting that the skeleton moves, so shapes that should
  be redrawn when cloth, sleeves and legs overlap (the seat) cannot change; and the illustrator painted one side view
  standing, so the figure cannot turn. Polishing does not remove either.
- **Method (proposal): the skeleton is the director and the blocking, no longer the picture.**
  1. A character sheet from her originals (side view first; a three-quarter view once she or Roger has approved one).
  2. The rig exports an action's key poses and its timing; the model does not invent the action.
  3. The model repaints the keys as whole drawings in her style and fills the in-betweens, at about 12 drawings a second
     (hand-drawn animation's usual rate, inside the 30 frames a second cap).
  4. Rulers on every frame: her palette, the silhouette against the blocking, flicker in the face, the feet on the ground.
  5. In the app, a frame player beside the rig: the engine's posture and the stage's bridging rules decide what plays, as
     now. The seats first (longest on screen, most wrong); the walk stays rigged for now (Roger chose it as natural, and it
     follows every slope).
- **Known costs, said plainly:** the matrix is large (three bodies, a dozen actions, four slopes: some thousands of frames,
  tens of megabytes if nothing is done about it); generated frames can drift from frame to frame and can look generated
  (Roger rejected the generated icons for that, D-UI-11); the generation happens outside the repository, so its inputs,
  prompts, model names and outputs are recorded with the frames.
- **After the research of 16 November 2026** ([research](../research/2026-11-16-figure-drawn-frames.md),
  [plan](../plans/2026-11-16-figure-drawn-frames-plan.md); Roger had asked: "原画可以做成角色参考，之后的动画动作有ai来演算制作，
  如果需要补齐图片dreamina来？。或者看一下网上类似项目的实现方式，资料找的齐全确保"): his division holds with one change. The
  original as the character reference is what every documented pipeline starts from; the action should not be the model's
  own invention, which is where the others' drift comes from, but the rig's; the model paints. Nothing comparable has been
  published for a painterly character, so the prototype decides. The method above is amended: drawings are shown at 15 a
  second for an action and 10 for a hold (12 does not divide 30); paper grain is one still layer over the figure, so it
  cannot boil; other angles are drafts for the illustrator to correct, one view at a time, and are not part of the
  prototype; three routes are compared on the same blocking (repainted keys carried over the rig's render; the generator's
  video model with pinned first and last frames, and with the blocking video as motion reference; a second generator as a
  control if Roger wants one).
- **The workflow** (Roger: "主要看你和dreamina那边怎么形成一个工作流"): the lead writes each generation as an instruction with
  its files; an operator session on a cloud environment whose network may reach the generator drives its web page in a
  browser Roger signs in to himself; results come back through a working branch (`claude/v3-frames-ops`, never merged) and
  the lead's tools take them in. Every generation is logged (model, references, prompt, settings, credits).
- **Prototype:** the child sitting down, resting and rising, as drawn frames beside the rig's version at the phone's scale.
  Roger, 16 November: "把新的思路上到git，晚上和操作员沟通把工作流跑好醒来我要看到一个proto".
- **Unchanged:** the 30 frames a second cap, no third-party packages in the app, the privacy position, D-UI-19's structure.
- **The Home Screen prototype (17–18 November 2026; the Internal and Beta builds only):** a second widget, "drawn figure
  (prototype)", draws the Hillside Walker's picture with the figure as one of six drawn stills of the child, chosen by the
  figure's state (17 November; `docs/progress.md`, "The drawn figure on the Home Screen"). Roger, 18 November, after TestFlight
  1826.2: "手机桌面上的widget完全不在动" (the widget on the Home Screen does not move at all) and "不是放了一个解法在git里面钻了一下篓子吗"
  (didn't we put a way through the gap in git?). Since then the walking drawing plays a one-second loop of AI-made frames (Veo 3.1
  image-to-video from her walking child, `Widget/DrawnFigure/PROVENANCE.md`) with that
  technique (the timer-font lanes of `examples/widget-animation-mvp/`, plan A of the widget animation plan: a transparent figure
  tile over the live picture, at the still's place), continuously while the widget is on a full-colour Home Screen, small or
  medium; everywhere else (tinted and clear Home Screens, StandBy, the Lock Screen, Always-On, Reduce Motion, a sketched figure)
  and for every other drawing, the still. Roger, the same day: an MVP that shows the motion is enough, the walk first, the stand
  only if it comes for free. It skips the plan's gate 0 (the phone test) at his request, for the prototype only: the frame
  delivery, memory and power measures are still owed before any of it reaches the Hillside Walker or Release, which carries
  none of it.
  Amended since (the code is the record, WidgetCore's `DrawnFigureMotion`; the outside review's W-28, 20 November 2026): every
  drawing moves (18 November), the fine walk and stand and the tired yawns as multi-second sequences (19 November), on relay
  lanes (the loops too since 20 November), in every Home Screen style, StandBy, Low Power Mode, over a sketch and over a
  placeholder (Roger, 20 November: "w3不要停，别管低电量"); the still stays for the beta Settings' switch ("Moving widget figure
  (beta)"), Reduce Motion, Always-On and a clip the bundle cannot play. Release compiles none of the widgets' code or words and
  bundles none of their drawings and fonts; its package code holds their arithmetic and decisions, unreachable, and its strings
  catalog the beta Settings rows' words (`tools/check-release-harness.sh`, section 1).
- **The drawn widget is the test builds' one Home Screen widget (Roger, 18 December 2026).** The day before he had asked for a
  gallery with only the finished widgets ("能不能把多余的widget删掉就只剩下成品"); asked which of the two left is the finished
  one, the still Hillside Walker or the moving drawn widget, he answered: "只留会动的" (keep only the one that moves). So in
  the Internal and Beta builds the drawn widget is the Hillside Walker on the Home Screen: it carries that name ("Hillside
  Walker" / "山坡小人", no "prototype" in it) and its description, and the painted scene's widget keeps only its Lock Screen
  sizes there. The motion test is in the Internal build alone (17 December). The public Release build is unchanged: its
  Hillside Walker is the painted scene in all five sizes, and none of the drawn widget ships in it. Not decided by this:
  taking the drawn figure to the public build, and which widget kind would draw it there
  ([handoff](../handoffs/widget-animation.md), "One Hillside Walker on the Home Screen").
  **Decided on 28 December 2026 (D-UI-34):** every build has the drawn widget, in its own kind; what this entry says of Release is history.

## D-UI-22 Let the layout explain: no secondary text the layout or the control already says (25 November 2026)

- **Roger, the evening of 25 November 2026 (Seattle),** after using TestFlight 2153.2, in his words: "Avoid unnecessary secondary
  labels and descriptions. Let the layout do the explaining." "避免不必要的支持文本、描述性文本和冗余的 UI 微缩文本。"
- **The rule.**
  - The layout explains grouping. Titles, controls and their placement say what a part is for.
  - Text that only repeats them goes: a caption under a clear title, a hint beside a clear button, a footnote that restates
    the screen.
  - Amounts, units and saved state stay.
  - The consequences of paying and deleting stay.
- **The test, for every screen, after the text is removed.** A person on their first visit can point at where to tap next and
  say what will happen. If they cannot, change the layout or the button's words, not add text back. The product carries the cost
  of explaining; it is not passed on to the person.
- **How to apply it.** Think from first principles: the real goal of the screen, its constraints, and what success looks like.
  Do not keep a label because apps usually have one.
- **Status.** The rule is adopted. The audit of every screen's text and the per-screen changes follow, starting from the 2153.2
  feedback (progress, 25 November 2026). Existing decisions that put words on a screen (D-UI-12's verdict and why line, D-UI-20's
  notes on the picture) stand until a change to them is decided. Both have since been changed: the why line on 28 November
  2026 (L1, below) and the notes on 1 December 2026 (D-UI-23: Roger removed them from the scene Home, so the picture carries the
  verdict alone).
- **28 November 2026, about 13:00 Seattle:** Roger decided the audit's seven items that touch recorded decisions, after before
  and after mockups (`docs/reviews/2026-11-25-ui-text-audit.md`, section 4). Done: L1 (the scene Home's why line removed, the
  notes stand; D-UI-19 item 2), L6 (the picture glosses removed; D-UI-19 item 6), L12 (the tour in Home's names; D-UI-19 item 6),
  L13 (the focus card's progress word for VoiceOver only; D-UI-9, D-UI-10), L14 (the end sheet without the cost sentence and its
  caption; D-UI-10). Not changed: L3 ("Start focus" and its first-use lines) and L4 (the handle's caption for the first three
  openings). D-UI-20 item 2 reworded. The audit's other rows are not part of that pass.

## D-UI-23 The scene Home: the figure from drawn frames, no notes over the picture (1 December 2026)

- **Roger, 1 December 2026, about 15:30 Seattle,** after the drawn packs were nearly done, in his words: "现在的情况是动画做了个
  七七八八了，我需要让你就是手机里人在跑步的也按动画来去做，然后小组件的话就是一个动画的缩减版，因为现在 App 里面，一是人还在用骨架，
  我非常不喜欢那个骨架，然后因为骨架的那个跑步的动作啊什么的都十分僵硬。第二点的话就是，人上面有那个 energy you today recovery
  那些东西，完全就是一个累赘，完全就是遮住的，一点用都没有。那一块要整个去掉，就整个 app 给它做的干净一点。"
  (The animation is mostly done; the figure in the app, running included, should move from the drawn animation, and the
  widget play a reduced version of it. In the app the figure is still the rig, which he dislikes: its run and the rest are
  stiff. The notes over the figure, Energy, You today, Recovery, are a burden that covers it; remove that whole block and make
  the app cleaner.)
- **The figure.** On the scene Home (the Debug, Internal and Beta builds) the figure is drawn from the drawn frames, moving and
  still, and no longer from the rig: the clip the day's state plays at the day's age, at 15 drawings a second (the child's
  two sequences at 10), a change of clip a 0.3 s dissolve, since no drawn in-between leads from one action to another
  (Roger's plan page, item 1). What plays (`SceneFrameReels`) follows the widget's table: the grown-up's and the older man's
  walk, stand, seat and run (the older man walks where he would run), tired and recovering as their fine clips until those are
  drawn; the child's walk with a stop to stretch, his yawn when tired, hands on knees after a workout. This replaces D-UI-21's
  step two ("first only the grown-up's walk"): every drawn clip at once. The widget keeps the same drawings, reduced (10 a
  second, 3x tiles). The classic Home of the App Store build, the onboarding example and the Notebook's heads keep the rig's
  drawing until the drawn figure is cleared for release (Roger's call; the illustrator's consent was settled on 5 December
  2026, owner to-do 3). Cleared on 28 December 2026 (D-UI-34): the App Store build draws what the Beta draws.
- **The notes.** The four notes on the scene Home's picture (Energy, You today, Recovery, Day so far; D-UI-19 item 3, D-UI-20
  item 2) are removed with their leaders and their list form; the onboarding tour's example drops its two notes too (plan
  page, item 4). The readings stay one swipe away, on the Notebook's Today tab and their pages; a tap on the figure still
  opens You, today, and one on the sky's piece Energy.
- **Open (plan page of 1 December 2026, items 2, 3, 5):** the order of the next drawn clips (the grown-up's and the older man's
  tired and recovering clips, the sit-down and stand-up, the older man's run, small gestures), each batch with his go; one
  drawn widget in the test builds instead of three; when the App Store build moves to the drawn figure.

## D-UI-24 Four kinds of slope: downhill, flat, uphill, very steep (2 December 2026)

- **Roger, 2 December 2026, about 00:35 Seattle,** in his words: "那个路的坡度要有下坡、平地、上坡和很陡坡，然后选 A 就去测试吧"
  (the road's slope must come in four kinds: downhill, flat, uphill and very steep; build it and send it to test).
- **The four kinds,** one per morning tier, set once each morning and fixed for the day as before:
  - Go: a downhill, −6° (until then flat, 0°);
  - Steady: flat ground, 0° (until then a gentle slope, 5°);
  - Care: an uphill, 11° (unchanged);
  - Recover: a very steep slope, 18° (unchanged angle).
  A missing tier draws Steady's flat ground, dashed. Which tier a morning gets is unchanged (spec 6.5, the display tier), and so
  is the rest of the picture. The angles are screen angles, not physical slopes.
- **Downhill** descends from the upper left to the lower right, the way the figure faces and walks: on a Go day the figure
  starts at the top of the road and walks down it. The road's low end stands on the same ground line on every tier (an uphill's
  left end, a downhill's right end), so the room under the ground is the same on every slope: the Notebook's handle on the scene
  Home, a widget's bottom edge.
- **The figure on a downhill** walks, stands and sits on it as on the other tiers (the walk takes the downhill as the parts lab
  carries its uphill rules below level: shorter steps, the heel landing nearer the hip). Three rules of the rig change below
  level only (level ground and uphill are as before): a stop takes as long as on level ground, so the trailing foot does not swing
  up faster than a stride; the older man's stick stands a little nearer him, so it stays on the ground as his chest lifts; and the
  grown-up's hands resting on his legs are carried straight down the front of the shin, so they rest near his knees without
  jumping as he breathes.
- **The words** (plain words, no confidence wording: D-UI-22 and the 20 November rule): "Downhill", "Flat", "Uphill",
  "Very steep" (下坡、平地、上坡、很陡的坡; 很陡 in the Slope page's four cells) in VoiceOver, the Lock Screen's line, Home's summary,
  the Slope page, the tour and the rhythm settings; the Slope page's conclusions name the slope ("so the slope is downhill",
  "所以是下坡"). VoiceOver's position words name the day's road, not a climb: "just setting out", "halfway", "nearly there" (刚出发、
  走到半路、快到了; "halfway up" and "near the top" until then). The Notebook's slope marks are a downhill, a level line, the
  uphill and the very steep one.
- **What it replaces.** The picture-combinations plan's item 2 (10 November 2026) proposed a downhill as a fifth step, beyond the
  flat, on a preregistered subset of Go mornings. Roger's four kinds answer its open question the other way: every Go morning is
  the downhill and the gentle slope goes, so no rule picks downhill mornings (the replay lab's part A stays as evidence only).
- **Built** on `claude/slope-four` (SceneEngine 3.14.0, SceneRendering 3.30.0 there, 3.31.0 since its merge with the idle minute); stored values are unchanged (`SlopeTier`'s raw
  values). Pending: the Mac round and Roger's look on his phone (progress, 2 December 2026).
- **The drawn figure meets the ground on every slope** (2 December 2026, SceneRendering 3.32.0; Roger: "坐着和走路的自然的地面接触",
  and after a first try, "脚就穿进了地里，然后手和屁股撑在完全没有的这个地方"). Whatever touches the ground touches the line, on all
  four slopes: the planted foot, both feet standing, a seat, the child's hand on the ground behind him, the older man's stick;
  nothing sinks into the hill; a walking foot in the air and a run's flight stay in the air. Where the drawing itself puts a
  contact off the line (the far foot drawn a little higher, for depth; the child and the older man seated over the ground), it
  stays as drawn until it is redrawn: Roger, 2 December 2026, "先保留，以后重画" (keep it, redraw later), since pulling it by
  program stretches a leg or a coat by a quarter or more. On the scene Home the drawn frames
  bend for the slope: the legs follow the ground and the body stays upright, as the rig's legs do; a seated figure turns with
  the slope and leans back a little. The drawn widget, which cannot bend its frames, stood on a short level landing in the
  road, easing into the slope on each side; since 4 December 2026 (Roger: "坡度完全没有看到", the slope not seen at all) its
  whole figure is bent to the slope, upright, and the line runs straight under it (since 28 December his face stays straight:
  D-UI-33). How: [handoffs/drawn-home.md](../handoffs/drawn-home.md),
  "The ground", and [handoffs/widget-animation.md](../handoffs/widget-animation.md), "The landing".
- **The drawn figure leans into the slope** (6 December 2026, SceneRendering 3.35.0; Roger chose A after the 18° sheet and the
  child's walk on 18°: "a看着可以", A looks fine). On the scene Home the walks and runs lean into the road from the ground point,
  0.3° a degree of slope: forward up an uphill (3.3° on Care's 11°, 5.4° on Recover's 18°) and the same share back down Go's
  −6° (1.8°), as people lean into a climb and back on a descent. Stands, seats, crouches and yawns stand plumb, and so does the
  child when he stops to stretch. The feet stay on the line, nothing bends (the older man's stick stays straight), and the eyes
  stay level, so nobody looks at the ground. The widget's figure stays upright (leaning it would need its frames baked again
  for each slope; not asked for). How: [handoffs/drawn-home.md](../handoffs/drawn-home.md), "The ground"; the proposal and its
  pictures' description: [reviews/2026-12-05-slope-lean-proposal.md](../reviews/2026-12-05-slope-lean-proposal.md).

## D-UI-25 A clear first minute: the picture explains itself, and touching it answers (24 December 2026)

- **Roger, 24 December 2026, about 22:30 Seattle,** in his words: "用户点进去，那些操作系统莫名其妙的，然后解释也有点沉浸在自己的世界里，就是用户体验后完全不知道
  这事在说什么"; "widget 的交互性不足，就是完全就走一下然后就不动了"; "有些隐私的，就是过于隐私了，想要点一下它才能打开，我觉得这个就完全没必要"; "body age 也是显示的
  太保守了 … 而且我觉得 body age 就不用写 likely range，就直接说我根据我们的公式换算你的 physical age 是几岁就行了"; and first how people receive, understand and
  touch the information, then the character's animation. He asked for experts from other fields to work it out together, before the promotional videos of
  about 15 January 2027.
- **The rules.** The specification, with every word, size and state: [the plan](../plans/2026-12-24-clear-first-minute.md). In short:
  1. **One name per reading, everywhere:** Recovery (the hill; the last 7 nights), Energy (the sky; now), You today (the person; last night), Steps, Body age.
     A picture word stands only beside its meaning ("Rain: low energy until about 5:00 PM"). "Age", "younger" and "older" belong to Body age alone.
  2. *(Taken back on 25 December 2026: D-UI-29.)* **The picture is labelled in the foot card,** never over the figure: three cells, Energy now, 7-night recovery, Last night, each with its value. Touching a
     cell, the sky, the road or the person makes the headline answer, with a number beside the person's usual under it; a second touch opens that reading's page.
  3. *(Without the three choices since D-UI-29.)* **The first screen after install is the picture itself,** on a sample day with three choices (Rested, Usual, Worn out). No tutorial. "Use my data" or
     "Look around first": whoever looks around first is asked for nothing.
  4. **Nothing needs a tap to be revealed.** Body age opens at once: one number, "By our formula, your body age is", without a range, a band or
     "on par". One switch in Settings hides it. The number itself is less cautious with AgeEngine 3.8.0 (plan section 4; Roger's yes on 25 December): a typical person reads
     about their real age instead of two years older, a fit one younger. Without a cardio fitness reading there is no number.
  5. **The widget says one sentence and answers a tap:** its sky carries one line, last night's hours until 11:00 and the day's sentence after that. One touch
     turns the line into the person's number beside their usual and names the sky ("Medium energy") and the hill ("7-night recovery: low") for ten seconds;
     the next touch opens the app. He walks by day and sits only for a reason.
  6. **True in every state** (four independent reviews, 25 December; plan 3.14). "Last night" is said for 20 hours after that night ended and of no other night.
     Home always has a headline: on a day without advice it is what the person would answer. "Waiting" stands only for what will come. Whoever says no to Health
     is not read, and is not asked for a birthday instead of a night.
  7. **The focus button says what a press starts, and for how long:** "Focus 40 min" / 专注 40 分钟, with a timer for its mark in place of the open book (Roger, 25 December, about
     11:14 Seattle). The minutes are the day's own (Go 50, Steady 40, Care 30, Recover 25; the person's own from Settings, or what a settled comparison found, before these), and the stretch that begins
     with the press always has them: the personal comparison varies the walks and the stretches after it (Experiment 1.3.0, [the paper](../plans/2026-12-25-focus-first-stretch.md)). While a workout is
     recognised, whose session has no stretches, the button says "Start focus". So does the widget's, which does not know the person's own times; it has the same timer.
- **What it replaces.** D-UI-10 item 7 and A4 (body age hidden on every visit) and D-UI-14 item 1's veil; D-UI-12's page headings for these readings and its
  slope words Go, Steady, Care and Recover as visible words (the engine's tiers keep their names); D-UI-19 items 4 and 6 as far as they name the sheet
  ("Notebook" becomes "Details") and the onboarding pages; the tap behaviour in D-UI-23 (a touch answers first, the second opens); the visible words of
  D-UI-24 (Downhill, Flat, Uphill, Very steep) as names for a reading; the words "Start focus" on Home, which Roger had kept on 28 November (UI text audit, L3; the amendment
  under D-UI-10). D-UI-23's rule stands: no notes over the picture. D-UI-22 stands: a label is added
  only where first-time users could not tell what a part is for, which its own test asks.
- **Evidence.** [What first-time users understood before the change](../research/2026-12-24-first-time-user-test.md); the
  [fitness reference](../research/2026-12-24-fitness-reference-check.md) for the new body-age formula (AgeEngine 3.8.0, plan section 4).
- **Status.** Built on `claude/clear-first-minute`; checked on Linux, not yet on a Mac or a phone. Roger got the pictures and a page to tap on 25 December, with three questions, and
  answered at about 11:14 Seattle: "三件事都按建议" (all three as recommended): the new formula stays (AgeEngine 3.8.0), the focus button of item 7, and a public TestFlight link for at
  most 200 people ([public-test.md](../release/public-test.md)). The words in the foot card and in the widget's sky, the walking by day and the names were in what he was shown; he asked
  for no change to them. Nothing is merged before a green Mac round and his yes to the merge.

## D-UI-26 The hill is one straight line from edge to edge (24 December 2026)

- **Roger, 24 December 2026, about 23:30 Seattle,** on the first pictures of D-UI-25: "你这个坡度的话，它只有一小段坡，我想整个坡贯穿这个平面 … 比如说上坡就是从左边端到右边端
  都是一个上坡，而不是说一个平面然后折线，这样的话看着不太干净" (only a short piece of it slopes; the slope should run through the whole picture: an uphill climbs from the left
  edge to the right edge, not a level piece and then a bend, which looks untidy).
- **The rule.** In every picture with a ground (Home, the sample, the widgets, the Lock Screen's picture) the ground is one straight line from the left edge to the
  right edge, at the slope's own angle. No level run-in, no level top, no corner.
- **What does not move:** the four angles of D-UI-24 (−6°, 0°, 11°, 18°), the stretch of the line he walks, his size, his feet on the line. He stands where he stood;
  the two level pieces became slope.
- **What gives way:** the sky's piece keeps clear of the line by a rule (on a steep hill it stands a little nearer the middle), and the Lock Screen's flat picture draws the
  same four slopes at 0.55 of their angle, because its 72 points of height leave no sky over a true 18°.
- **What it replaces.** The polyline of the hill since D-UI-13 (level, slope, level) and what is left of the drawn widget's landing (D-UI-24): nothing in the road
  turns any more, so nothing needs a landing.
- **How:** the plan's [section 3.11](../plans/2026-12-24-clear-first-minute.md).

## D-UI-27 The coast behind the person, moving back with the steps; its bay is an AI-made picture (25 December 2026)

- **Roger, 25 December 2026, about 18:09 Seattle,** on the sample page of D-UI-25: "包括我之前我记得我优化了一下那个背景，就是显得更加精致，而且仍然能用，而不是像现在这种毛坯房，而且那个
  背景也能往后移动，不会显得人在原地踏步。你去 GitHub 找一下，就是不要把我以前其他 agent 更新的全都忽略了" (the background he had refined before, more delicate and still usable, not the bare
  shell of now; it can move backward too, so the person does not seem to walk on the spot; find it on GitHub, and do not ignore what his other agents did).
- **What had happened.** The coast is on `codex/recommended-coastal-walk` (14 December). The review videos of 15 December showed the new grown-up and older man walking on it, the road following their feet; asked
  whether that version may go into the app, Roger said "可以，放进去吧" (yes, put it in). Only the people went in: on 16 December the lead session answered "in place, no scrolling road" for him and wrote it down among the "choices made without Roger", without
  telling him in plain words. That answer is withdrawn.
- **Roger's yes,** the same evening at about 19:12, after a one-minute video and the sample page: "海边和新页面放进 app" (the coast and the new pages go into the app), to the question whether the
  moving coast, its AI-made distance included, and the new pages may go in when they are ready.
- **The rules.** The specification with every measure: [the plan](../plans/2026-12-25-coast-and-pages.md), section 3. In short:
  1. **The picture:** a bay with a lighthouse, low dunes, a sand road and grass in front, in place of the washed hill and its pencil line, wherever the scene Home and its pages draw it (Internal
     and Beta, as the drawn person). The road is still one straight line from edge to edge at the day's slope (D-UI-24, D-UI-26); the bay stays level.
  2. **It moves with the steps:** the road moves back by exactly what the planted shoe covers, drawing by drawing, so shoe and road never part. The bay moves at 0.061 of the road, the dunes at
     0.29, the grass in front at 1.18. The older man's road is slower because his steps are.
  3. **When the person stops, the coast stops:** sitting, standing, a yawn, Reduce Motion, every still picture.
  4. **What is not known yet stays unpainted:** without a recovery reading the road is pale, level and dashed; without an energy reading the bay is pale and has no sun, cloud or rain.
- **AI-made pictures, what this opens and what it does not.** The bay (`bay.jpg`) is AI-made, as that branch says; how the sand, the dunes and the grass were made is not recorded there, nor is the
  image tool or its terms (`tools/coast/source/PROVENANCE.md`). Roger's yes covers this coast as he saw it. A second place, another season or a repainted plate is a new decision; for all other scenery D-UI-2
  stands.
- **What it replaces.** On the scene Home: the painted hill, its pencil line and washes (D-UI-13, D-UI-18) and D-UI-16's "walks in place"; the first of the choices in
  [v4-integration.md](../handoffs/v4-integration.md). Release, the classic Home, the first screen's sample in Release, the Lock Screen and, until they have a coast of their own, the Home Screen
  widgets draw as before. (Release has the coast as the others since 28 December 2026, D-UI-34.)

## D-UI-28 A page answers first: how am I, against what, and what do I do today (25 December 2026)

- **Roger, in the same message:** "我要改的不是主页 AI， 而是用户点进 UI 之后的理解程度" (what he wants changed is not Home but how well people understand after they tap into the UI). His yes is the one of D-UI-27.
- **What was measured.** Readers who saw only screenshots, AI-played first-time users, three to a version: of the Recovery page as it was, nobody could say what to do today; of the new one everybody could.
  Real people read it on 5 and 6 January.
- **The rule, one order for every page behind a touch** (plan, section 4): the touched part close up and alive, with the page's name on it; the answer as a sentence; the number beside the person's usual;
  **a blue box that says what to do today, never missing where there is a reading;** the picture's scale or the last nights; and "How it's calculated", folded, which keeps every number that was there before.
- **The page never says another thing than Home.** The headline is the answer to the touch, and the blue box never contradicts the day's advice.
- **Plain words first, science last** (Roger, the same evening at 19:16): "点进去不要出来一些莫名其妙的数据 … 像什么 steady energy 就根本就看不懂是什么，然后 cloudy 和 rain 的比例啊什么的也看不懂 … 点 recovery 它出现个
  steady 58 ms，用户根本就读不懂这些 … 如果用户想进一步看的话，再列出科学数据，不要说去直接来一套莫名其妙的看似严谨的东西去吓唬用户 … 这个 app 设计的初衷就是用简单的图示意象来表达一些复杂的信息，然后复杂的信息除非用户想看，不然的话
  大多数时候是放在最后优先级的" (nothing inexplicable after a tap; scientific data only for whoever wants to look further; the app says complicated things with simple pictures, and the complicated part comes last). So before the
  fold there is no ms, no bpm, no per cent, no range, no line chart, no status word without a subject and no weather word as data; all of that stands behind one closed row, "See the numbers" (plan, section 4.5).
- **What it replaces.** The order of blocks of D-UI-12 and D-UI-19 on the pages for Recovery, Energy, You today, Steps and Body age. The notebook's look (paper, pen, cards) stays: "页面什么的设计的也挺好，但是用户就是看不懂"
  (24 December).

## D-UI-29 Home stays as clear as it was; one touch opens the explanation (25 December 2026)

*(Home's sentence, its two buttons at the top and its foot card: taken back on 26 December 2026, D-UI-30. The touches on the picture and the caption stay.)*

- **Roger, 25 December 2026, 19:16 Seattle:** "主页那个 rested usual workout 这几个按键不需要，就是主页要保持清晰，像原来的一样，只是说你点进那些解释要易读一点" (the buttons Rested, Usual and Worn out on Home are not needed; Home has to stay
  clear, as it was; only the explanations behind a tap have to become easier to read). About an hour earlier: what he wants changed is not Home (D-UI-28).
- **The rule.** The scene Home is the date, Details and Settings, the day's sentence, the picture, the grabber and a foot card with two buttons. Nothing is added to it to explain the picture: the picture is touched, and the page behind explains.
  The specification is the plan's [section 8](../plans/2026-12-25-coast-and-pages.md).
  1. The first screen and the sample day show one day, without choices. The three days can be tried in "How it works", in Settings.
  2. The foot card has no row of cells. Under the headline stands nothing.
  3. One touch on the road, the sky or the person opens its page. The page's first sentence is the answer.
  4. One caption under the grabber, where "Swipe up for the Notebook" stood, says that the picture can be touched, until it has been, for one day at most.
- **What it replaces.** Of D-UI-25: item 2 (the labels in the foot card, the headline that answers, the second touch) and the three choices of item 3, on Home and on the first screen. Its names, its sample day in place of blank paper, its widget, "Focus 40 min" and
  the headline on every day stay.

## D-UI-30 Home is the picture; whatever explains or offers is one touch or one pull away (26 December 2026)

- **Roger, 26 December 2026, about 00:01 Seattle:** the focus button on Home goes ("没人会实际去使用"), "How do you feel?" becomes the notebook icon alone, for whoever wants to note something in the simplest way, the sentence at the top ("Take a 25-min walk")
  goes ("有点多余，因为就显得有点不简洁"), at the upper right the icon alone opens the details, without the word; the bar at the foot stays, because it says that one can pull up for more. The message in full is in
  [the plan](../plans/2026-12-26-picture-alone-and-living-widget.md), section 1.
- **The rule.** On an ordinary day the scene Home is the date, one icon for Details, the picture, the grabber and one small notebook icon. Words stand there only where they ask for something (Health not asked for, readings that cannot be read, a trial that
  ends, a landing card) or tell of something the person started (a focus session).
- **Where things went:** the day's sentence is the first line of Details; focus starts from a row at the end of Details' Today and from Shortcuts; Settings opens from Details' header. One touch on a face keeps the note and closes the sheet.
- **As built** ([handoffs/quiet-home.md](../handoffs/quiet-home.md), SceneRendering 3.44.0): the grabber and the mark for a note stand on one line 28 pt over the home indicator; the person is 1.12 of what he was; Details' title is the day's
  sentence and "Focus timer" the last row of its Today; one margin on every sheet Home opens. The classic Home (Release) is unchanged.
- **What it replaces:** D-UI-29's rule for Home (its sentence, its Details and Settings buttons, its foot card with two buttons); D-UI-25's "a sentence on every day" for Home. The touches on the picture, the caption that tells of them and the first
  screen after install stay as D-UI-29 has them.

## D-UI-31 The widget is a picture with somebody alive in it (26 December 2026)

- **Roger, in the same message:** "widget 的话，你就不要有其他的文字了，就是显示背景啊、人啊什么的，就是完全就是个画面。我想要用户觉得就是养了一个桌面宠物" (no words, a picture and nothing else; people should feel they keep a pet on their desktop), and "一定是要交互性拉满，多变性拉满，
  而且能体现这个人是活人的" (interactivity and variety at the maximum, and it must show that this person is alive), "这是对于 widget 和我们核心卖点的一个主要的要求".
- **The rule.** The Home Screen widget with the drawn person shows no word, no number and no button, in no state. He is larger (0.6 of the widget's height). He answers every touch with something he does, and does something else by himself every few minutes.
  VoiceOver keeps the words. The specification is the plan's [section 4](../plans/2026-12-26-picture-alone-and-living-widget.md).
- **What stays:** what his age, his gait, the hill and the sky mean; no tired gesture on a fine day; no props, no umbrella; 30 pictures a second at most (the widget draws 10). New actions are shown to Roger as videos before they are merged.
- **As built** ([handoffs/living-widget.md](../handoffs/living-widget.md), SceneRendering 3.46.0): with the finger come three pencil strokes over him, and a second or two later he turns his head to you and answers at the next join of his walk (that he turns it with the finger is built, and out of the widget since 29 December 2026, because the finger then went through to the app),
  each touch within a minute of the last gets another answer, and which comes first goes round. A new part of his day every half hour, with up to two short scenes a minute; he is seen to move in every minute, whatever the day is (29 December 2026, after the Beta 2905.2 stood still on Roger's phone: on a tired day and before the first data he walks too), sits in the hour before he sleeps, and sleeps from his bedtime (or 23:00) to 6:00. A touch beside him opens the app.
  What he does stands in one table, `tools/widget-bake/drawn-minutes/life.json`. **Built with all his drawings:** the forty-three new actions, and the turn of his head to whoever touches him, came in on 28 December 2026, about 18:50, after Roger had seen their films ("你先全都放进去吧"). The ground behind him stands
  still (D-UI-27's moving path is on Home); that it moves is proved and not built in ([handoffs/coast-widget.md](../handoffs/coast-widget.md)).
- **What it replaces:** the line in the sky, "Tap for more" and the three words after a touch (D-UI-25, 3.8 and 3.13). The Lock Screen's widgets and the Live Activity keep their words; so does the public build's painted widget until that build has the drawn
  person (it has him since 28 December 2026, D-UI-34).

## D-UI-32 The sun, the clouds, the rain and the moon are painted as the coast is (26 December 2026)

- **Roger, in the same message:** "我还不太喜欢就是这个手机界面里这个太阳和云朵的这个画，我觉得因为它这个画的风格有点突兀" (the painting of the sun and the clouds stands out).
- **The rule.** No ink line, no strokes for rays: soft washes with the bay's own colours, a soft light round the sun and the moon. They stay the same signs at the same places and are told apart by shape and lightness. Painted by our own code: the AI-made bay
  (D-UI-27) stays the one exception. The specification is the plan's [section 3](../plans/2026-12-26-picture-alone-and-living-widget.md).
- **As built** ([handoffs/soft-sky.md](../handoffs/soft-sky.md), SceneRendering 3.45.0): five pieces, sun, moon, cloud, rain cloud and rain, in every build and every picture with a sky, the Lock Screen's and the classic Home's too.

## D-UI-33 His face stays straight on a hill (28 December 2026)

- **Roger, about 17:05, having seen the widget's person wave:** "他脸是扁的 … 他上坡和下坡 … 整个脸是歪着的，就很不自然。你这一点要改一下" (his face is flat; uphill and downhill the whole face is crooked, which looks unnatural; change it).
- **What it was.** The drawings are made on level ground, and the widget slanted the whole of him to the road, from 4 December on. In profile nobody noticed; when he turns his face to you, 18 degrees of slant make it crooked. The drawings themselves are straight.
- **The rule.** On a hill the slope is in him where he touches the road and gone where his face is. No picture of him is slanted from his soles to his hair. The scene Home has kept to this since 2 December: only his feet and legs follow the road there.
- **As built** (SceneRendering 3.47.0; [handoffs/widget-animation.md](../handoffs/widget-animation.md), "His face straight"): one transform in the place of another, in the Home Screen widget that moves. No drawing, no font and no cost changed. Every other polish of the figure waits (Roger, in the same message).

## D-UI-34 The App Store build is the Beta plus the purchase (28 December 2026)

- **Roger, about 22:05,** on hearing that the living widget was not in the build that will be sold: "因为我的想法是测试版总是要放到正式版上的，这是不用商量的。" (what is in the test version always goes into the official one; that needs no
  discussion).
- **The rule.** Release = Beta + the purchase, and nothing else differs. Internal = Beta + WHOOP + the testers' tools. A thing that is not ready for a stranger stays off the branch; it is never held back from Release by a compile switch.
- **What held it back** was our own caution of November, no rule of Apple's. No official version was ever submitted, so nothing went out without them.
- **As built.** `LONGROAD_FREE` says one thing, that a build has no purchase, and two files read it (`App/BuildVariant.swift`, `Widget/WidgetStoreAccess.swift`). Release has the scene Home, the drawn person, the coast, the sample day as its first
  screen, and on the Home Screen the person who lives there; the painted scene's widget has the three Lock Screen sizes in every build. `BuildVariantGuardTests.releaseIsBetaAndThePurchase` holds the rule, and `tools/check-release-harness.sh` asks
  the same pictures, fonts and table of all three shipping builds.
- **The one state a Beta never reaches: the trial has ended and nothing is bought.** On the Home Screen he sits and waits, asleep at night, as on a day without data: nothing of the last day's state, no word over the picture, no answer to a touch,
  which opens the app; VoiceOver says "Unlock in Longroad". The timeline has its entry at the trial's end. Home keeps its locked page as it was, a page of the notebook with the lock card; it is to be drawn anew with the three-tier paywall.
- **The classic Home is compiled in DEBUG alone,** where the UI suite still runs on it. Turning the suite to the scene Home and deleting the classic one is step 3 of U-1 ([the UI plan's handoff](../handoffs/2026-11-24-ui-plan.md), "Open, for Roger").
- **What it replaces:** the lines on Release in D-UI-19 (item 8), D-UI-21, D-UI-23, D-UI-27, D-UI-30 and D-UI-31.

## D-UI-35 The widget's motion has no seam (1 January 2027)

- **Roger, about 14:50,** the first time the living widget moved on the phone: "它走着走着会卡顿2下 … 它那个路没在动，就是像人在原地踏步 … 交互也不够频繁 … 老人转头笑，它就非常诡异 … 动作包切换的快一点，而且切换要无缝，不是说卡一下然后瞬间切，然后以及人物形象的切换，不要人卡一下就突然从老人变成小孩了" (it stalls twice while walking; the road does not move, as
  if marching on the spot; too little happens; the older man's turned smile is uncanny; switches are to be quicker and seamless, and the person must not stall and suddenly be a child instead of an older man).
- **The rules.** The ground goes back with the steps and stops with them. Something happens every 5 to 12 seconds (our wording; replaced the same evening by D-UI-36). Nothing is swapped while it moves. Nobody is ever exchanged on the spot: one person comes, the other stays behind or goes ahead. An age that is not known changes nobody, on
  Home and on every widget (SceneEngine 3.16.0, `SceneParameters.drawnFigureAge`). The older man turns to us only to answer a finger.
- **Stays:** the touch and its answer, and the look of it all.
- **How:** [plans/2027-01-01-widget-film.md](../plans/2027-01-01-widget-film.md). **Roger's yes to the film,** 2 January 2027, 00:48: "可以放进小组件" (it may go into the widget). In the app since then (SceneRendering 3.50.0), not before.

## D-UI-36 Every act has a reason one can see (1 January 2027)

- **Roger, about 16:50,** on our list of 24 new acts: "我觉得你是有点凭空捏造，没有根据我们 widget 的特点和这个我们出发的本愿去设计 … 拐杖点两下地，它点两下干嘛呢？根本就没有动机 … 它是个健康 app，我们想把这个 widget 里的人做的活灵活现，而不是说做的莫名其妙就卡顿" (made up out of thin air, not from what our widget
  is or what we set out to do; the cane taps the ground twice: what for? There is no motive; this is a health app, and the person in the widget is to be vividly alive, not to do odd things and stall).
- **The rules.** What the person does comes from the owner's day. The unit is a small scene: a cause, an act, and on again, with the cause in the same scene just before the act. Joy answers a finger or the owner's own word. Nobody turns, looks or smiles at us unasked. Whoever stops does something one can
  see. Nothing is done for which the picture has no ground (no laces, no stones, no sea at the feet).
- **How a new act gets in:** the app has a signal or a state that starts it; somebody who was told nothing says what it is and why; Roger has seen it as film.
- **Not good enough yet: how it moves.** Roger, a minute after the yes: "就是动作搞这么僵硬诡异有点不像你的风格，我以为会完全丝滑仿真像真的动漫一样" (stiff and uncanny; expected fully silky and lifelike, like real anime). The scenes stay; their motion is made anew ([progress.md](../progress.md), the entry of 2 January 2027).
- **Ours, seen by Roger on the film:** on a good day plain walk lasts 10 seconds on average and never more than 14 (the older man 18, and 22), and a scene is several movements joined together.
- **The scenes, how they were found and what they stand on:** [plans/2027-01-01-acts-by-reason.md](../plans/2027-01-01-acts-by-reason.md). **Roger's yes,** 2 January 2027, 00:48: "可以放进小组件" (it may go into the widget). In every build since then (D-UI-34).

## 附：美术路线调研（2026-10-07）

五路调研加逐条核查的综合报告在 [ui-art-pipeline-research.md](../research/2026-10-07-ui-art-pipeline.md)。结论：D-UI-3 的路线成立；另有几处修订建议（试稿交过程文件、线稿与颜色分层、版权转让、草绿由画师提、坡沿线手画、色稿、人物动作的试验关卡与升级路线、小组件外观），都待 Roger 逐条定，定下的记为后续条目。

## 附：画面元素总表（2026-10-08）

画面上每个元素代表什么、背后的算法、多久变、缺数据时怎么画，按代码核对后的总表在 [ui-scene-elements.md](ui-scene-elements.md)。后续设计决定以它列出的现有定义为基础，新加的标「新增」（Roger 2026-10-08）。

## 附：全屏样稿与实施交接（2026-10-09）

按 D-UI-9 延伸到其余各屏的英文样稿在 [ui-mocks/index.html](ui-mocks/index.html)（专注与感觉、首次引导、解锁 / 设置 / 方法页、深色与首页状态）；实施会话的交接说明与未决问题在 [ui-notebook-handoff.md](../plans/2026-10-09-ui-notebook-handoff.md)。
