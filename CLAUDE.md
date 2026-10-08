# Longroad — 给 Claude 的项目说明

## 先读

1. **[docs/progress.md](docs/progress.md)**：当前进度、各任务状态与分支、owner 最新裁定、阻断项、下一步。接手时先读它，不要重做标为「中断」或「进行中」的任务。
2. 当前阶段的计划：[docs/superpowers/plans/2026-09-25-phase7-algorithms-and-data.md](docs/superpowers/plans/2026-09-25-phase7-algorithms-and-data.md)（只读你要做的任务节，加第 1 节 Global Constraints 与第 6.2 节预注册协议）。
3. 规格：[docs/superpowers/specs/2026-09-12-dual-wearable-health-app-design.md](docs/superpowers/specs/2026-09-12-dual-wearable-health-app-design.md)。

## 交接纪律

- **GitHub 账号只有一个：`Roger1of1`**（owner 2026-10-07）。仓库 `Roger1of1/Longroad`；推送、Actions、PR 都只用这个账号，不用、也不假设别的账号或组织。

- 每完成一步（提交、合入、跑完回放、owner 做出裁定、发现阻断）就更新 `docs/progress.md` 的状态表与「下一步」，与那一步的代码同一个提交。
- 预注册的任务（计划第 6.2 节）：先提交目标、约束、候选网格与平局规则，再跑回放；看过结果后不改网格。中断后接手，先确认它走到了哪一步。
- 提交信息、文档、代码注释用中文，沿用现有格式（`feat(<包>): …（裁定 R-…）`、合入用 `merge: 阶段 N 车道 X Tn——…`）。

## 构建与测试

- `swift test --no-parallel`（快速套件）；合并前 `DV_SLOW_TESTS=1 swift test --no-parallel`。详见 README「测试」。
- 云端（Linux）只能编纯逻辑包（VitalsCore、ModelEngine、AgeEngine、SceneEngine、ActionEngine、Experiment、Insights、FocusSession）与 HealthKitSource（配 `os` 替身，HealthKit 那几个文件跳过）；依赖 SwiftData / HealthKit / CryptoKit / os 的其余包（含经 Ingestion 的 EngineReplayLab / CLI）只能在 macOS 上编。回放数字与合入验证以 macOS 为准（`docs/progress.md` B2、B3）。
- 云端自查：`tools/linux-check/setup-swift.sh` 装 Swift 6.2（经 mirror.gcr.io 的官方镜像层，B2 的替代），`tools/linux-check/run.sh [--filter …]` 编并跑纯逻辑包、HealthKitSource 与回放实验室的测试（Ingestion 只收 import 纯的文件，加 `tools/linux-check/shims/` 两个替身；HealthKitSource 配 `tools/linux-check/os-shim/` 的 `os.Logger` 替身）。只能在 Mac 上编的测试，长的字面量与闭包组合先拆成显式类型的小步（2026-10-08 第六轮：一条夹具类型检查超时，整个 `swift test` 没编过）。按位指纹一类在 Linux 上是已知的平台差异（「档案编码…逐字节相同」2026-10-02 起比较前先排键，已不在其列），其余失败当真的看。派 macOS 之前先在这里过一遍。
- macOS 验证：手动触发 `.github/workflows/macos-verify.yml`（`task` = `test` / `test-slow` / `replay`，`replay_args` 如 `--preset full --output docs/replay-results.md`），读 job 日志与 artifact。macOS 分钟贵，只在合入前与预注册选参时跑。
- 合入：验证过的车道直接以 `merge:` 提交合入 `main` 并推送（owner 授权，裁定 R-P7-I7）。
