# Task 1 报告：Xcode 工程、app 与 widget target、组合根、档案与 seed、实机清单

日期 2026-09-18。分支 `main`。

## 做了什么

**工程**
- `brew install xcodegen`（2.46.0）。`project.yml` + `tools/generate-project.sh` 进仓库，`DualVitals.xcodeproj/` 进 `.gitignore`。
- 两个 target：`DualVitals`（application）与 `DualVitalsWidget`（app-extension，嵌入主 app）。部署目标 iOS 26.0，与 `Package.swift` 的 `.iOS(.v26)` 过渡值一致（`xcodebuild -version` = 26.3 < 27，按简报保留过渡值与 `#available` 门控）。
- 脚本注入 `MARKETING_VERSION`（读仓库根新建的 `VERSION` 文件，当前 `3.0.0`）、`CURRENT_PROJECT_VERSION`（`git rev-list --count HEAD`）、可选 `DEVELOPMENT_TEAM`（环境变量，装真机时设）。两个 target 共用同一份值——已在生成的 app 与 appex 的 Info.plist 里核对到 `CFBundleShortVersionString = 3.0.0`。
- 新增 `DualVitalsKit-Package` scheme（见「简报与实际不符处」第 1 条）。

**Package.swift**
- 新增五个库 target 与各自测试 target：`AgeEngine`（VitalsCore, ModelEngine）、`SceneEngine`（VitalsCore）、`FocusSession`（VitalsCore）、`SceneRendering`（SceneEngine, VitalsCore；import SwiftUI）、`AppCore`（Ingestion, AgeEngine, SceneEngine, FocusSession, Storage, HealthKitSource）。每个包一个命名空间占位文件（`version = "3.0.0"`）与一个立项测试。
- `HealthKitSource` 加 `ModelEngine` 依赖（`HealthProfileReading.biologicalSex()` 返回 `ModelEngine.Sex`）。

**Ingestion**
- `ProfileSettings`：四个字段、默认值、`load(from:)` / `save(to:)`（UserDefaults 键 `profile.settings`，JSON `.sortedKeys`；解不开退回默认值）。
- `UserProfileBuilder.ageYears(dateOfBirth:on:calendar:)`：按 `calendar` 时区取当地 (年, 月, 日)，`year − birthYear`，(月, 日) 元组小于生日则减一；缺年份、负年龄 → nil。`profile(...)`：sex / dob 缺失 → nil；`ageYears = Double(整年)`；周期长度越出 `menstrualCycleLengthRange = 20...45` 归 nil（裁定值，注释写明）。
- `EngineSeed.loadOrCreate(defaults:generator:)`：键 `engine.seed`，十进制字符串；已有且能解析为 UInt64 则原样返回，否则 generator 一次并写入。

**HealthKitSource**
- `HealthProfileReading` 协议（三个方法，签名照简报）。
- `HealthKitProfileReader(store:now:calendar:)`（后两个参数有默认值，`init(store:)` 调用形式不变）：`biologicalSex()` 映射 `.notSet`/`.other` → nil；`dateOfBirthComponents()` 把 `HKError.errorNoData` 归 nil，其它错误照抛；`menstrualCycleLengthDays(lookbackDays:)` 用 `HKSampleQuery` 查带 `HKMetadataKeyMenstrualCycleStart == true` 的月经样本，起点按当地日去重后取相邻间隔中位数，不足两个起点 → nil。另有 `readTypes` 与 `requestAuthorization()`（组合根读档案前要权限；不在协议里）。

**App target**（`App/`）
- `AppEnvironment`（`@Observable @MainActor final class`）：`let store` / `let health`、`profile` / `engine` / `coordinator`、`needsProfile`、`bootstrap()`。`static func production(now:calendar:)` 做 App Group 容器 URL → 专用目录（目录级排除备份）→ `VitalsSchema.container(at:)` → 逐文件 `excludeFromBackup(at:)`（放开库之后，文件才存在）→ schema 标记 TODO（Task 10）→ `VitalsStore`、`HealthKitSource`、`WhoopAPIAdapter`（Keychain → `WhoopSession` → `WhoopAPI`）、`HealthKitProfileReader`、App Group `UserDefaults`。`bootstrap()` 申请档案读权限 → 读性别 / 生日（失败 = 档案缺失）→ 读经期中位间隔（失败只是周期项 nil）→ `UserProfileBuilder.profile` → `apply`：档案不变不重建；缺失则两 actor 置 nil、`needsProfile = true`；否则 `EngineSeed.loadOrCreate` + `EngineService` + `SettlementCoordinator(HealthKitSummaryAdapter)`。
- `DualVitalsApp`：一个占位 `Text`（档案缺失时显示「请在健康 app 设置生日与性别」）；组合根建不起来时显示原因而不是崩溃。
- `App/Info.plist`、`App/DualVitals.entitlements` 手写进仓库（`GENERATE_INFOPLIST_FILE = NO`）。

**Widget target**（`Widget/`）
- `DualVitalsWidgetBundle`（`@main`）+ `DualVitalsWidget.swift`（占位 `StaticConfiguration`、`PlaceholderProvider`、`PlaceholderEntry`、`PlaceholderWidgetView`，systemSmall / systemMedium）。`Widget/Info.plist`（`NSExtensionPointIdentifier = com.apple.widgetkit-extension`）、`Widget/DualVitalsWidget.entitlements`（只 App Groups）。
- 已用 `nm` 核对生成的 appex 二进制：只含 VitalsCore / Storage / SceneEngine / FocusSession / SceneRendering 的符号，没有 Ingestion / WhoopClient / ModelEngine / AgeEngine。

**文档**
- `docs/field-validation.md`：第 0 项补「开放周期 `updated_at` 是否随 strain 累积变化」（含若变则 Task 11 只看 `timezoneOffset` 的处置）；新增第 12（手表心率 / 步数到手机延迟）、13（reload 延迟与限流）、14（自定义 `ProgressView(timerInterval:)` 三家族是否连续动）、15（Live Activity 更新预算 / `staleDate` / 收尾 15 分钟 / `LiveActivityIntent` 从组件启动）项，每项写明结论只改哪些常量与退路。
- README 目录表加 `project.yml` 一行，实机清单条目数更新。

**顺手**：`Sources/WhoopClient/WebAuthenticator.swift` 去掉 `?? ASPresentationAnchor()` 回退（iOS 26 弃用 `UIWindow.init()`，这是 app scheme 构建里唯一的编译器 warning）；`anchorProvider` 在 `authorize` 里必已赋值，缺失改为 `preconditionFailure`（编程错误一律 precondition 的既有原则）。无测试引用该路径。

## project.yml 的关键决定

| 项 | 值 |
|---|---|
| bundle id | `com.thinkspace.dualvitals` / `com.thinkspace.dualvitals.widget` |
| 部署目标 | iOS 26.0（与 Package.swift 同值；Xcode 27 到位后两处一起改） |
| 语言模式 | `SWIFT_VERSION = 6.0`，`SWIFT_STRICT_CONCURRENCY = complete` |
| 设备 | `TARGETED_DEVICE_FAMILY = 1`（iPhone），关 Mac Catalyst / Designed for iPad / visionOS |
| app entitlements | `com.apple.developer.healthkit`、`com.apple.developer.healthkit.background-delivery`、`com.apple.security.application-groups = [group.com.thinkspace.dualvitals]` |
| widget entitlements | 只 `application-groups` |
| app Info.plist 键 | `UIBackgroundModes = [fetch, processing]`、`BGTaskSchedulerPermittedIdentifiers = [com.thinkspace.dualvitals.refresh]`、`NSSupportsLiveActivities = YES`、`NSHealthShareUsageDescription`（只读，不写 Health，故无 `NSHealthUpdateUsageDescription`）、`UILaunchScreen = {}`、`UIApplicationSceneManifest`（单 scene）、竖屏 |
| widget Info.plist 键 | `NSExtension.NSExtensionPointIdentifier = com.apple.widgetkit-extension` |
| 版本 | `MARKETING_VERSION` ← `VERSION` 文件；`CURRENT_PROJECT_VERSION` ← git 提交数；两 target 同值 |
| 签名 | `CODE_SIGN_STYLE = Automatic`，`DEVELOPMENT_TEAM` 由环境变量注入（默认空；模拟器构建不需要） |
| 包链接 | app：AppCore, Ingestion, Storage, HealthKitSource, ModelEngine, WhoopClient, VitalsCore；widget：Storage, SceneEngine, FocusSession, SceneRendering, VitalsCore |
| scheme | `DualVitals`（build app + widget，test 段空）；`DualVitalsKit-Package`（见下） |

## 三条命令输出末尾

`swift test --no-parallel`（768 → 789，新增 21）：

```
􁁛  Test run with 789 tests in 66 suites passed after 20.485 seconds.
```

`xcodebuild build -scheme DualVitalsKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro'`：

```
** BUILD SUCCEEDED **
```

`xcodebuild clean build -project DualVitals.xcodeproj -scheme DualVitals -destination 'platform=iOS Simulator,name=iPhone 17 Pro'`（干净构建，app + widget extension）：

```
** CLEAN SUCCEEDED **
2026-09-18 23:15:16.007 appintentsmetadataprocessor[46542:13480489] warning: Metadata extraction skipped. No AppIntents.framework dependency found.
** BUILD SUCCEEDED **
```

**warning 说明**：编译器 warning 为零。唯一一条是 `appintentsmetadataprocessor` 在 app target 的 `ExtractAppIntentsMetadata` 步骤打的「没有 AppIntents.framework 依赖，跳过元数据提取」——Xcode 对每个不链接 AppIntents 的 app target 都会打这一条，不是代码问题。Task 15 给 app 加 App Shortcuts（AppIntents）后自然消失；不为消它加一个空 `import AppIntents`。

附加检查（不在验收里）：`xcodebuild test -scheme DualVitalsKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro'`——新 scheme 的 test 段能在模拟器上跑全部 11 个包测试 bundle，788 / 789 通过，**1 个阶段 1 的既有测试在 iOS 模拟器上红**：

```
✘ Test "目录级排除：设标志之后在目录里新建的文件，也被系统算作排除" recorded an issue at VitalsStoreLocationTests.swift:35:9: Expectation failed: try isExcludedFromBackup(storeURL)
✘ Test run with 91 tests in 10 suites failed after 1.135 seconds with 1 issue.
** TEST FAILED **
```

这条测试断言「目录设了 `isExcludedFromBackup` 之后，目录里新建文件的该属性也为 true」——这是 macOS 行为（`swift test` 一直绿），iOS 模拟器上属性不传播。与本任务无关、没动它；后果见「疑虑」第 0 条。

## 变异验证

1. `UserProfileBuilder.ageYears` 的 floor 改成四舍五入（按月日折算小数年后 `.rounded()`）→ 「整年量化在生日前一天与当天分别得到 N−1 与 N」红（生日前一天得 36 ≠ 35），「按日历时区取当地日」也红；还原后绿。
2. `EngineSeed.loadOrCreate` 删掉「已有则返回」分支、每次都调 `generator()` → 「seed 首次生成后再次读取原样返回」红（`calls == 2`、`second != first`），「UInt64.max 往返」也红；还原后绿。

两处还原均与备份逐字 diff 为空后再跑一次全绿。

## 简报与实际不符处

1. **`xcodebuild -scheme DualVitalsKit-Package` 原命令与 `.xcodeproj` 放仓库根冲突。** 仓库根有了 `DualVitals.xcodeproj` 之后，`xcodebuild -scheme X` 不带 `-project` 会解析到工程而不是 `Package.swift`，SwiftPM 自动生成的 `DualVitalsKit-Package` scheme 就不可见。处置：在 `project.yml` 加同名 scheme——build 段建 app + widget（它们链接全部 11 个库，等于把整个包编一遍），test 段列出包的 11 个测试 target（xcodegen 的 build 段只能引用本工程 target，包 target 只能进 test 段，源码里是 `fatalError("Package target is only available for testable")`）。差别：`xcodebuild build` 不再编译包的测试 target；`xcodebuild test -scheme DualVitalsKit-Package` 可以在模拟器上跑全部包测试。
2. **`AppEnvironment` 的 `let store` 与「`bootstrap()` 做三步」互斥。** `store` 是 `let` 就必须在 `init` 前有容器。按「签名是唯一真相」：三步 + 容器放 `static func production(now:calendar:) throws`，`init` 只收依赖（多了 `whoop` / `profileReader` / `defaults` / `now` / `calendar` 参数），`bootstrap()` 只做读档案 → 建引擎。schema 标记的 TODO 调用点在 `production` 里。
3. **`HealthKitProfileReader.init` 多两个默认参数**（`now`、`calendar`），经期回看窗口要锚点与「同一天」定义；`init(store:)` 调用形式不变。另加 `readTypes` 与 `requestAuthorization()`——不申请权限读不到特征类型；不进协议。
4. **「包版本」没有既有定义**：`Package.swift` 无版本，`ModelEngine.version` 是引擎版本。新建仓库根 `VERSION` 文件（`3.0.0`）作 `MARKETING_VERSION` 的唯一来源。
5. **`HealthKitSource` 新增对 `ModelEngine` 的依赖**（简报没提，但 `biologicalSex() -> Sex?` 要求）。方向是 HealthKit 边界依赖引擎，不反向，符合「引擎包不 import HealthKit」。widget 不链接 HealthKitSource，不受影响。
6. **`UserProfile` 的文档注释与简报规则有出入**：`UserProfile.menstrualCycleLengthDays` 注释说「有记录但算不出中位周期时填 `defaultMenstrualCycleLengthDays`（28）」，简报的协议只给 `Double?`（不足两次起点 → nil）且 builder 越界归 nil。按简报实现：只有 1 次起点的用户周期项为 nil（不加 Fourier 项），而不是 28。注释没改（属 ModelEngine），留给控制者裁定。
7. **widget 占位多了一个文件** `Widget/DualVitalsWidget.swift`（Widget + Provider + Entry + View 四个伴生类型），bundle 单独一文件——按「不同类型放不同文件」拆的。
8. **顺手改了阶段 1 的 `WebAuthenticator`**（见上），为的是 app scheme 零编译器 warning。

## 疑虑

0. **存储的 iCloud 备份排除在 iOS 上可能只剩「目录级」这一道，而它的文档依据是 macOS 上验的。** `VitalsStoreLocation` 的类型注释说主要保护来自目录级排除、「已用真实文件验证过」——那次验证是 `swift test`（macOS）。iOS 模拟器上目录标志不传播到新建文件的属性（上面那条红测试）。Apple 文档写「标记目录即排除其全部内容」，所以备份行为上多半仍然安全，但没有实机证据。本任务的处置：`production()` 里逐文件的 `excludeFromBackup(at:)` 改到 **开库之后** 调（简报的顺序是开库之前——那时文件还不存在，等于空调；WAL/SHM 在开库后才有）。建议控制者：① 裁定这条阶段 1 测试是「macOS 专属、iOS 跳过」还是「iOS 上必须成立」；② 在实机清单加一项，用 `xcrun`/备份大小核实 App Group 里的 `VitalsStore/` 是否真的不进 iCloud 备份。
1. **实机路径一行没跑过。** 本任务全部在模拟器上验证；`HealthKitProfileReader` 三个查询、`requestAuthorization`、App Group 容器、Keychain 都要在真机上第一次跑。特别是 `dateOfBirthComponents()` 未填生日时是否真抛 `HKError.errorNoData`（头文件只说 nullable + error）——两条路径都归「档案缺失」，只影响日志，但要核实。
2. **`DEVELOPMENT_TEAM` 为空时 Xcode 自动挑了本机唯一的团队**（模拟器 `.xcent` 里 `application-identifier = Q62JUS4WQ2.…`）。装真机前用 `DEVELOPMENT_TEAM=… tools/generate-project.sh` 显式注入，避免换机器时签名漂移。
3. **`bootstrap()` 只申请档案三类的读权限**；HealthKitSource 的六个量、`refreshSourceCache()`、观察者注册都留给 Task 12。此刻 `SettlementCoordinator` 虽已建好，但调 `settle` 会因 `sourceCacheNotReady` 落 degraded——本任务没有任何触发调它，属预期。
4. **无 asset catalog**：app 没有图标与 AccentColor，装机是白图标。Task 15 做 app 屏时补。
5. **`ProfileSettings` 与 `EngineSeed` 都走 App Group UserDefaults**，widget 进程可读；seed 与档案不是秘密，但 Task 14 写 widget 时别在那边写这两个键。
6. `UserProfileBuilder.menstrualCycleLengthRange = 20...45` 是裁定值（规格未给），注释已标；Task 2 做月经锚点时若有更好的依据可改。
