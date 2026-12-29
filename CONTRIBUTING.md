# 开发约定

写给参与这个仓库的人与 agent。产品与架构见 [README](README.md) 与 [docs/architecture.md](docs/architecture.md)，现状见 [docs/progress.md](docs/progress.md)。

## 分支与合入

- GitHub 账号只有一个：`Roger1of1`，仓库 `Roger1of1/Longroad`。
- Develop on a work branch (`claude/...`), never on `main`. `tools/mac-close-out.sh` validates the checked-out branch (or `LONGROAD_BRANCH`) and refuses `main`.
- Publication, push and merge authorization, and the validation required before a merge into `main`: see [CLAUDE.md](CLAUDE.md) (the single source of working rules).
- 不 rebase、不 force-push 已推送的分支。

## 提交

- Language rules (English for team- and GitHub-facing material, plain Chinese explanations for Roger): see [CLAUDE.md](CLAUDE.md).
  - Keep the existing type/scope convention: `feat(<scope>): ...`, `fix(<scope>): ...`, `test(<scope>): ...`, `refactor(<scope>): ...`, `chore(<scope>): ...`, `docs(<scope>): ...`.
  - For an explicitly authorized merge, use `merge: ...` in English.
- 每完成一步（提交、合入、跑完回放、owner 做出裁定、发现阻断），`docs/progress.md` 的状态与「下一步」与那一步的代码放在**同一个提交**里。
- 提交里不出现个人健康数据、令牌或密钥（WHOOP 凭据只在钥匙串；`whoop_probe.py` 的令牌与日志已被 `.gitignore` 挡住）。

## 裁定与预注册

- **裁定**有编号：`R-P<阶段>-…`（计划的裁定表）、`R-F…`（实地核对）、`D-UI-…`（UI 定稿）。代码注释引用编号，不复述理由；新裁定先记进计划的裁定表或
  `docs/progress.md` 第 3 节，再写代码。
- **预注册**（[阶段 7 计划](docs/plans/2026-09-25-phase7-algorithms-and-data.md)第 6.2 节）：凡是会触发推送或通知的参数（急性层、确认层、长期层、
  行为层的周报），先提交目标、约束、候选网格与平局规则，再在回放实验室里跑；看过结果后不改网格，要改就新预注册、换新种子。
  只影响画面的参数（坡度档、带宽、样式、文案）可直接取文献值或看一轮调参种子定，写明依据、留出种子照跑确认（R-P7-I22 ⑤）。
- Templates (1 November 2026): [replay preregistration](docs/plans/templates/replay-preregistration.md), whose evaluation-design
  section (Nestor et al. 2023's four criteria and the null set, EV-5) is required for any alert layer, and
  [validation targets](docs/plans/templates/validation-targets.md) for a readiness signal (EV-4).
- 回放先在 Linux 上预览（[docs/replay-previews-linux.md](docs/replay-previews-linux.md)，非正式），正式数字在 macOS 上跑、写进
  [docs/replay-results.md](docs/replay-results.md)（CLI 按节标记替换，节首写着命令）。

## 引擎与契约

- 改了引擎输出就升该包的版本（`ModelEngine.version` 等），更新按位指纹测试，并在提交信息里写明升版的理由。
- Every version bump (an engine, a shadow candidate, an analysis or a record version) adds one line, in the same commit, to the
  "Changed outputs" list of the current entry in [CHANGELOG.md](CHANGELOG.md): the old and new version, what output changed and why,
  which fingerprint or golden tests moved, and whether replay numbers move (TS-5; the convention is at the top of that file).
- 存储与编码契约只追加：`FeatureKey` 追加在末尾、事件 detail 的 JSON 缺键按旧口径解、`lnRMSSD` 这类键名不改；回放实验室的随机流编号只追加。
- 计算包（ModelEngine、AgeEngine、SceneEngine、ActionEngine、Experiment、FocusSession、Insights、FigureRig）不读时钟、不用系统随机源、
  不 import SwiftData / HealthKit / os；时刻与种子从参数进来。
- 新依赖写在 `Package.swift` 里，旁边一句理由；纯逻辑包同时更新 `tools/linux-check/Package.swift.linux`。不接任何第三方包、SDK 或预编译二进制
  （owner 2026-10-08 裁定，`ThirdPartyDependencyGuardTests`）。app 与组件里唯一的第三方素材是 Field Notebook 的四种字体（SIL OFL 1.1，D-UI-9）：
  是数据不是代码，原样随包、许可全文随包，`NotebookFontTests` 守。Exception: the standalone example `examples/widget-animation-mvp/`
  (not in `Package.swift` or `project.yml`, never linked into the app or widget) adapts MIT-licensed code from WidgetAnimation and
  Custom-Widgets, with the notices in its `Licenses/` folder; `ThirdPartyDependencyGuardTests` also refuses precompiled binaries there.

## 本地化

英文为主、简体中文第二。两套字，一种语言：

- **后端句子**（动作、通知、会话句、方法页正文、场景词汇、组件句）：`VitalsCore.LocalizedCopy` 双语目录，服务按 `AppLanguage.current` 渲染。
- **视图字**：String Catalog `Shared/Localizable.xcstrings`（app 与 widget 共用），一律用语义键，前缀按区：`common.` `root.` `onboarding.`
  `paywall.` `locked.` `settings.` `scene.` `focus.` `landing.` `widget.` `methods.`，读数区与详情页 `home.` `detail.`；插值写成
  `Text("paywall.price \(price)")`，目录键 `paywall.price %@`。新前缀四处一起加：`tools/strings.py` 的 `PREFIXES`、`StringCatalogFile.prefixes`、
  本节、规格 11.8（`UIStringCatalogTests.toolListsMatchGuards` 核对前两处）。
- **英文一律 sentence case**（D-UI-10 第 18 条）：只有句首与专有名词大写（Longroad、WHOOP、Apple Watch、Apple Health、App Store、iPhone、星期、月份…）；
  句中提到按钮或开关时照它的标签写（「tap Start free trial」）。例外：App Intents 的英文句子键与 Siri 短语、`InfoPlist.xcstrings`、组件库里的组件名
  照 Apple 的标题式大写。印戳、小注与铅笔旁注也句首大写（「Connected」「Page 3」）；英文值以小写字母开头的只许跟在数后面的单位（显式清单）、
  以占位符开头的值与 iPhone——`UIStringCatalogTests.englishValuesStartUppercase` 与 `tools/strings.py check` 同规则，加单位键要两处的清单一起加。
- **数字**：`scene.` `focus.` `landing.` `widget.` `onboarding.tour.` 除占位符外不许有数字；`home.` `detail.` `paywall.` `locked.` 可以有数字，但一律经占位符
  进来（常数取引擎常量，不写死）。读数区只有 `detail.source.*` 可以点名 WHOOP（来源中立，`ReadoutCatalogTests`）。
- 目录只经 `tools/strings.py` 改（`add` / `remove` / `format` / `check`）；并行分支合并目录走合并驱动，每个克隆配一次：
  `git config merge.xcstrings.driver "python3 tools/strings.py merge %O %A %B"`。
- 守门测试（`UIStringCatalogTests`、`XcodeCatalogTests`，按区另有 `OnboardingCatalogTests`、`PaywallCatalogTests`、`ReadoutCatalogTests`）：
  两种语言齐全、占位符成对、没有死键、禁用词、源码里的本地化字面量都是语义键、界面字面量无中文（调试页、注释、`#Preview`、日志除外）。

## 隐私

- 加 HealthKit 读项：`HealthReadItem` 加一项（受众、两种语言的用途说明）→ 规格第 4 节 → 隐私政策两份逐字同步（`PrivacyPolicyContent` 与
  [docs/privacy-policy.md](docs/privacy-policy.md)，`PrivacyPolicyContentTests` 比对）→ 实机清单加一项。
- 日志按隐私分级（R-P5-B17），诊断报告只在用户点开预览后由本人分享。
- 不把个人健康信息放进 iCloud（库排除备份；备份只有用户主动的加密导出）。

## 测试

- `swift test --no-parallel`（快速套件）；合入前 `DV_SLOW_TESTS=1 swift test --no-parallel`。慢测试写缩小版，完整版打 `.slowGate`。
- 只能在 Mac 上编的测试：长的字面量与闭包组合先拆成显式类型的小步（类型检查超时会让整个测试 target 编不过）。
- The same holds for code that also builds on Linux: the Mac's type checker is the slower one (the round on `78226561` stopped on a
  chained `map`/`reduce` that Linux compiled). Since 12 November 2026 `run.sh` and `app-typecheck/run-all.sh` fail on any expression
  over 2 s or function body over 6 s of Linux type-checking (`tools/linux-check/typecheck-time.py`); fix a reported line with a
  typed `let` per step or a plain loop, changing no behaviour.
- Swift Testing 的已知坑：
  - `#expect(a == 7 * 3_600)` 右边是纯整数字面量算式时按 `Int` 算，和左边的 `Double` 比较恒为假——写 `7.0 * 3_600`。
  - `#expect` 里可选值对整数字面量比较会走 `AnyHashable`，值相等也判不等——先解包或写成同类型。
  - `#expect` 里不能把键路径当谓词（`allSatisfy(\.x)`），宏展开报「call can throw」——改成闭包或先算出结果。
- 删 `import` 之前在本文件里查遍它提供的符号：`os` 不只有 `Logger`，还有 `OSAllocatedUnfairLock`、`OSSignposter`（2026-10-09 第十一轮：删了
  「没用」的 `import os`，HealthKit 那个文件在 Linux 上跳过、查不出来，Mac 上整个构建停在 HealthKitSource）。
- UI：新屏要有 `AccessibilityID`、巡览站点（`ScreenshotTourTests`）与无障碍审计用例；审计规则与豁免写在 `AccessibilityAuditTests` 的类型注释里。

## 验证

| 在哪 | 怎么跑 | 什么时候 |
|---|---|---|
| Anywhere off the Mac (a cloud session) | `tools/check.sh` (about 4 minutes); `tools/check.sh --full` (about 40: with the Swift package, the app's type-check and the Mac-only packages' tests) | Before every push (6 December 2026): the repository's hygiene (`tools/repo-check`: conflict markers, broken links, secrets, files over 5 MiB, Python the Mac's 3.9 cannot run, a default argument only the Mac's compiler rejects), the string catalog, the generated files (icons, the figure's art and clips, the drawn Home), the Python tools' tests on the pinned imaging versions and on Python 3.9; it makes its pinned environments itself. `--full` before a Mac round that follows Swift, App or Widget changes. Ends with a table and what the unpushed commits add to the history |
| 云端（Linux） | `tools/linux-check/setup-swift.sh` 一次，然后 `tools/linux-check/run.sh [--filter …]` | 每次提交前；since TS-4 (1 November 2026) fully green expected, every failure counts (fingerprints carry a glibc value beside the macOS one, `docs/architecture.md` sections 6 and 7); since 12 November 2026 slow type-checks fail it too (`typecheck-time.py`, about 1.5 minutes after the build; `LINUX_CHECK_TYPECHECK_TIME=0` skips them for a quick filtered run, never before a Mac round) |
| 云端（Linux），stub SDKs | `tools/linux-check/app-typecheck/run-all.sh` (about 20 minutes on 4 cores) | Before a Mac round that follows App, Widget, UI-test or Mac-only package changes (`CLAUDE.md`): compile errors, warnings and slow type-checks in the code only the Mac builds, and since 18 December 2026 the release harness's needles searched in each configuration's object code ([its README](tools/linux-check/app-typecheck/README.md)) |
| 云端（Linux），working stand-ins | `tools/linux-check/app-tests/run.sh [<target>[.<suite>]]` (about 8 minutes from scratch, seconds to build again after an edit) | After a change in AppCore, AppPresentation, WidgetCore, SceneRendering, InspectCore, Ingestion or WhoopClient, and before a Mac round (28 December 2026): it runs their tests, which until then only the Mac had run. The tests that need Apple's own frameworks are listed in `known-gaps.txt` ([its README](tools/linux-check/app-tests/README.md) says what a pass is worth) |
| owner 的 Mac | `cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow` | 合入 `main` 前、预注册选参时（要回放就去掉 `--skip-replay`） |
| GitHub Actions | `.github/workflows/macos-verify.yml`，只手动触发 | 备用：2026-10-02 起 macOS runner 不可用（阻断 B6） |
| GitHub Actions (Ubuntu) | `.github/workflows/figure-linux.yml`: FigureRig and SceneEngine tests (`tools/figure-rig/ci-tests.sh`), `node tools/test_player.js`, `intake.py --check`, `app-probe/run.sh check` | On a push to the work branch or `main` that touches the figure, a fork's pull request, or by hand on any branch; the app probe only on a push to `main` and by hand (5 December 2026, to stay within the free Actions minutes: a lane, and the work branch before a figure push, runs the three steps itself; the probe about 23 minutes in a cloud session since its seam check was made faster that night) |
| GitHub Actions (Ubuntu) | `.github/workflows/tools-linux.yml`: `tools/strings.py check` and `tools/linux-check/python-tests.sh` (job `tools`); `tools/linux-check/run.sh` (job `logic`) | `tools`: on a push to the work branch or `main` that touches what it checks (a lane runs `python-tests.sh` and `strings.py check` itself); `logic`: on a pull request ready for review, or by hand (5 December 2026) |
| GitHub Actions (Ubuntu) | `.github/workflows/repo-check.yml`: `tools/repo-check/repo_check.py` | On every push to the work branch or `main`, whatever it touches, and a pull request ready for review (6 December 2026; about 10 seconds) |

Mac 的结果作为一条提交推回工作分支：测试摘要、失败行、编译错误与警告写在提交信息里，截图在 `docs/ui-screenshots/`。
详见 [tools/README.md](tools/README.md)。
