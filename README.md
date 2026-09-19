# DualVitals

Apple Watch Series 12 + WHOOP 5.0/MG 双持的个人身体机能 app。纯设备端，iOS 27 / watchOS 27，Swift 6.2 + SwiftUI + SwiftData。

## 它是什么

两个一眼能懂的数字：

- **基准年龄**（周更）：风险等效年龄框架，把心肺适能、夜间静息心率、睡眠规律性、步速、血压换算成"比实际年龄 ±N 岁"，带区间。
- **微生命**（日更）：昨日行为（步数、睡眠时长）折算成"若长期这样活，每天 ±N 分钟预期寿命"。

一个 Apple 小组件，每天早上看 10 秒。只在有意义变化时通知，只在偏离时给一条具体动作，所有数据被动采集。

## 目录

| 路径 | 内容 |
|---|---|
| [docs/superpowers/specs/](docs/superpowers/specs/) | 设计规格。唯一的真相来源。 |
| [research/](research/) | 支撑规格的调研原始材料：六角度文献与行业调研、18 份对抗验证裁定、完整性批评、5 份补漏调研。每条结论带来源 URL。 |
| [tools/whoop_probe.py](tools/whoop_probe.py) | WHOOP API v2 运行时行为实测脚本（PKCE 裁定、SCORED 延迟分布）。实现前第一周跑。 |
| [docs/field-validation.md](docs/field-validation.md) | 实机验证记录表，十三项。阶段 2 开工前填完 —— 第 0 项决定结算取哪个周期，第 5b 项决定步速通道是否存在。 |
| [docs/phase2-carryover.md](docs/phase2-carryover.md) | 阶段 1 审查里裁定留到阶段 2 的发现，按后果排序。含三条结构性隐患。 |
| [docs/phase3-carryover.md](docs/phase3-carryover.md) | 阶段 2 三个审查闸口裁定留到阶段 3 的发现。第一节十条不做就会错。 |

## 从哪读起

1. 规格第 1–3 节：目标与非目标。
2. 第 15 节参数总表：所有数值及其来源与置信度。
3. 第 16 节：证据薄弱处的诚实清单（18 条）。
4. 第 17 节：五阶段路线图。
5. 第 18 节：实机验证清单，实现第一周必须完成。

## 设计原则

- 规则显式可审计，第一版不用 LLM 生成任何建议。
- 显示不确定度。数值区间而非口头模糊。
- 数据质量差时显式降级，绝不用旧值冒充今日值。
- wellness 工具，不是医疗器械。
