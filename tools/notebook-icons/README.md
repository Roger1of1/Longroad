# notebook-icons

Field Notebook（D-UI-9）的图标、评分小人与外框记号的唯一来源：一个笔压模型、一个生成器，输出 app 与 widget 共用的资产目录
`Shared/Notebook.xcassets/Notebook/`（D-UI-10 第 1 条）。计划见 [2026-10-10-ui-notebook-implementation.md](../../docs/plans/2026-10-10-ui-notebook-implementation.md)
第 5 节第 1a 步，调研见 [map-assets-fonts.md](../../docs/research/2026-10-09-notebook-ui-maps/map-assets-fonts.md) 第 1 节。

## 命令

```sh
python3 tools/notebook-icons/build.py                    # 写出全部 imageset 与 registry.json，删掉不再登记的 imageset
python3 tools/notebook-icons/build.py --check            # 与仓库逐字节比较；有出入非零退出（tools/linux-check/run.sh 先跑它）
python3 tools/notebook-icons/build.py --verify-mocks     # 与样稿 JSON 逐字比较路径，只许已裁定的不同
python3 tools/notebook-icons/build.py --preview <scratch>/marks.html   # 96 与 24 像素的对照表（叠格线），不进仓库
```

只用 Python 标准库，兼容 3.9（macOS Command Line Tools 的 `/usr/bin/python3`）；不用 Pillow、cairosvg、fontTools。

## 规则

- **导出物不手改。** `Shared/Notebook.xcassets/Notebook/` 整个归生成器（写模式会删掉不在登记里的任何东西），`registry.json` 也是生成物。
  `build.py --check`（云端自查）与 Swift 测试 `NotebookMarkCatalogTests` 守着。改一个记号：改 `marks_*.py`，运行 `build.py`，同一提交带上生成物。
- **以云端 Linux 的输出为准。** 坐标在 `math.sin` / `cos` 之后舍入到 0.1；macOS 的数学库与 glibc 只可能在末位不同，恰好落在舍入边界才会翻一位
  （仓库里约 16 条按位指纹测试就是这类差异，阻断 B3）。所以 `--check` 只在 Linux 上跑；在 Mac 上重新生成若出了差异，以 Linux 为准。
- **样稿冻结。** `docs/specs/ui-mocks/src/` 是批准样稿的设计记录，不再改；从现在起 app 的记号只从这里来。`--verify-mocks` 证明合并时
  一笔没变：56 个记号与五份样稿 JSON 逐字相同，只有下表四处是已裁定的不同。
- 记号一律是**模板图**（`template-rendering-intent: template`、`preserves-vector-representation: true`），颜色由令牌给（墨、钢笔蓝、
  只在「删除全部数据」上的锈红，A5）。Swift 里只经 `Shared/Notebook/NotebookMark.swift` 的 `MarkImage` 取图（`Image(decorative:)`，
  VoiceOver 不读资产名；标签属于整行或按钮）。
- 小人只当资产用、代码不画（A3：画师的人设出来后只换资产，名字不变）。

## 已裁定的冲突（D-UI-10 第 19 条）

| 记号 | 样稿里的几版 | 取 | 理由 |
|---|---|---|---|
| `check` | 引导 / 设置 seed 331、专注 seed 551、深色 seed 181 | **seed 331** | store 样稿「重新上墨共享记号，一个概念一个图标」，两份样稿已在用（地图 C1、批评 C12） |
| `walk` / `run` | 引导的火柴人（圆点头）、专注的主角（帽子、背包；run 换头带） | **专注的主角** | 与画面里同一个人（地图 C2） |
| `arrow-hill` | 只在 `first-launch.html` 里手改出来，没有脚本产出 | **不做** | A1 删掉了点画面开始专注 |

样稿里有、但不导出的：场景占位（`hill`、`walker`、`rock`、`sitter`、`runner`、`hill-dash`、`hill-steep`、`hill-ground`、`head-ring`，
画面归画师）；图表与巡览页绝对坐标里的铅笔箭头（`arrow`、`arrow-low`、`arrow-slope`、`arrow-sky`；留下来的话按归一化记号重画）；
`arrow-tap`（A1 作废）。图表、斜线阴影、置信刻痕、胶带等「印上去的」数据记号不走这里，在 SwiftUI 里按端口数据画（地图第 1.10 节）。

## 文件

| 文件 | 内容 |
|---|---|
| `pen.py` | 笔压模型：样稿五份 `strokes.py` 共同核心第 10–135 行逐字搬来，加 store 的 `poly()`、`stadium()`；全局 `SCALE[0]` 换成 `drawing(scale)` 上下文（同一运算顺序）；`Mark` 登记类型 |
| `marks_home.py` | 首页 12 个图标 + `grabber`、`tier-*`、`ring`（样稿 home） |
| `marks_figures.py` | 主角骨架与姿势：`figure-rate-*`（5）、`figure-pose-*`（4）、`walk`、`run`、`ring-tall`（样稿 focus） |
| `marks_session.py` | `bell`、`end`、`check`（seed 331）、`pending` |
| `marks_setup.py` | 引导与设置：`back`、`heart`、`moon`、`person`、`watch`、`band`、`phone`、`globe`、`calendar`、`pulse`、`tag`、`pause`、`card` |
| `marks_settings.py` | 付费墙、锁定、设置：`lock`、`link`、`archive`、`export`、`import`、`trash`、`page`、`minus`、`plus` |
| `build.py` | 汇总登记、导出、`--check`、`--verify-mocks`、`--preview` |
| `registry.json` | 生成的清单（名字、格子、笔压比例、组、target、出处、种子、笔数），Swift 测试读它 |

## 导出格式

每个记号一个 `<name>.imageset`：`<name>.svg` + `Contents.json`（Xcode 的写法：键排序、两格缩进）。文件夹 `Notebook/` 的 `Contents.json`
带 `provides-namespace`，所以资产名是 `Notebook/<name>`。SVG 轮廓：

```xml
<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><g fill="#000000"><path d="M…Q…Z"/>…</g></svg>
```

一个 `<g fill>`、每笔一个 `<path>`、命令只有 `M Q C Z`（实心点的两段相对圆弧换成四段三次贝塞尔，k = 0.5523·r，从左端起先向下）；
没有 `<use>`、`<style>`、`transform`、`fill-rule`、位图。笔画轮廓会自相交（画圈时笔尖越过起点），按 SVG 缺省的 nonzero 填充，不能改 even-odd。

格子：32×32 图标（比例 0.8；尺寸在样稿里是页边 26、标题与主按钮 24、次按钮与关闭 22、链接箭头 14）；36×46 小人（比例 1.0）；
`grabber` 40×6、`tier-*` 40×24、`ring` 96×60（样稿里横向拉伸着用，`MarkImage(.ring, stretches: true)`）、`ring-tall` 60×92。

**备选**：若 actool 对 SVG 出警告（零警告门），可以加 `--format pdf`：每个 `Q(P0, Q, P2)` 换成三次 `C(P0 + ⅔(Q − P0), P2 + ⅔(Q − P2), P2)`，
用约 60 行标准库写出 `m / c / h / f` 的 PDF。现在不做，等 Mac 第一轮的 actool 结果。

## 加一个记号

1. 在合适的 `marks_*.py` 里写画法函数（只用 `pen` 的函数；`seed` 不和已有的重复），在该文件的 `MARKS` 里登记。
2. `python3 tools/notebook-icons/build.py`，再 `--check`；`--preview` 到 scratch 看一眼。
3. 在 `Shared/Notebook/NotebookMark.swift` 加同名的 case（rawValue = 资产名，case 名是它的小驼峰）。
4. 云端 `tools/linux-check/run.sh --filter VitalsCoreTests`（`NotebookMarkCatalogTests` 核对枚举、imageset、registry 三者一致）。
