# Longroad — 给 Claude 的项目说明

## 先读

1. **[docs/progress.md](docs/progress.md)**：现状、任务结果、仍有效的 owner 裁定、阻断、下一步。接手先读它，不要重做标为「进行中」的事。
2. **[docs/architecture.md](docs/architecture.md)**：分层、数据流、确定性与版本规则、平台边界、扩展指南。
3. **[CONTRIBUTING.md](CONTRIBUTING.md)**：提交格式、裁定与预注册、本地化、隐私、测试的坑、验证。
4. 规格 [docs/specs/](docs/specs/2026-09-12-dual-wearable-health-app-design.md) 是唯一的真相来源；阶段 1–7 的计划都已做完（[docs/plans/](docs/plans/)），
   是裁定与口径的记录。动 UI 前先读 UI 会话的决定 [docs/specs/ui-design-decisions.md](docs/specs/ui-design-decisions.md)（D-UI-1…9）与实施交接 [docs/plans/2026-10-09-ui-notebook-handoff.md](docs/plans/2026-10-09-ui-notebook-handoff.md)（分支 `claude/ui-design-discussion`，合入前以该分支为准）。

## 交接纪律

- **GitHub 账号只有一个：`Roger1of1`**（owner 2026-10-07）。仓库 `Roger1of1/Longroad`；推送、Actions、PR 都只用这个账号，不用、也不假设别的账号或组织。
- 每完成一步（提交、合入、跑完回放、owner 做出裁定、发现阻断）就更新 `docs/progress.md`，与那一步的代码同一个提交。
- 预注册的任务（阶段 7 计划第 6.2 节）：先提交目标、约束、候选网格与平局规则，再跑回放；看过结果后不改网格。中断后接手，先确认它走到了哪一步。
- 提交信息、文档、代码注释用中文（README 例外：全英文、写给人看，owner 2026-10-09），沿用现有格式（`feat(<包>): …（裁定 R-…）`、合入用 `merge: …`）。
- 合入：验证过的工作直接以 `merge:` 提交合入 `main` 并推送（owner 授权，裁定 R-P7-I7）；合入前要求 owner 的 Mac 上全量测试、app 与 widget 零警告、UI 测试全过。
  做法：`git checkout main && git merge --no-ff <工作分支> -F <信息文件>`（`git merge -F -` 读不了标准输入，信息先写进文件），推 main，
  再把工作分支快进到 main 一并推。
- 改了引擎输出就升版本、更新指纹；存储与编码契约只追加。不接任何第三方依赖（owner 2026-10-08）。

## 构建与验证

- `swift test --no-parallel`（快速套件）；合入前 `DV_SLOW_TESTS=1 swift test --no-parallel`。详见 README「测试」。
- **云端（Linux）**：`tools/linux-check/setup-swift.sh` 装 Swift 6.2（mirror.gcr.io 的官方镜像层），`tools/linux-check/run.sh [--filter …]` 编并跑纯逻辑包、
  HealthKitSource（配 `os` 替身）、Ingestion 里 import 纯的文件与回放实验室的测试。能编的范围见 `docs/architecture.md` 第 7 节；Storage、AppCore、
  AppPresentation、SceneRendering、WidgetCore、WhoopClient、InspectCore、App / Widget / UITests 只能在 macOS 上编。Linux 上已知只有按位指纹一类
  （约 16 条，数学库末位不同）是红的，其余失败当真的看。派 Mac 之前先在这里过一遍。
- **只能在 Mac 上编的代码**：没法编译就逐行对声明做静态审查（必要时派子代理）；长的字面量与闭包组合拆成显式类型的小步（类型检查超时会让整个 target 编不过）。
- **macOS 验证在 owner 的 Mac 上跑**（GitHub 的 macOS runner 2026-10-02 起不可用，B6）：
  `cd ~/Longroad && git pull && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow`（要回放时去掉 `--skip-replay`）。
  结果作为一条提交推回工作分支：摘要、失败行、编译错误与警告在提交信息里，截图在 `docs/ui-screenshots/`。脚本默认拉 `claude/gifted-ride-wodtmy`，
  换分支设 `LONGROAD_BRANCH`。每轮约 40 分钟，只在合入前与预注册选参时跑。
- 回放数字以 macOS 为准（B3）；Linux 只做预览，写进 `docs/replay-previews-linux.md`。
