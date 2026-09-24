# DualVitals

Apple Watch Series 12 + WHOOP 5.0/MG 双持的个人身体机能 app。纯设备端，iOS 27 / watchOS 27，Swift 6.2 + SwiftUI + SwiftData。

## 它是什么

一眼产品，不是数据产品：打开 app 或看一眼组件，只有一个卡通小人在山坡上——坡度是身体今天的阻力，小人走到哪是今天走到哪，天空是接下来一到三小时的精神预报，点一下他才给你一行精确的年龄差值。底下跑的是基准年龄、微生命、急性变化检测、两过程精神预报与活动识别，全部在设备端、全部规则可审计，但画面上不出现任何度量数字；要深挖数据，去 WHOOP 与健康 app。

## 目录

| 路径 | 内容 |
|---|---|
| [docs/superpowers/specs/](docs/superpowers/specs/) | 设计规格。唯一的真相来源。 |
| [research/](research/) | 支撑规格的调研原始材料：六角度文献与行业调研、18 份对抗验证裁定、完整性批评、5 份补漏调研。每条结论带来源 URL。 |
| [project.yml](project.yml) / [tools/generate-project.sh](tools/generate-project.sh) | Xcode 工程声明（xcodegen）：app + widget extension 两个 target。`DualVitals.xcodeproj` 是生成物、不进仓库；改工程只改 `project.yml` 再跑脚本。 |
| [tools/whoop_probe.py](tools/whoop_probe.py) | WHOOP API v2 运行时行为实测脚本（PKCE 裁定、SCORED 延迟分布）。实现前第一周跑。 |
| [docs/field-validation.md](docs/field-validation.md) | 实机验证记录表，第 0–15 项。第 0 项决定结算取哪个周期，第 5b 项决定步速通道是否存在；第 12–15 项在阶段 3 工程建成后第一周做。 |
| [docs/phase2-carryover.md](docs/phase2-carryover.md) | 阶段 1 审查里裁定留到阶段 2 的发现，按后果排序。含三条结构性隐患。 |
| [docs/phase3-carryover.md](docs/phase3-carryover.md) | 阶段 2 三个审查闸口裁定留到阶段 3 的发现。第一节十条不做就会错。 |
| [docs/replay-results.md](docs/replay-results.md) | 规格 13 的误报率回放：合成人群上各层误报率、注入效应的检出率与延迟、对照规格目标的结论与建议参数。`swift run -c release EngineReplayCLI --preset full --output docs/replay-results.md` 重新生成表（`Sources/EngineReplayLab`，不进 app）。 |

## 从哪读起

1. 规格第 1–3 节：目标与非目标。
2. 第 15 节参数总表：所有数值及其来源与置信度。
3. 第 16 节：证据薄弱处的诚实清单（20 条）。
4. 第 17 节：五阶段路线图。
5. 第 18 节：实机验证清单，实现第一周必须完成。

## 设计原则

- 规则显式可审计，第一版不用 LLM 生成任何建议。
- 显示不确定度。数值区间而非口头模糊。
- 数据质量差时显式降级，绝不用旧值冒充今日值。
- wellness 工具，不是医疗器械。
