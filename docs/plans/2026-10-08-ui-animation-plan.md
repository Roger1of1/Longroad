# 人物动画实施说明书（从火柴人到顶尖版）

> 2026-10-08，分支 `claude/ui-design-discussion`。依据 D-UI-1～D-UI-7（[ui-design-decisions.md](../specs/ui-design-decisions.md)）与规格 10.2、10.4–10.8。
> 读法：第 0 节是「已备好的与只剩人做的」；第 1 节是总纲；第 2 节是 Roger 每天照着做的步骤；第 3–6 节是细节（骨架、零件、技术、给画师的规格），按需查。
> 名字沿用规格与代码（12 关节、κ / σ / ρ、精神头四档、五套骨架、`SceneParameters`）；新加的一律标「新增」。
>
> **24 October 2026 (D-UI-13):** the illustrator's first painted figure (watercolor, with a face, no hat, no backpack) is now the reference and the art. The part list (section 4) and the painter's spec (section 6: hat, backpacks, "no face", layer names) are superseded by her file as delivered: five pieces (legs, torso with arms, head, scarf end, scarf collar) cut by `tools/watercolor-art/build_scene_art.py`, drawn by `WatercolorRenderer`. The rig plan (sections 3 and 5) still holds for the step from five pieces to a walking figure.

## 0. 已经备好的，和只剩人做的

**代理已经做完**（2026-10-08 晚）：

| 东西 | 在哪 | 干什么用 |
|---|---|---|
| 动作灰模 | [Longroad 动作灰模](https://claude.ai/artifact/4bMkfft4BH2bTG6RwoCLPw)，`tools/motion-lab/index.html` | 第 0 步：看动作；第 1 步：定格四个关键姿势，叠上画师的整图对比 |
| 灰模自查脚本 | `tools/motion-lab/check.mjs` | 80 种组合下量脚打滑（现为 0）、腿伸直程度、摆动脚离地间隙（≥ 0）、脚部加速度峰值 |
| 给画师的第 1 步说明 | [画师第一步：铅笔零件](https://claude.ai/artifact/XRpEg25SdBZiqNgkfPooVh)，`docs/ui-artist/step1-pencil-parts.html` | 直接转给画师：分块示意图、图层名表、关节画法、四个走路姿势、自查清单 |
| PSD 导入脚本 | `tools/rig-assets/import_psd.py` | 画师交 PSD 后：查图层名（拼错会提示正确的）、缺层、空层、尺寸；切零件、写清单、出拼回原位图与剪影小样 |
| 实施会话交接 | 本文第 10 节 | 第 2 步写 Swift 时，开新会话贴进去就能开工 |

**只剩人做的**（Roger）：

1. **今天**：手机打开动作灰模，照「怎么看」逐项看，把不顺的地方发给代理（可以多轮）。
2. **今天**：把「画师第一步」页面分享给画师（页面默认只有你能看，要在页面的分享菜单里开给她），谈好第 1 步的报酬和交期。
3. **画师交稿后**：把 PSD 发给代理，代理跑导入脚本、拼零件、出对比图；Roger 看「像不像她画的」。
4. **第 1 步过关后**：开新会话做第 2 步（贴第 10 节），同时给画师发第 2 步说明（代理到时再写）。

## 1. 总纲

- **目标**：参照 Old Man's Journey 的人物造型与画面气质（参照，不照搬，D-UI-7），画师自己的线条与柔和上色；动作比原作更顺，按屏幕刷新率（60 / 120 帧）连续播放（D-UI-4、D-UI-6）。
- **路线**：带细节的手绘零件 + 代码骨骼 + 代码网格变形。业界同路的先例：育碧 UbiArt（Rayman、Child of Light，美术只摆姿势，图像变形交给工具）、Seasons After Fall 的「补丁变形」、Rain World（「代码让东西动起来」）、Overgrowth（很少的关键姿势 + 程序插值与弹簧）。原作 Old Man's Journey 的商店说明写的是「手绘美术与逐帧动画」，我们在动作上走另一条路，画面向它看齐。
- **分工**：
  - 画师：画零件与关键姿势参考，不碰任何动画软件。
  - 代理（我）：骨骼、动作曲线、IK、次级运动、网格变形、渲染、组件静帧、切图与打包脚本。
  - Roger：每一关在真机上看、下判断、拍板。
- **两条硬规矩**：
  1. **不白画**：每一步画的东西，下一步原样接着用。
  2. **一关一关过**：每步有过关标准，不过关不往下走。

| 档 | 人物能做什么 | 画师画多少 | 代理做什么 |
|---|---|---|---|
| 测试版（第 0–2 步） | 走路、站着呼吸；坡度四档；脚不打滑 | 16 块零件、1 个背包、围巾，4 张走路关键姿势 | 骨骼、IK、动作曲线、Metal 渲染 |
| 进化版（第 3 步） | 五个姿态全齐；体型五档、精神头四档；拄杖；背包、头、围巾的跟随 | 加：手的替换形 4、背包另两档、头巾、书、手杖、跑 / 坐 / 歇的关键姿势 | 新增关节（腕、前掌）、弹簧、姿态过渡 |
| 顶尖版（第 4–5 步） | 弓背和弯肘处平滑弯曲、衣摆和围巾软起来、翻书、组件静帧 | 加：衣摆单独一块、围巾 / 头巾的网格版、书页 | 网格蒙皮、软物件、程序打光微调、组件渲染 |

## 2. 分步流程（Roger 照这个走）

### 第 0 步：火柴人骨架测试（现在就能做）

- **打开**：[Longroad 动作灰模](https://claude.ai/artifact/4bMkfft4BH2bTG6RwoCLPw)，源文件在 `tools/motion-lab/index.html`。
- **它是什么**：灰色的小人，按 12 个关节加新增关节（金色点）动起来，没有任何美术。可以切换：
  - 姿态、体型五档、精神头四档、坡度四档；
  - 「连续」与「一拍二」两种播放；
  - 慢放；
  - 次级运动开或关。
- **Roger 做**：
  1. 在 iPhone 上打开，照页面底下「怎么看」五条逐项看。
  2. 把不顺的地方用大白话发给我，比如「上坡时身体太直」「跑步手甩得太僵」「低头低得不够累」。
- **我做**：按意见改曲线和参数，重新发布同一个链接。可以来回多轮。
- **过关**：
  - 「走路 · 持平 · Steady · 缓坡」连看一分钟不觉得假，脚不打滑；
  - 体型五档、精神头四档排开看，能分出来，又是同一个人；
  - Roger 说「动作可以了」。
- **为什么先做这步**：丝滑主要取决于动作曲线。这一步不花画师一分钱，能改无数次。动作定下来，画师才知道零件要转多大角度。

### 第 1 步：画师交铅笔零件与走路关键姿势（测试版的画）

- **画师交**（全是铅笔，不上色）：
  1. 一张**中立姿势**的完整人物：侧身朝右，站直，两臂自然下垂、稍离开身体，两腿稍前后分开（每块零件都看得清），戴帽子、背中号背包、围巾。按第 4 节的 16 块分好图层，叠在原位，不要散开摆。
  2. 四张**走路关键姿势**整图（不分块）：脚跟刚着地、身体最低、两腿交错、身体最高。
  3. 一张**剪影小样**：把中立姿势涂黑，缩到 50 pt 左右高，看帽子和背包认不认得出。
- **我做**：
  - 用 `tools/rig-assets/import_psd.py --step 1` 查图层、切零件、出拼回原位图与剪影小样；
  - 在灰模里「定格」四个关键姿势，用「叠一张参考图」把她的整图叠上去对齐；
  - 套到第 0 步的动作上，把关键姿势当作曲线的目标来调；
  - 生成三种对比图：「她的整图」与「零件拼出来的同一姿势」并排；走路循环视频；转到最大角度时的接缝特写。
- **Roger 做**：看对比图，判断「像不像她画的」。
- **过关**：
  - 零件拼出的四个关键姿势和她的整图并排，Roger 认为是同一个人；
  - 关节转到第 3 节表里的最大角时不露缝、不折出硬角。
- **不过关怎么办**：多半是零件的重叠不够、或关节位置不对。画师照我标出的地方补画，不重画整张。

### 第 2 步：测试版上色，进 app

- **画师交**：16 块零件上色，按第 6 节分三层：线稿、颜色、阴影。外加中号背包、围巾。
- **我做**：
  - 写 Swift 的骨骼与渲染（另开实施会话，按第 5 节的技术方案）；
  - 在 app 满屏那一屏接入走路和站着两个姿态；
  - 打开 120 帧；
  - 线稿态（只显示线稿层）也接上。
- **Roger 做**：真机满屏看一分钟。另外看三张图：灰度图、着色模式截图、人物剪影。
- **过关**：
  - 真机连续走一分钟，没有一帧跳动、没有接缝闪烁；
  - 灰度和剪影下认得出人、帽子、背包；
  - 这一步要触发一次 macOS 验证。

### 第 3 步：进化版——姿态全齐，体型与精神头

- **画师交**：
  - 关键姿势整图：跑步 4 张、坐着读书 1、歇着 1、站着看路 1；
  - 手的替换形 4 个：张开（默认）、握拳、拿书、握杖；
  - 背包小、大两档；头巾、书（合上与打开各一）、手杖。
- **我做**：
  - 加两个新增关节：腕 ×2、前掌 ×2；
  - 加五个姿态之间的过渡；
  - κ、σ、ρ、拄杖、仰角、抬脚、步频全部接上；
  - 次级运动：背包颠动、头慢半拍、围巾和头巾带跟随，用临界阻尼弹簧加链条模拟。
- **过关**：
  - 五档体型 × 四档精神头排成 20 格的对照图，Roger 一眼能指出哪格是「偏老二级 + Recover」；
  - 关掉次级运动对比时，Roger 觉得打开的那个明显更活；
  - 珊瑚红在任何一格里都只有一处。

### 第 4 步：顶尖版——网格变形与软物件

- **画师交**：
  - 外套下摆单独一块；
  - 围巾和头巾按「长条、无折痕」的版本重画一张（给网格用）；
  - 书页 2–3 张：正在翻的页。
- **我做**：
  - 躯干在脊柱中点处、肘和膝内侧做网格蒙皮（每个顶点按 2–4 根骨头加权），弯起来不出硬角；
  - 下摆、围巾、头巾用链条带动网格；
  - 翻页；
  - 程序打光微调：阴影层随零件转角变浓或变淡，右上光源不跟着零件歪；
  - 呼吸时胸背轻微胀缩。
- **过关**：
  - 弓背（κ = 0.5）与跑步大摆臂时，腰、肘、膝没有折角；
  - 慢放 ¼× 逐帧看，没有图像被拉花；
  - Roger 拿它和 Old Man's Journey 的截图并排，觉得画面在一个水平上，动作更顺。

### 第 5 步：组件与锁屏静帧

- **我做**：
  - 同一套骨骼在组件进程里只算一帧（`keyframePhase` = 0），用 CPU 画成小尺寸静图；
  - 着色模式只用线稿层与剪影；
  - 锁屏的小尺寸先用自动剪影试。
- **画师交**：只有在自动剪影认不出来时，补画 5 个小剪影。
- **过关**：小号、中号、锁屏、StandBy、着色模式各截一张，Roger 都能读出姿态。

### 时间（估计，按「宁慢勿糙」）

| 步 | 画师 | 代理 + Roger 迭代 |
|---|---|---|
| 0 | — | 2–5 天（看 Roger 改几轮） |
| 1 | 1–2 周 | 3–5 天 |
| 2 | 2–3 周 | 1–2 周 |
| 3 | 3–4 周 | 2–3 周 |
| 4 | 1–2 周 | 2–3 周 |
| 5 | 0–3 天 | 3–5 天 |

画师的活与代理的活可以错开并行：画师画第 3 步时，代理在做第 2 步的 Swift。

## 3. 骨架：关节、父子层级、转动范围

坐标：侧视、人朝右；角度向前（顺时针）为正；0° 为中立站姿。

| 关节 | 规格名 | 父关节 | 范围 | 服务哪种表达 | 档 |
|---|---|---|---|---|---|
| 髋 | 髋 | 根（随路径位置 u 平移） | 前倾 −10°～+15°；上下起伏 | κ 的 20%；步态起伏；坐、歇的高度 | 测试版 |
| 脊柱中点 | 脊柱中点 | 髋 | −10°～+25° | κ 的 45%；跑步前倾；呼吸 | 测试版 |
| 颈 | 颈 | 脊柱中点 | −20°～+30° | κ 的 35%；精神头仰角（Go +8° … Recover −8°）作用在这里 | 测试版 |
| 头 | 头 | 颈 | −15°～+15° | 头慢半拍（弹簧）；环顾；读书低头 | 测试版 |
| 肩 ×2 | 肩 | 脊柱中点（随胸背） | −60°～+110° | 摆臂（幅度随 σ 与抬脚）；拿书；拄杖 | 测试版 |
| 肘 ×2 | 肘 | 肩 | 0°～+140°（只向前弯） | 摆臂的弯曲；跑步约 80–95°；拿书 | 测试版 |
| 大腿根 ×2 | 髋（侧视下左右重合，按一个点；左右角度分开记） | 髋 | −35°～+100° | 步幅 σ；坐（约 90°） | 测试版 |
| 膝 ×2 | 膝 | 大腿根 | 0°～+140°（只向后弯） | 由 IK 算出 | 测试版 |
| 踝 ×2 | 踝 | 膝 | −35°～+30° | 脚跟着地、脚尖离地；抬脚高度 | 测试版 |
| 腕 ×2 | 新增 | 肘 | −40°～+40° | 拿书、握杖、甩手的末梢跟随 | 进化版 |
| 前掌 ×2 | 新增 | 踝 | 0°～+40° | 走路时脚掌滚动、脚尖贴地；最影响「脚稳不稳」 | 进化版（灰模里已有） |
| 背包挂点 | 新增 | 脊柱中点 | 弹簧，偏移 ≤ 0.05、转 ≤ 6° | ρ 定大小；颠动 | 进化版 |
| 围巾 / 头巾链 | 新增 | 颈 / 头 | 6–7 节链条 | 跟随与风 | 进化版（顶尖版换网格） |
| 手杖 | 新增 | 腕 | 杖尖 IK 到地面，随对侧腿落地 | 偏老二级拄杖 | 进化版 |

- **κ 怎么落到关节上**：总前倾 = κ × 40°，按 20% / 45% / 35% 分到髋、脊柱中点、颈。规格「脊柱上三个关节的累计前倾角」，`SceneConstants.Scene.Body.spineMaxDegrees`。头再抵消一半低头，保持看路。
- **IK**：
  - 腿：两节解析 IK，膝朝前，髋高按「两只踝都够得着」再叠起伏；上下坡共用一套步态，脚不打滑。
  - 手：读书、拄杖时用两节 IK，肘朝下或朝后。
- **规格的关键帧数怎么办**：规格写的「走路 8、跑步 6、翻书 4、站与歇各 2」改为两部分：
  - 画师的关键姿势参考（走、跑各 4 张）；
  - 代码里的连续曲线。
  `SceneParameters.keyframePhase` 仍是 [0, 1) 的循环相位，接缝不变。实施时同步规格 10.2。

## 4. 零件清单（逐级叠加）

### 测试版：16 块（D-UI-3 的 14 块里，「身体」拆两块，再加一块颈）

| # | 零件 | 规格关节（转动中心） | 说明 |
|---|---|---|---|
| 1 | 头（连帽） | 颈→头 | 帽子与头一体；不画脸 |
| 2 | 颈 新增 | 颈 | 一小截，抬头、低头时补缝 |
| 3 | 胸背 新增（原「身体」上半） | 脊柱中点 | 外套上半，到腰线 |
| 4 | 腰胯 新增（原「身体」下半） | 髋 | 外套下半（顶尖版前不单分下摆） |
| 5–6 | 上臂 近、远 | 肩 | 侧视下分近侧（朝观众）与远侧 |
| 7–8 | 前臂 近、远 | 肘 | |
| 9–10 | 手 近、远（张开） | 腕 | 测试版跟着前臂，不单独转 |
| 11–12 | 大腿 近、远 | 髋 | |
| 13–14 | 小腿 近、远 | 膝 | |
| 15–16 | 脚 近、远 | 踝 | 测试版一整块；进化版在前掌处切开（见下） |

配件：中号背包、围巾。远侧四肢可以先复用近侧的画、由代码压暗（省 6 块），进化版再画专门的远侧。这一条待 Roger 定，见第 8 节。

### 进化版加

- 脚切成两块：脚掌（踝到前掌）与脚尖（前掌之后）。新增前掌关节靠这一刀。
- 手的替换形：握拳、拿书、握杖（加原来的张开，共 4）。D-UI-3 的「脚：踩地、抬起」两个替换形由前掌关节取代，不再画。
- 背包小、大两档（ρ 在相邻两档之间交叉淡入）；头巾；书（合上、打开）；手杖。
- 关键姿势整图：跑 4、坐读书 1、歇 1、站看路 1。

### 顶尖版加

- 外套下摆单独一块（网格软摆）。
- 围巾、头巾的长条网格版。
- 书页 2–3 张。
- 只在测试不过时补：锁屏小剪影 5。

## 5. 技术方案

### 架构：一个纯逻辑内核，两个渲染后端

```
SceneParameters ──► RigCore（新增，纯 Swift，无 UIKit / Metal 依赖）
                     • 姿态解算：步态相位、IK、κ 分配、精神头、弹簧状态
                     • 网格蒙皮：每块零件的顶点按 2–4 根骨头加权
                     • 输出：每块零件的三角形网格 + 绘制顺序 + 线稿 / 颜色 / 阴影三层的不透明度
                         │
          ┌──────────────┴──────────────┐
   MetalFigureRenderer（app 满屏）    CPUFigureRenderer（组件、锁屏、快照测试）
   • MTKView，120 帧                    • CoreGraphics 逐三角形仿射绘制
   • 一张图集、一次合批                 • 只算一帧，按尺寸族直接画小图
```

- **为什么这样分**：
  - 规格要求「同一 `SceneParameters` 在任何家族与任何进程画出同一张画」。把算姿势的部分做成纯 Swift，app 和组件就共用同一份数学。
  - 纯逻辑包能在云端 Linux 上编、上测试（同 VitalsCore 一类）。按位指纹、快照测试都落在这一层。
- **为什么用 Metal 而不是 SpriteKit**：
  - Metal 能做真正的骨骼蒙皮（顶点按骨头加权），120 帧只需把 `preferredFramesPerSecond` 设成 120。
  - SpriteKit 的 `SKWarpGeometryGrid` 只是网格扭曲，不是蒙皮，要每帧在 CPU 上算格点。Apple 2026 年说它「目前没有弃用」，但投入很少。
  - SpriteKit 留作第 2 步的快速备选。
- **不用 SwiftUI `Shader`**：它是按像素反查的扭曲，有最大偏移限制，适合风吹草动，不适合骨骼。
- **不用 SceneKit**：WWDC25 已软弃用。
- **不用 Spine、Rive**：
  - Spine 的运行库要分发就得买编辑器许可，而且以编辑器为中心；
  - Rive 同样以编辑器为中心；
  - 我们没人会操作编辑器（D-UI-4）。
- **120 帧**：
  - Info.plist 加 `CADisableMinimumFrameDurationOnPhone = YES`；
  - MTKView 设 `preferredFramesPerSecond = 120`；
  - 低电量模式、过热会被系统降到 60 帧，所以一律按真实帧间隔积分（弹簧用精确解，链条用固定小步长 1/240 秒细分），帧率变了动作不变。
- **组件**：
  - 组件里不能跑 Metal 或显示链接；动画最长 2 秒过渡；内存上限约 30 MB（论坛数字）。
  - 所以组件只走 CPU 后端，按组件尺寸直接画一张合成图，不叠全尺寸图层。
  - 着色模式用 `.widgetAccentedRenderingMode`（iOS 18+）配线稿层。
- **资产管线**（代理写脚本，放 `tools/`）：
  1. Procreate 导出 PSD（保留图层名、不透明度、混合模式）；
  2. 脚本读 PSD → 按图层名认零件 → 裁边 → 打成图集 → 生成网格与权重 JSON；
  3. 进 app 资源。
  画师只要按第 6 节的名字给图层命名。
- **画布尺寸**：
  - 人物在 app 满屏约占屏高 40%（约 1150 px，3× 屏）。
  - 画师按 2 倍画，整个人约 2300 px 高；画布 3000 × 3000。
  - 交付前在 Procreate 的图层上限计算里确认放得下约 60 层；放不下就分成「上身」「下身」「配件」三个文件。
- **参考写法**：
  - 临界阻尼弹簧：Ryan Juckett「Damped Springs」，Daniel Holden「Spring-It-On」；
  - 两节 IK：解析的余弦定理解；
  - 少量关键姿势加程序插值：David Rosen「Animation Bootcamp」（GDC 2014）；
  - 实时算法操纵精灵：Rain World（GDC 2016）。

## 6. 给画师的绘制规格（大白话版，可直接转给她）

1. **人**：看不出年纪的成年人，戴帽子、背背包、围围巾，不画脸、不画胡子。比例写实（你平时的比例就对），线条比你平时的动漫插画**更轻、更断续**，像铅笔速写；上色往水彩湿边走。参照 Old Man's Journey。
2. **姿势**：全部零件按同一个姿势画：侧身朝右，站直，两臂自然下垂、稍离开身体，两腿稍前后分开。零件叠在原位拼成一个完整的人，不要拆开摆。
3. **大小**：整个人约 2300 像素高，画布 3000 × 3000。比手机上显示的大一倍，转动时才不糊。
4. **分块**：按第 4 节的 16 块，每块一组。左右手、左右腿要分「靠近我们的」与「远的」两份。
5. **每块三层**：
   - 线稿；
   - 颜色；
   - 阴影（正片叠底）。
   程序转动零件时会调阴影的浓淡，所以阴影要单独一层。
6. **关节处**：
   - 每块在关节那头多画一截，末端画成圆的；
   - 被别的零件盖住的那一头**只铺颜色、不描线**；
   - 弯的地方（腰、肘内侧、膝后）附近不放明显的褶皱或花纹。
7. **明暗**：光从右上来，阴影浅而软，只画一点体积。别把很深的阴影画在胳膊、腿上，它们会转，阴影会跟着转错方向。
8. **珊瑚红只用在一处**：走路时是围巾，跑步时是头巾，读书时是书。
9. **图层命名**：照这张表，英文，一个字母都不要错。程序靠名字认零件。

   | 零件 | 图层组名 | 三层的名字 |
   |---|---|---|
   | 头（连帽） | `head` | `head_line` / `head_color` / `head_shade` |
   | 颈 | `neck` | 同上格式 |
   | 胸背 | `chest` | |
   | 腰胯 | `pelvis` | |
   | 上臂 近 / 远 | `upperarm_near` / `upperarm_far` | |
   | 前臂 近 / 远 | `forearm_near` / `forearm_far` | |
   | 手 近 / 远 | `hand_near` / `hand_far` | |
   | 大腿 近 / 远 | `thigh_near` / `thigh_far` | |
   | 小腿 近 / 远 | `shin_near` / `shin_far` | |
   | 脚 近 / 远 | `foot_near` / `foot_far` | |
   | 背包（中） | `pack_m` | |
   | 围巾 | `scarf` | |

10. **关键姿势参考**：除了零件，另画整张的（不分块、铅笔就行）：走路 4 张（脚跟刚着地、身体最低、两腿交错、身体最高）。后面还有跑步 4 张和坐、歇、站各 1 张。
11. **交什么**：Procreate 导出的 PSD；你用的笔刷和纸纹；绘制过程的延时视频或阶段截图。全部手画，不用 AI。

## 7. 风险与对策

| 风险 | 征兆 | 对策 |
|---|---|---|
| 刚性转动像提线木偶 | 第 1 步并排对比时「不像她画的」 | 先调曲线和关节位置；仍不行就提前做第 4 步的网格蒙皮（只差画师补一块下摆） |
| 画师的线条太「动漫」 | 试稿线条重、勾得满 | 第 1 步只交铅笔，线条问题在上色前就改 |
| 阴影跟着零件转错 | 摆臂时手臂背光面朝上 | 阴影单独一层，代码按转角调浓淡；画师把阴影画浅 |
| 120 帧掉帧 | 真机偶发顿挫 | 一个图集一次合批；网格顶点控制在每块几十个；按真实帧间隔积分 |
| 组件内存超限 | 组件空白或崩溃 | 组件只走 CPU 后端，按尺寸画一张小图 |
| 画师进度慢 | 某步超时 | 代理先用灰模推进代码；画师的活与代码错开并行 |

## 8. 待 Roger 定（不阻塞第 0 步）

1. ~~ε 眼睛亮度放在哪~~ 已定（D-UI-7）：取消，精神头只靠仰角、抬脚、步频。
2. **远侧四肢**：先复用近侧的画、由代码压暗（省 6 块，推荐），还是一开始就请画师画专门的远侧？
3. **画师的报酬分段**：按第 1–5 步分段付，还是按「试稿 / 测试版 / 进化版 / 顶尖版」四段付？
4. **D-UI-3 的升级 A（下半身逐帧）**：这条路与丝滑相冲，建议正式作废。

## 9. 来源

- 业界先例：
  - [UbiArt Framework](https://en.wikipedia.org/wiki/UbiArt_Framework)
  - [Child of Light 用 Rayman Legends 的引擎](https://www.digitaltrends.com/gaming/ubisofts-child-of-light-draws-from-jrpgs-and-limbo-uses-rayman-legends-tech/)
  - [Seasons After Fall 补丁动画管线](https://www.swingswingsubmarine.com/archives/posts/patch-animation-pipeline-with-unity)
  - [Rain World 的程序化设计](https://unity.com/en/blog/exploring-procedural-design-rain-world)
  - [David Rosen：独立游戏的程序动画](https://gamedeveloper.com/design/video-an-indie-approach-to-procedural-animation)
  - [Old Man's Journey（itch.io 页面，「frame-by-frame animations」）](https://brokenrules.itch.io/old-mans-journey)
  - [GDC：The Art of Old Man's Journey](https://www.gdcvault.com/play/1024236/)
- 绘制与动画原则：
  - [Spine：怎么为动画切图](https://en.esotericsoftware.com/blog/How-to-cut-your-assets-for-animation)
  - [Toon Boom：角色搭建](https://docs.toonboom.com/help/harmony-24/premium/getting-started/character-building.html)
  - [走路关键姿势（接触法）](https://courses.cs.washington.edu/courses/cse459/19au/assignments/assignment_5/index.html)
  - [跟随动作](https://learn.toonboom.com/modules/animation-principles/topic/follow-through-principle)
- iOS：
  - [SKWarpGeometryGrid](https://developer.apple.com/documentation/spritekit/animate-the-warping-of-a-sprite)
  - [SpriteKit 未弃用（2026 论坛）](https://developer.apple.com/forums/thread/826562)
  - [SceneKit 软弃用（WWDC25）](https://developer.apple.com/videos/play/wwdc2025/288)
  - [distortionEffect](https://developer.apple.com/documentation/swiftui/visualeffect/distortioneffect(_:maxsampleoffset:isenabled:))
  - [120 Hz 的 plist 键](https://www.imore.com/apple-clears-120hz-iphone-13-pro-confusion-developers)
  - [组件动画最长 2 秒](https://developer.apple.com/documentation/widgetkit/animating-data-updates-in-widgets-and-live-activities)
  - [组件内存 30 MB](https://developer.apple.com/forums/thread/713561)
  - [Spine iOS 运行库与许可](https://esotericsoftware.com/spine-ios)
  - [Procreate 导出](https://help.procreate.com/procreate/handbook/actions/actions-share)
  - [Damped Springs](https://www.ryanjuckett.com/damped-springs/)

几处标注：
- 页面抓取被网络代理拦住的，以搜索摘要为准。
- 「Darkest Dungeon 用 Spine」「Old Man's Journey 的老人具体怎么动」没有找到来源，本文不作依据。

## 10. 实施会话交接（第 2 步开工时贴进新会话）

> 在 `Roger1of1/Longroad` 开新会话，把下面整段贴进去。

```
你是 Longroad 的实施代理。先读 CLAUDE.md、docs/progress.md，再读：
- docs/specs/ui-design-decisions.md（D-UI-1～D-UI-7）
- docs/plans/2026-10-08-ui-animation-plan.md（本次的依据，重点第 3、4、5 节）
- tools/motion-lab/index.html（第 0 步已通过的动作：步态、IK、κ 分配、弹簧、链条的参考实现，数值以它为准）
- build/rig-assets/manifest.json 与 parts/（画师零件，由 tools/rig-assets/import_psd.py 生成；没有就先问 Roger 要 PSD）

任务：人物动画第 2 步（测试版进 app）。
1. 新增纯逻辑包 RigCore（无 UIKit / Metal / SwiftData 依赖，能在 tools/linux-check 下编和测）：
   - 输入 SceneParameters（沿用现有字段；ε 已按 D-UI-7 作废，不在渲染里用）与时间；
   - 输出每块零件的变换（测试版）与三角形网格（为顶尖版留接口）、绘制顺序、三层不透明度；
   - 步态相位、两节 IK、κ 按 20/45/35 分到髋 / 脊柱中点 / 颈、精神头仰角在颈、临界阻尼弹簧，全部按真实 dt 积分；
   - 单元测试：脚在站立期世界坐标不动；任何档位组合下腿不超长；同一 SceneParameters + 相位 → 逐位相同的输出。
2. MetalFigureRenderer（app 满屏）：一张图集一次合批；Info.plist 加 CADisableMinimumFrameDurationOnPhone；MTKView 120 帧。
3. CPUFigureRenderer（组件与快照）：keyframePhase = 0 只算一帧，CoreGraphics 画。
4. 接进 SceneRendererRegistry（阶段 6 R-P6-6 的接缝），先接 .appScreen 的走路与站着两姿态；线稿态只画 _line 层。
5. 合入前按 CLAUDE.md 跑 macOS 验证；更新 docs/progress.md 与规格 10.2（关键帧改为关键姿势 + 连续曲线；渲染改为位图零件 + 代码骨骼；ε 作废）。
提交信息中文，格式沿用仓库现有。
```
