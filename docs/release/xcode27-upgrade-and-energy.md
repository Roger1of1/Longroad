# 升级到 Xcode 27，与真机耗电测量（给 owner 的操作单）

> owner 2026-10-08：「升级工具链……崩溃和耗电……不接第三方 SDK，这几个可以先做」。代码一侧已做完（`CHANGELOG.md` 2026-10-09 一节）：
> iOS 27 的「有限历史」与锻炼心率区间都写好了、套着编译器版本门，**换上 Xcode 27 之后自动编进来**；MetricKit 的耗电量已进运行报告。
> 这份单子是 owner 在自己的 Mac 与手机上要做的事，按顺序来。

## When to upgrade, and the widget on iOS 27 (19 November 2026, Seattle; the outside review's D-5)

This section, in English, comes after the October steps below and wins where they differ.

- **Why it cannot wait for spring.** Every upload since 1826.2 has ended "Upload completed with warnings": the Mac builds with
  Xcode 26.3 (iOS 26.2 SDK), and from April 2027 App Store Connect takes only builds made with the iOS 27 SDK
  ([builds.md](builds.md)). The drawn-figure widget (D-UI-21, Internal and Beta) is the part most likely to break on a new SDK
  or system: its animation depends on how the system draws `Text(.timer)` with custom fonts and on WidgetKit's renderer
  ([widget handoff](../handoffs/widget-animation.md)), both undocumented behaviour that a new iOS can change.
- **Proposed date: December 2026, after the TestFlight check of the relay lanes on Roger's phone and before any App Store
  submission.** Not in March: a broken widget animation found then leaves no time before April. Roger picks the date (progress,
  "Owner to-dos").
- **Disk first.** The Mac mini has about 11 GB free (working-with-roger.md, the T7 build cache). macOS Tahoe 26.6 or later,
  Xcode 27 (about 10 GB unpacked, more while the `.xip` expands) and the iOS 27 simulator runtime (several GB) do not fit beside
  that. Before the upgrade: free space on the Mac, or install Xcode 27 to an external APFS volume, and keep the build cache on
  the T7 as now. Do not delete Roger's files on the T7.
- **A preview before the Mac moves.** Xcode Cloud already builds and tests on Xcode 27.1 ([xcode-cloud.md](../xcode-cloud.md)).
  Before the upgrade, add a one-off Xcode Cloud workflow on the work branch: scheme `Longroad Widget Check`, a Test action, the
  environment variable `TEST_RUNNER_LONGROAD_WIDGET_SIM_CHECK=1` (without it `WidgetSimCheckTests` skips itself). It shows
  whether the Internal app and both drawn widgets build and register on iOS 27 and whether the UI test can still place them on
  SpringBoard. It does not film or count the widget's pictures: `tools/widget-sim-check.sh` and `timed_check.py` do that on a Mac,
  taking `simctl` screenshots while the widgets play after the UI test has placed them, and the repository has no Xcode Cloud
  script for it. So the full check waits for the Mac upgrade.
- **After the upgrade, in this order:**
  1. the compile-only round, then the full round (section 2's command, with the T7 variables: CLAUDE.md, "Build and
     validation");
  2. `tools/widget-sim-check.sh` and `tools/widget-sim-check/timed_check.py` on the iOS 27 simulator, compared with the
     evidence of 19 November (`docs/ui-screenshots/widget-sim-7b4ff08d/`);
  3. a build made with Xcode 27 on Roger's phone, still on iOS 26, and on an iOS 27 phone when one is available: the
     motion test and the drawn widget for flicker, blank or doubled frames, and a black tile (an Internal build: since 17
     December 2026 the Beta has the drawn widget without its motion test; since 18 December the drawn widget is the one
     named "Hillside Walker" in those builds' Home Screen gallery);
  4. the release harness on the archive (it reads every font the table names).
- **What the upgrade compiles for the first time:** the two iOS 27 code paths of section 2 below, and the Swift 6.4 warnings
  (the four configurations must stay at 0).

## 0. 先后顺序（为什么不现在就升）

1. ~~先在 Xcode 26.3 上验完、把阶段 6 合入 main~~：已完成（2026-10-09，第十轮全绿后合入 `14299a3`）。
   合入 main 的东西是在熟悉的工具链上验过的；升级之后再出的红，就只可能是工具链带来的，好查。
2. **再升 macOS 与 Xcode**（第 1 节），升完全量跑一遍（第 2 节）。
3. 上架用哪一版编：Apple 照往年惯例，每年春天起要求上传的版本用新 SDK 编（以 App Store Connect 的公告为准）。我们反正要升，1.0 直接用 Xcode 27 编最省事。

## 1. 升级（约 1–2 小时，大头是下载）

1. **先确认这台 Mac 能装**：苹果菜单 › 关于本机，「芯片」一行要是 Apple M 系列。Xcode 27 只支持 Apple 芯片的 Mac；如果写的是 Intel，就装不了，
   这时告诉我，改用 Xcode Cloud（会员每月含 25 小时）编与测。
2. **备份**：Time Machine 先备一次（升 macOS 前的常规动作）。
3. **升 macOS**：系统设置 › 通用 › 软件更新，升到 macOS Tahoe **26.6 或更新**（Xcode 27 的最低要求；现在是 15.7）。
4. **装 Xcode 27**：Mac App Store 搜 Xcode 直接更新；或者在 developer.apple.com/download 下 `.xip`。
   想留一条退路的话，更新前把现在的 `/Applications/Xcode.app` 改名成 `Xcode-26.3.app`（两个版本可以并存）。
5. **第一次打开**：在终端里
   ```bash
   sudo xcode-select -s /Applications/Xcode.app
   sudo xcodebuild -license accept
   xcodebuild -runFirstLaunch
   xcodebuild -downloadPlatform iOS        # iOS 27 的模拟器运行时，几个 GB
   xcodebuild -version                     # 应是 Xcode 27.x
   swift --version                         # 应是 Swift 6.4
   brew upgrade xcodegen                   # 工程文件是 xcodegen 按 project.yml 生成的，新 Xcode 要新一点的 xcodegen
   ```
6. 退路：Xcode 27 真出了大问题，`sudo xcode-select -s /Applications/Xcode-26.3.app` 就回到老的，现在那套照旧能跑（26.3 在 Tahoe 上照样能用）。

## 2. 升完第一次全量跑

```bash
cd ~/Longroad && git fetch origin && git checkout <work branch> && git pull --rebase && LONGROAD_DERIVED_DATA="/Volumes/Longroad Build/DerivedData-LongroadCloseOut" LONGROAD_LOG_ROOT="/Volumes/Longroad Build/close-out-logs" caffeinate -i tools/mac-close-out.sh --skip-replay --ui-tests --slow
```

脚本会在推回的提交信息里写上 `macOS 26.x / Xcode 27.x`。预计会看到的：

- **第一次编进来的两段 iOS 27 代码**（有限历史 `earliestAuthorizedSampleDate`、锻炼心率区间 `zoneGroupsByType`）：是照 Apple 文档写的，
  但之前没有任何编译器真编过它们；有编译错误就在推回的提交信息里，我来修。
- **Swift 6.4 的新警告**：阶段 6 要求零警告，新冒出来的我来清。
- 模拟器：脚本优先用「iPhone 17 Pro」，iOS 27 的运行时里没有就自动挑第一台 iPhone 模拟器，不用管。
- 回放数字不受影响（引擎没改），不用重跑回放。

绿了之后合入 main；之后的 Mac 验证一律在 Xcode 27 上跑。

**最低系统已定（owner 2026-10-08）**：留 iOS 26，升 Xcode 27 也不改部署目标（`Package.swift` 与 `project.yml` 不动）。还在 iOS 26 的 iPhone 也能装、也能用，
iOS 27 才有的功能按系统版本自动开关。

## 3. 真机耗电测量（Instruments 的 Power Profiler，不用装任何东西）

场景动画全天在跑、后台还有 HealthKit 唤醒，上架前在真机上量一次。两种录法，任选：

### A. 不插线录（推荐：最接近平时用的样子）

手机要 iOS 26 以上，装的是 Xcode 或 TestFlight 装的版本（据报 App Store 装的版本不在可选列表里）。

1. 手机：设置 › 隐私与安全性 › **开发者模式** 打开（第一次要先用数据线连过 Xcode 一次才会出现）。
2. 设置 › 开发者 › **Performance Trace**：打开，模式选 **Power Profiler**，在 app 列表里把 Longroad 勾上。
3. 设置 › 控制中心：把 **Performance Trace** 加进控制中心。
4. 录：从控制中心点开始 → 正常用 Longroad（下面 3 段各录一次）→ 再点一下停止。手机会生成一个 `.aar` 文件，**隔空投送到 Mac**，双击用 Instruments 打开。
5. 录的时候**不要充电**（充电时系统整体功耗记为 0）。

### B. 插线录

Xcode 里 Product › Profile（⌘I）→ 模板选 **Blank** → 点「+」加 **Power Profiler** → 设备选你的手机、进程选 Longroad → 录。
要看整机功耗的话，用无线调试连（Window › Devices and Simulators 里勾「Connect via network」），不然线在充电、整机一栏是 0。

Since research BG-1 (1 November 2026) also add the **os_signpost** instrument and filter on the subsystem `com.longroad.app`:
each trigger (`foreground`, `backgroundRefresh`, `sleepObserver`…), the settlement, the engine run (`engineReplay` against
`engineAdvance`), the HealthKit reads, the report, the scene refresh, the widget reloads and timeline builds, and the launch
compaction are intervals, in the categories `pipeline`, `healthkit`, `engine`, `store` and `widget`. On iOS 27.0 traces from the
Control Center widget may fail to record: record with the phone attached to Xcode, as here. The shareable run report
(Settings › Data) now also lists the latest background refreshes (day, delay after the requested start, time used, expiration,
steps skipped for lack of time) and the HealthKit observer deliveries per type.

### 录哪三段、看什么

| 段 | 怎么用 | 看什么 |
|---|---|---|
| 前台场景 | 打开 app 停在场景屏 10 分钟，什么也不点 | Longroad 一行的 CPU、GPU、显示三条的功耗影响；场景动画一直在动，这一段就是它的成本，记下平均值 |
| 专注 | 开一次专注、熄屏、Live Activity 在锁屏上 20 分钟 | 熄屏后 Longroad 自己的 CPU 应很低（锁屏上的 Live Activity 由系统画） |
| 后台一夜 | 不录 trace，看第二天的 MetricKit | 设置 › 数据 › 运行报告：Energy 表的后台时长与 CPU、Work intervals 里 `healthObserver` 与 `backgroundRefresh` 的次数（实机清单第 50 项） |

另外看一眼手机 设置 › 电池：正常用一天，Longroad 不该排进前几名。量完把三段的数（只记数）告诉我，或者把 `.aar` 文件放到 Mac 上我告诉你怎么导出摘要。

## 4. 崩溃、卡顿、耗电的汇总：Xcode Organizer（不接任何 SDK）

TestFlight 与 App Store 的版本，用户在系统里同意了「与 App 开发者共享」的，崩溃、卡顿（Hang）、耗电、写盘、启动时间都会自动汇总到
Xcode › Window › **Organizer**（左上选 Longroad，左栏 Crashes / Hangs / Energy / Disk Writes / Launch Time 等）。这是系统自带的，
隐私标签照旧是「不收集数据」（`ThirdPartyDependencyGuardTests` 守着不让任何第三方 SDK 进来）。

- 崩溃：Organizer 里点开一条能看到符号化后的调用栈，可以直接「Open in Project」跳到代码。看到了告诉我哪一条，或截图给我。
- app 自己也存 MetricKit 的诊断（崩溃、卡顿、耗电），只在本机，本人在 设置 › 数据 › 运行报告 里决定发不发（第 3 节表里的那份报告）。
