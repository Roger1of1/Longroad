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
| [tools/pull-device-store.sh](tools/pull-device-store.sh) / `dv-inspect` | Mac 端真实数据核对：把手机上的库拷到本机，在全部历史上跑引擎、出 Markdown 核对报告。用法见下文「真实数据核对」。 |
| [docs/field-validation.md](docs/field-validation.md) | 实机验证记录表，第 0–15 项。第 0 项决定结算取哪个周期，第 5b 项决定步速通道是否存在；第 12–15 项在阶段 3 工程建成后第一周做。 |
| [docs/phase2-carryover.md](docs/phase2-carryover.md) | 阶段 1 审查里裁定留到阶段 2 的发现，按后果排序。含三条结构性隐患。 |
| [docs/phase3-carryover.md](docs/phase3-carryover.md) | 阶段 2 三个审查闸口裁定留到阶段 3 的发现。第一节十条不做就会错。 |
| [docs/replay-results.md](docs/replay-results.md) | 规格 13 的误报率回放：合成人群上各层误报率、注入效应的检出率与延迟、对照规格目标的结论与建议参数；第 9 节是 2026-09-24 采纳推荐组合后以生产引擎（ModelEngine 2.2.0）重跑的结果与预测对照，第 10 节是同日采纳「R4 热夜的皮温不计入门」后（ModelEngine 2.3.0）的重跑与第 9.4 节预测的对照，第 11 节是确认层冻结上限（控制者裁定 R4-5-1，ModelEngine 2.7.0）的各 L 引擎重跑与采纳后的生产引擎，第 12 节是 `.regressionOnly` 部分更新改为限制增益的全矩阵 Joseph 形式（控制者裁定 R4-5-2，ModelEngine 2.8.0）后的重跑与数值完好计数。`swift run -c release EngineReplayCLI --preset full --output docs/replay-results.md` 重新生成第 12 节的表（第 8–11 节是冻结记录；`Sources/EngineReplayLab`，不进 app）。 |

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

## 真实数据核对（Mac 端 `dv-inspect`）

把手机上 app 的库拷到这台 Mac，在真实历史上跑一遍引擎，出一份核对报告。**数据只在本机处理**：拷贝落在本地临时目录，
`dv-inspect` 先把它再拷一份临时副本才打开（原始拷贝一个字节不动），报告写标准输出。

```sh
# 1. 手机连上这台 Mac、解锁；先把 DualVitals 从后台划掉（拷到的 -wal 与主文件才是同一时刻的快照）。
tools/pull-device-store.sh                 # 自动选第一台可用 iPhone，拷到 mktemp 目录；-d <设备> 指定设备，-o <目录> 指定目标（新的或空的目录）
# 2. 出报告（release 构建：生产校准预算 10⁴ 条 AR(1) 路径，debug 构建慢十几倍）
swift run -c release dv-inspect <上一步打印的目录> > report.md
# 3. 用完删掉（里面是健康数据）
rm -rf <那个目录> report.md
```

- 拷的是 App Group `group.com.thinkspace.dualvitals` 下的 `VitalsStore/`（`default.store` 与 `-wal` / `-shm` / `schema-version`），
  用 `xcrun devicectl device copy from --domain-type appGroupDataContainer`。拷不到 `-wal` 也能读，只是最后一次 checkpoint 之后的写入会丢，报告头里提示。
- 档案（性别、年龄）与种子默认取库里的引擎快照——与手机上的重放同一口径；手机上还没跑过引擎时用 `--sex male|female --age <年>` 给。
  `dv-inspect --help` 列出全部选项（`--simulations` 调小校准预算只为快速试跑，报告里会标「非生产值」；`--no-sweep` 跳过最慢的预报常量扫描）。
- 报告七节：数据覆盖（条数、时间范围、逐日缺失图）；第 0 项 WHOOP 周期模型方向（`docs/field-validation.md` 第 0 项，逐周期核对 + 反例清单）；
  引擎全量重放（逐日坡度档、急性判定、CUSUM、SWC、降级，红 / 黄年化对照规格「每年约三次」）；各特征的真实分布对照冷启动先验；
  按周重算的基准年龄与各指标贡献；精神预报逐日时刻表与 θ / h / A₁₂ / W₀ / τ 的敏感度（活动识别缺日内桶，报告里写明要什么数据、怎么采）；降级事件直方图。
- 报告逻辑在 `Sources/InspectCore`（有测试），`Sources/dv-inspect` 只做参数解析与打印；两者都不进 app / widget 的链接集合。
