# 阶段 1：数据底座 实现计划

> **2026-09-25 注（阶段 6 计划裁定 R-P6-33，产品改名 Longroad）**：本计划里的反向域名标识符已直接替换为改名后的值（`com.thinkspace.dualvitals…` → `com.longroad.app…`，App Group `group.com.longroad.app`）；其余文字是历史记录，原样保留。

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 让 WHOOP API v2 与 HealthKit 的每日观测稳定、幂等、可重放地落进本地 SwiftData，并由四级触发在每天首个 SCORED 出现时自动结算。

**Architecture:** 一个 Swift package `DualVitalsKit`，四个目标：`VitalsCore`（纯值类型与日边界、上下文标签逻辑，无任何平台依赖）、`WhoopClient`（OAuth token actor + v2 端点，仅依赖 Foundation）、`HealthKitSource`（来源过滤查询，iOS 专有）、`Storage`（SwiftData 三层表 + 幂等 ingest）。计算逻辑全部是纯函数，平台 I/O 藏在协议后面，因此绝大多数测试可以在 macOS 上用 `swift test` 秒级跑完。

**Tech Stack:** Swift 6.2（严格并发）、Swift Testing、SwiftData、HealthKit、AuthenticationServices、BackgroundTasks、os.Logger。

## Global Constraints

以下约束对每个任务都成立，不在单个任务里重复。

- 部署目标 iOS 27 / watchOS 27。Apple Watch Series 12 出厂即 watchOS 27，配对 iPhone 需 iOS 27，不保留 iOS 26 路径。
- Swift 6.2，严格并发。所有 `public` 类型 `Sendable`。
- 禁止 `try!`、强制解包 `!`、`print()`。日志一律用 `os.Logger`。
- 禁止手工修改 `.pbxproj`。阶段 1 全部在 Swift package 内完成，不需要 Xcode 工程。
- 禁止 `@Published` / `@StateObject` / `@ObservedObject` / `@EnvironmentObject`。需要观察时用 `@Observable @MainActor`。
- 只用 async/await，不用 `DispatchQueue`。
- SwiftData `@Model`：所有属性必须有默认值或为 optional；所有 relationship 为 optional；**禁止 `@Attribute(.unique)`**（幂等靠先查后写，见 Task 8）。
- 不同类型放不同文件。
- `ModelConfiguration` 的落盘分支必须用**显式 `url:`**，指向 App Group 容器（`group.com.longroad.app`）内 `VitalsStoreLocation` 专用子目录里的 `default.store`，且 `cloudKitDatabase: .none`。App Store 5.1.3(ii) 禁止个人健康信息进 iCloud。
  **不要用 `groupContainer:`** —— 它把最终路径交给 SwiftData 自己解析，调用方拿不到真实路径，就没法对着目录设 `isExcludedFromBackup`；而目录级排除是保护 `-wal`/`-shm` 伴生文件的唯一可靠手段（逐文件打标志守不住：SQLite 干净关闭会删掉 WAL，下次打开重建的是新文件，标志随之丢失）。见 Task 15 的修正说明。
- `VitalsCore` 与 `WhoopClient` **不得** import SwiftData 或 HealthKit。
- WHOOP `client_id` / `client_secret` 只存 Keychain，绝不进二进制、绝不进仓库。
- 常量（风险比、保留比、Gompertz b、阈值）写成带来源 URL 与日期注释的版本化常量。
- 测试框架 Swift Testing（`@Test` / `@Suite` / `#expect`），不用 XCTest。
- **本项目的标准测试命令是 `swift test --no-parallel`。** SwiftData 的内存容器在进程内有并发负载时创建与销毁会段错误。实测定位：全量并行 15 次崩 1 次；排除 Storage 测试后并行 15 次零崩（说明 Storage 是必要条件）；全量加 `--no-parallel` 15 次零崩。suite 内的 `.serialized` 挡不住，因为不同 suite 之间仍并行。这个规模下串行反而更快（0.52 秒 vs 0.77 秒），代价为零。
- 建 `ModelContainer` 的 suite 仍保留 `.serialized`，作为第二道防线，并在上方注释说明原因。

### 命名基线

| 项 | 值 |
|---|---|
| Bundle id | `com.longroad.app` |
| App Group | `group.com.longroad.app` |
| OAuth 回调 scheme | `dualvitals://whoop/callback` |
| Keychain service | `com.longroad.app.whoop` |
| Logger subsystem | `com.longroad.app` |

### 测试命令

```bash
# 快速回路：VitalsCore / WhoopClient / Storage
# --no-parallel 是必须的，原因见上面的全局约束
swift test --no-parallel

# 完整回路（含 HealthKitSource，需模拟器）
# scheme 名是 SPM 自动生成的 DualVitalsKit-Package，不是 DualVitalsKit
xcodebuild build -scheme DualVitalsKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

---

## Task 0：前置检查（不写代码，5 分钟）

**这一步必须先做，否则 Task 1 的 `Package.swift` 无法编译。**

### 已实测的工具链现状（2026-09-12）

| 项 | 当前值 | 阶段 1 需要 |
|---|---|---|
| macOS | 15.7.7 (24G720) | 26（Xcode 27 的前提） |
| Xcode | 26.3 (17C529) | 27 |
| Swift | 6.2.4 | 6.2 ✓ 已满足 |
| iOS SDK | 26.2 | 27 |
| 模拟器 | iPhone 17 Pro 可用 ✓ | — |

**已实测**：`platforms: [.iOS(.v27)]` 在 Xcode 26.3 下报
`reference to member 'v27' cannot be resolved without a contextual type`。
`.v27` 这个枚举值在 Swift 6.2.4 的 PackageDescription 里不存在，不是警告是硬错误。

### 过渡策略：先用 .v26 开工，升级后一次性收口

> **2026-10-08 更正（owner 裁定）**：最低系统**留 iOS 26**，升 Xcode 27 也不改部署目标——最低系统只是下限，iOS 26 目标的 app 照样装在 Series 12
> 配的 iOS 27 手机上，下面「不要把 `.v26` 当成最终部署目标」的理由不成立。Step 4 的 a 作废；b 已换成编译器与系统双门
>（`#if compiler(>=6.4)` + `#available(iOS 27.0, macOS 27.0, *)`，2026-10-08，见 `docs/progress.md`），升 Xcode 27 后自动生效，不删门控。

阶段 1 的实现代码里**只有一处**真的需要 iOS 27 API：Task 11 的
`HKWorkout.zoneGroupsByType`（心率区间）。其余全部是 Foundation、CryptoKit、
SwiftData 与长期存在的 HealthKit API（`HKSourceQuery`、`HKStatisticsCollectionQuery`、
`HKObserverQuery`、`enableBackgroundDelivery`）。

因此：

- Package.swift 今天写 `.iOS(.v26)`，Task 11 的区间读取用 `#available(iOS 27, *)` 门控，
  低版本返回空数组（动作 D 的采纳信号会回退到 WHOOP 的 `zone_durations`，这本就是规格里的回退路径）。
- Task 1 到 15 全部可以现在完成，包括模拟器上的 HealthKit 测试。
- Xcode 27 到位后执行"收口"（见本任务 Step 4），这是一次机械改动，有测试兜底。

**不要**把 `.v26` 当成最终部署目标。规格第 4.5 节依赖的
`heartRateVariabilityRMSSD`（iOS 27 新增）、新授权流、Series 12 的 5 秒心率
都要 iOS 27；Series 12 出厂即 watchOS 27，配对 iPhone 必须 iOS 27，
用 iOS 26 目标发布等于这台表上跑不了。

- [ ] **Step 1: 确认当前工具链（如果上表已核对过就直接勾掉）**

```bash
sw_vers; xcodebuild -version; swift --version | head -1
xcodebuild -showsdks | grep -i iphoneos
```

- [ ] **Step 2: 确认模拟器存在**

```bash
xcrun simctl list devices available | grep -i "iPhone 17"
```

如果没有 iPhone 17 Pro，把本计划所有 `-destination` 里的机型换成实际可用的一台，并在此处记下换成了什么。

- [ ] **Step 3: 注册 WHOOP 开发者 app（为 Task 6 与第 18 节实机验证做准备）**

访问 https://developer.whoop.com ，创建一个 app：
- Redirect URI 填 `dualvitals://whoop/callback`
- Scopes 勾选 `read:recovery` `read:cycles` `read:sleep` `read:workout` `read:profile` `read:body_measurement` `offline`

拿到 Client ID 与 Client Secret 后**不要写进任何文件**，先放在密码管理器里，Task 6 会通过设置页粘贴进 Keychain。

- [ ] **Step 4: 升级到位后收口（Xcode 27 安装完成时做，不阻塞 Task 1-15）**

升级步骤（需要用户本人操作，需要密码与交互确认）：

1. 系统设置 → 通用 → 软件更新，升到 macOS 26。约两三小时，主要是下载，中途会重启。
2. 从 App Store 或 https://developer.apple.com/download 安装 Xcode 27。
3. `sudo xcode-select -s /Applications/Xcode.app`
4. 验证：`xcodebuild -showsdks | grep iphoneos` 出现 `iphoneos27.x`。

收口改动（三处，全部有测试兜底）：

```bash
# a. 部署目标
#    Package.swift: .iOS(.v26) → .iOS(.v27)，删掉那行过渡注释

# b. 去掉 Task 11 的版本门控
#    Sources/HealthKitSource/HealthKitQuerying.swift 的 zoneDurations(from:)
#    删除 #available 分支，直接读 workout.zoneGroupsByType

# c. 全回路确认
swift test --no-parallel
xcodebuild build -scheme DualVitalsKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

收口后提交：

```bash
git add Package.swift Sources/HealthKitSource
git commit -m "chore: 部署目标升到 iOS 27，去掉心率区间的版本门控

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 1：Package 脚手架与 VitalsCore 标识符

**Files:**
- Create: `Package.swift`
- Create: `Sources/VitalsCore/Identifiers.swift`
- Create: `Sources/VitalsCore/ScoreState.swift`
- Test: `Tests/VitalsCoreTests/IdentifierTests.swift`

**Interfaces:**
- Consumes: 无（首个任务）
- Produces: `CycleID`、`SleepID`、`WorkoutID`（均为 `struct { public let rawValue: String }`，`Hashable, Sendable, Codable, CustomStringConvertible`）；`ScoreState`（`enum: String` — `.scored` = `"SCORED"`、`.pendingScore` = `"PENDING_SCORE"`、`.unscorable` = `"UNSCORABLE"`）

- [ ] **Step 1: 写失败的测试**

创建 `Tests/VitalsCoreTests/IdentifierTests.swift`：

```swift
import Testing
@testable import VitalsCore

@Suite("标识符与打分状态")
struct IdentifierTests {

    @Test("CycleID 按 rawValue 相等")
    func cycleIDEquality() {
        #expect(CycleID("abc") == CycleID("abc"))
        #expect(CycleID("abc") != CycleID("abd"))
    }

    @Test("标识符是透明的 JSON 字符串，不是嵌套对象")
    func identifierEncodesAsBareString() throws {
        let data = try JSONEncoder().encode(CycleID("93845"))
        #expect(String(decoding: data, as: UTF8.self) == "\"93845\"")

        let decoded = try JSONDecoder().decode(SleepID.self, from: Data(#""s-1""#.utf8))
        #expect(decoded.rawValue == "s-1")
    }

    @Test("ScoreState 用 WHOOP 的大写字面量")
    func scoreStateRawValues() {
        #expect(ScoreState.scored.rawValue == "SCORED")
        #expect(ScoreState.pendingScore.rawValue == "PENDING_SCORE")
        #expect(ScoreState.unscorable.rawValue == "UNSCORABLE")
        #expect(ScoreState(rawValue: "SCORED") == .scored)
    }

    @Test("只有 SCORED 才算有分数")
    func isScored() {
        #expect(ScoreState.scored.hasScore)
        #expect(!ScoreState.pendingScore.hasScore)
        #expect(!ScoreState.unscorable.hasScore)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test
```

期望：编译失败，`no such module 'VitalsCore'`（`Package.swift` 尚不存在）。

- [ ] **Step 3: 写最小实现**

创建 `Package.swift`：

```swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DualVitalsKit",
    // 过渡值。Xcode 27 到位后改回 .iOS(.v27) 并去掉 Task 11 的 #available 门控。
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "VitalsCore", targets: ["VitalsCore"]),
    ],
    targets: [
        .target(name: "VitalsCore"),
        .testTarget(name: "VitalsCoreTests", dependencies: ["VitalsCore"]),
    ]
)
```

创建 `Sources/VitalsCore/Identifiers.swift`：

```swift
import Foundation

/// WHOOP 生理周期的标识符。周期 = 醒来到下一次主睡眠结束，不是日历日。
public struct CycleID: Hashable, Sendable, Codable, CustomStringConvertible {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public var description: String { rawValue }

    public init(from decoder: any Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// WHOOP 睡眠记录的标识符。v2 起为 UUID 字符串。
public struct SleepID: Hashable, Sendable, Codable, CustomStringConvertible {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public var description: String { rawValue }

    public init(from decoder: any Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

/// 锻炼记录的标识符。WHOOP 与 HealthKit 各有一套，用前缀区分来源。
public struct WorkoutID: Hashable, Sendable, Codable, CustomStringConvertible {
    public let rawValue: String
    public init(_ rawValue: String) { self.rawValue = rawValue }
    public var description: String { rawValue }

    public init(from decoder: any Decoder) throws {
        rawValue = try decoder.singleValueContainer().decode(String.self)
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
```

创建 `Sources/VitalsCore/ScoreState.swift`：

```swift
import Foundation

/// WHOOP 对 cycle / sleep / recovery 三种资源统一使用的打分状态。
///
/// 来源：https://developer.whoop.com/docs/developing/user-data/recovery/ （2026-09-12 核实）
/// `score` 对象只在 `SCORED` 时存在；`PENDING_SCORE` 表示 WHOOP 仍在评估；
/// `UNSCORABLE` 通常是该时间段的用户指标数据不足。
public enum ScoreState: String, Sendable, Codable, CaseIterable {
    case scored = "SCORED"
    case pendingScore = "PENDING_SCORE"
    case unscorable = "UNSCORABLE"

    /// 只有 `SCORED` 的记录带 score 对象，也只有它能进入模型与检测器。
    public var hasScore: Bool { self == .scored }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test
```

期望：4 个测试全部 PASS。

- [ ] **Step 5: 提交**

```bash
git add Package.swift Sources/VitalsCore Tests/VitalsCoreTests
git commit -m "feat(core): 标识符与 WHOOP 打分状态

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 2：VitalsCore 观测记录值类型

**Files:**
- Create: `Sources/VitalsCore/RecoveryRecord.swift`
- Create: `Sources/VitalsCore/SleepRecord.swift`
- Create: `Sources/VitalsCore/CycleRecord.swift`
- Create: `Sources/VitalsCore/WorkoutRecord.swift`
- Test: `Tests/VitalsCoreTests/RecordTests.swift`

**Interfaces:**
- Consumes: Task 1 的 `CycleID`、`SleepID`、`WorkoutID`、`ScoreState`
- Produces: 四个 `Sendable, Codable, Equatable` 的 struct。字段与 WHOOP API v2 一一对应，单位在属性名或注释里写死：
  - `RecoveryRecord(cycleID:sleepID:scoreState:userCalibrating:restingHeartRate:hrvRMSSD:spo2Percentage:skinTempCelsius:updatedAt:)`，心率 bpm、HRV 毫秒、皮温摄氏
  - `SleepRecord(sleepID:start:end:timezoneOffset:isNap:scoreState:totalSleepTime:remTime:slowWaveTime:awakeTime:respiratoryRate:sleepNeeded:updatedAt:)`，时长全部 `TimeInterval` 秒
  - `CycleRecord(cycleID:start:end:timezoneOffset:strain:scoreState:updatedAt:)`，`end == nil` 表示用户正处于该周期
  - `WorkoutRecord(workoutID:start:end:sport:strain:zoneDurations:source:)`，`zoneDurations` 为 `[TimeInterval]`（6 个元素，zone 0 到 5）
  - `WorkoutSource` 枚举：`.whoop` / `.appleWatch`

- [ ] **Step 1: 写失败的测试**

创建 `Tests/VitalsCoreTests/RecordTests.swift`：

```swift
import Foundation
import Testing
@testable import VitalsCore

@Suite("观测记录值类型")
struct RecordTests {

    @Test("PENDING 的 recovery 没有任何生理读数")
    func pendingRecoveryHasNoReadings() {
        let r = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s"),
            scoreState: .pendingScore, userCalibrating: false,
            restingHeartRate: nil, hrvRMSSD: nil,
            spo2Percentage: nil, skinTempCelsius: nil,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(!r.isUsableForModelling)
    }

    @Test("校准期的 recovery 可用但需降权")
    func calibratingRecoveryIsUsableButDownweighted() {
        let r = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s"),
            scoreState: .scored, userCalibrating: true,
            restingHeartRate: 52, hrvRMSSD: 61,
            spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        // 规格 5.7：校准期仍入滤波，但观测噪声方差 ×4
        #expect(r.isUsableForModelling)
        #expect(r.observationNoiseMultiplier == 4.0)
    }

    @Test("正常 recovery 不降权")
    func scoredRecoveryFullWeight() {
        let r = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s"),
            scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: 61,
            spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(r.observationNoiseMultiplier == 1.0)
    }

    @Test("小睡不计入 TST 统计")
    func napIsFlagged() {
        let nap = SleepRecord(
            sleepID: SleepID("n"), start: Date(timeIntervalSince1970: 3600),
            end: Date(timeIntervalSince1970: 5400), timezoneOffset: 0,
            isNap: true, scoreState: .scored,
            totalSleepTime: 1500, remTime: 0, slowWaveTime: 300,
            awakeTime: 300, respiratoryRate: 14.2, sleepNeeded: nil,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(!nap.countsTowardNightlyTotal)
    }

    @Test("主睡眠计入 TST 统计")
    func mainSleepCounts() {
        let main = SleepRecord(
            sleepID: SleepID("m"), start: Date(timeIntervalSince1970: 0),
            end: Date(timeIntervalSince1970: 28800), timezoneOffset: 0,
            isNap: false, scoreState: .scored,
            totalSleepTime: 27000, remTime: 5400, slowWaveTime: 4800,
            awakeTime: 1800, respiratoryRate: 14.2, sleepNeeded: 28000,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(main.countsTowardNightlyTotal)
    }

    @Test("慢波睡眠短于 30 分钟时 HRV 观测噪声放大")
    func shortSlowWaveInflatesHRVNoise() {
        // 规格 5.6：WHOOP HRV 向最后一段慢波睡眠加权，SWS 极短时算法退化
        let short = SleepRecord(
            sleepID: SleepID("m"), start: Date(timeIntervalSince1970: 0),
            end: Date(timeIntervalSince1970: 28800), timezoneOffset: 0,
            isNap: false, scoreState: .scored,
            totalSleepTime: 27000, remTime: 5400, slowWaveTime: 1500,
            awakeTime: 1800, respiratoryRate: 14.2, sleepNeeded: 28000,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(short.hrvNoiseMultiplier == 4.0)

        let normal = SleepRecord(
            sleepID: SleepID("m"), start: Date(timeIntervalSince1970: 0),
            end: Date(timeIntervalSince1970: 28800), timezoneOffset: 0,
            isNap: false, scoreState: .scored,
            totalSleepTime: 27000, remTime: 5400, slowWaveTime: 4800,
            awakeTime: 1800, respiratoryRate: 14.2, sleepNeeded: 28000,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(normal.hrvNoiseMultiplier == 1.0)
    }

    @Test("当前周期的 end 为 nil")
    func openCycle() {
        let c = CycleRecord(
            cycleID: CycleID("1"), start: Date(timeIntervalSince1970: 0),
            end: nil, timezoneOffset: 28800, strain: nil,
            scoreState: .pendingScore, updatedAt: Date(timeIntervalSince1970: 0)
        )
        #expect(c.isOpen)
    }

    @Test("锻炼区间时长按 zone 索引访问")
    func zoneDurations() {
        let w = WorkoutRecord(
            workoutID: WorkoutID("w1"), start: Date(timeIntervalSince1970: 0),
            end: Date(timeIntervalSince1970: 3600), sport: "running",
            strain: 12.4, zoneDurations: [600, 900, 1200, 600, 240, 60],
            source: .whoop
        )
        #expect(w.duration(inZone: 2) == 1200)
        #expect(w.duration(inZone: 9) == 0)
        // 动作 D 的采纳判据：zone 1-2 占比 ≥70% 且 zone 4-5 <5 分钟
        #expect(abs(w.lowIntensityFraction - (900 + 1200) / 3600.0) < 0.0001)
        #expect(w.highIntensitySeconds == 300)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter RecordTests
```

期望：编译失败，`cannot find 'RecoveryRecord' in scope`。

- [ ] **Step 3: 写最小实现**

创建 `Sources/VitalsCore/RecoveryRecord.swift`：

```swift
import Foundation

/// WHOOP API v2 `recovery` 资源的一条记录。
///
/// 字段来源：https://developer.whoop.com/api/ （2026-09-12 核实）
/// 本 app 不使用 `recovery_score` —— 它在校准期基于人群常模而非个人基线（规格 5.7）。
public struct RecoveryRecord: Sendable, Codable, Equatable {
    public let cycleID: CycleID
    public let sleepID: SleepID
    public let scoreState: ScoreState
    /// WHOOP 仍在用人群常模而非个人基线时为 true。连续 4 次 recovery 后转 false。
    public let userCalibrating: Bool
    /// 睡眠期静息心率，bpm。向最后一段慢波睡眠加权。
    public let restingHeartRate: Double?
    /// 睡眠期 rMSSD，毫秒。
    public let hrvRMSSD: Double?
    public let spo2Percentage: Double?
    /// 皮肤温度绝对值，摄氏度。不是相对基线的偏差。
    public let skinTempCelsius: Double?
    public let updatedAt: Date

    public init(
        cycleID: CycleID, sleepID: SleepID, scoreState: ScoreState,
        userCalibrating: Bool, restingHeartRate: Double?, hrvRMSSD: Double?,
        spo2Percentage: Double?, skinTempCelsius: Double?, updatedAt: Date
    ) {
        self.cycleID = cycleID
        self.sleepID = sleepID
        self.scoreState = scoreState
        self.userCalibrating = userCalibrating
        self.restingHeartRate = restingHeartRate
        self.hrvRMSSD = hrvRMSSD
        self.spo2Percentage = spo2Percentage
        self.skinTempCelsius = skinTempCelsius
        self.updatedAt = updatedAt
    }

    /// 规格 5.7：只有 SCORED 才入模。校准期仍入模但降权。
    public var isUsableForModelling: Bool {
        scoreState.hasScore && restingHeartRate != nil && hrvRMSSD != nil
    }

    /// 规格 5.7：校准期观测噪声方差 ×4。
    public var observationNoiseMultiplier: Double {
        userCalibrating ? 4.0 : 1.0
    }

    /// 规格 5.7：校准期不进入任何检测器。
    public var isUsableForDetection: Bool {
        isUsableForModelling && !userCalibrating
    }
}
```

创建 `Sources/VitalsCore/SleepRecord.swift`：

```swift
import Foundation

/// WHOOP API v2 `sleep` 资源的一条记录。所有时长单位为秒。
public struct SleepRecord: Sendable, Codable, Equatable {
    public let sleepID: SleepID
    public let start: Date
    public let end: Date
    /// 记录该睡眠时用户所在时区相对 UTC 的偏移，秒。
    public let timezoneOffset: TimeInterval
    public let isNap: Bool
    public let scoreState: ScoreState
    /// 总睡眠时长，不含清醒时间。
    public let totalSleepTime: TimeInterval?
    public let remTime: TimeInterval?
    public let slowWaveTime: TimeInterval?
    public let awakeTime: TimeInterval?
    public let respiratoryRate: Double?
    /// WHOOP 算出的个体化睡眠需求，含睡眠债与前日 strain 的分量。
    public let sleepNeeded: TimeInterval?
    public let updatedAt: Date

    /// 规格 5.6：慢波睡眠短于此阈值时，WHOOP 的 HRV 加权算法退化。
    public static let minimumSlowWaveForReliableHRV: TimeInterval = 30 * 60

    public init(
        sleepID: SleepID, start: Date, end: Date, timezoneOffset: TimeInterval,
        isNap: Bool, scoreState: ScoreState, totalSleepTime: TimeInterval?,
        remTime: TimeInterval?, slowWaveTime: TimeInterval?, awakeTime: TimeInterval?,
        respiratoryRate: Double?, sleepNeeded: TimeInterval?, updatedAt: Date
    ) {
        self.sleepID = sleepID
        self.start = start
        self.end = end
        self.timezoneOffset = timezoneOffset
        self.isNap = isNap
        self.scoreState = scoreState
        self.totalSleepTime = totalSleepTime
        self.remTime = remTime
        self.slowWaveTime = slowWaveTime
        self.awakeTime = awakeTime
        self.respiratoryRate = respiratoryRate
        self.sleepNeeded = sleepNeeded
        self.updatedAt = updatedAt
    }

    /// 规格 4.2：nap 单独标记，不计入 TST。
    public var countsTowardNightlyTotal: Bool { !isNap && scoreState.hasScore }

    /// 规格 5.6：SWS <30 分钟的夜，该夜 HRV 观测噪声方差 ×4。
    public var hrvNoiseMultiplier: Double {
        guard let sws = slowWaveTime else { return 4.0 }
        return sws < Self.minimumSlowWaveForReliableHRV ? 4.0 : 1.0
    }
}
```

创建 `Sources/VitalsCore/CycleRecord.swift`：

```swift
import Foundation

/// WHOOP API v2 `cycle` 资源的一条记录。
///
/// cycle 是生理周期而非日历日：醒来时开始，下一次主睡眠结束时结束。
/// 来源：https://developer.whoop.com/docs/developing/user-data/cycle/
public struct CycleRecord: Sendable, Codable, Equatable {
    public let cycleID: CycleID
    public let start: Date
    /// nil 表示用户当前正处于这个周期。
    public let end: Date?
    public let timezoneOffset: TimeInterval
    public let strain: Double?
    public let scoreState: ScoreState
    public let updatedAt: Date

    public init(
        cycleID: CycleID, start: Date, end: Date?, timezoneOffset: TimeInterval,
        strain: Double?, scoreState: ScoreState, updatedAt: Date
    ) {
        self.cycleID = cycleID
        self.start = start
        self.end = end
        self.timezoneOffset = timezoneOffset
        self.strain = strain
        self.scoreState = scoreState
        self.updatedAt = updatedAt
    }

    public var isOpen: Bool { end == nil }
}
```

创建 `Sources/VitalsCore/WorkoutRecord.swift`：

```swift
import Foundation

/// 锻炼记录的来源。规格 4.2：两边都有时保留 Apple 记录取心率区间，WHOOP 记录只供 strain。
public enum WorkoutSource: String, Sendable, Codable, CaseIterable {
    case whoop
    case appleWatch
}

/// 一次锻炼。区间时长按 zone 0 到 5 排列，单位秒。
public struct WorkoutRecord: Sendable, Codable, Equatable {
    public let workoutID: WorkoutID
    public let start: Date
    public let end: Date
    public let sport: String?
    public let strain: Double?
    /// 6 个元素，索引即 zone 编号。缺失时为空数组。
    public let zoneDurations: [TimeInterval]
    public let source: WorkoutSource

    public init(
        workoutID: WorkoutID, start: Date, end: Date, sport: String?,
        strain: Double?, zoneDurations: [TimeInterval], source: WorkoutSource
    ) {
        self.workoutID = workoutID
        self.start = start
        self.end = end
        self.sport = sport
        self.zoneDurations = zoneDurations
        self.strain = strain
        self.source = source
    }

    public var duration: TimeInterval { end.timeIntervalSince(start) }

    public func duration(inZone zone: Int) -> TimeInterval {
        guard zoneDurations.indices.contains(zone) else { return 0 }
        return zoneDurations[zone]
    }

    /// 规格 8.2 动作 D：zone 1-2 时长占总时长的比例。
    public var lowIntensityFraction: Double {
        let total = zoneDurations.reduce(0, +)
        guard total > 0 else { return 0 }
        return (duration(inZone: 1) + duration(inZone: 2)) / total
    }

    /// 规格 8.2 动作 D：zone 4-5 的秒数，判据要求 <300 秒。
    public var highIntensitySeconds: TimeInterval {
        duration(inZone: 4) + duration(inZone: 5)
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter RecordTests
```

期望：8 个测试全部 PASS。

- [ ] **Step 5: 提交**

```bash
git add Sources/VitalsCore Tests/VitalsCoreTests
git commit -m "feat(core): WHOOP 观测记录值类型与降权规则

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 3：生理日边界

**Files:**
- Create: `Sources/VitalsCore/PhysiologicalDay.swift`
- Create: `Sources/VitalsCore/DayBoundary.swift`
- Test: `Tests/VitalsCoreTests/DayBoundaryTests.swift`

**Interfaces:**
- Consumes: Task 2 的 `CycleRecord`、`SleepRecord`、`RecoveryRecord`
- Produces:
  - `PhysiologicalDay(cycleID:behaviorWindow:morningRecovery:timezoneOffset:)`，`behaviorWindow: Range<Date>`
  - `enum DayBoundary`，静态方法 `behaviorWindow(for:sleeps:) -> Range<Date>?` 与 `assemble(cycles:sleeps:recoveries:) -> [PhysiologicalDay]`

- [ ] **Step 1: 写失败的测试**

创建 `Tests/VitalsCoreTests/DayBoundaryTests.swift`：

```swift
import Foundation
import Testing
@testable import VitalsCore

@Suite("生理日边界")
struct DayBoundaryTests {

    /// 构造一个从 t0 开始、时长 h 小时的周期。
    private func cycle(_ id: String, startHour: Double, endHour: Double?,
                       offset: TimeInterval = 0) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id),
            start: Date(timeIntervalSince1970: startHour * 3600),
            end: endHour.map { Date(timeIntervalSince1970: $0 * 3600) },
            timezoneOffset: offset, strain: 10,
            scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func sleep(_ id: String, startHour: Double, endHour: Double,
                       isNap: Bool = false) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id),
            start: Date(timeIntervalSince1970: startHour * 3600),
            end: Date(timeIntervalSince1970: endHour * 3600),
            timezoneOffset: 0, isNap: isNap, scoreState: .scored,
            totalSleepTime: (endHour - startHour) * 3600 * 0.9,
            remTime: 3600, slowWaveTime: 3600, awakeTime: 600,
            respiratoryRate: 14, sleepNeeded: 28800,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    @Test("行为窗口从周期开始到下一次主睡眠入睡")
    func windowEndsAtNextMainSleepOnset() throws {
        // 周期 8:00 开始，当晚 23:00 上床
        let c = cycle("1", startHour: 8, endHour: 31)
        let sleeps = [sleep("s1", startHour: 23, endHour: 31)]
        let window = try #require(DayBoundary.behaviorWindow(for: c, sleeps: sleeps))
        #expect(window.lowerBound == Date(timeIntervalSince1970: 8 * 3600))
        #expect(window.upperBound == Date(timeIntervalSince1970: 23 * 3600))
    }

    @Test("小睡不结束行为窗口")
    func napDoesNotCloseWindow() throws {
        let c = cycle("1", startHour: 8, endHour: 31)
        let sleeps = [
            sleep("nap", startHour: 14, endHour: 14.5, isNap: true),
            sleep("s1", startHour: 23, endHour: 31),
        ]
        let window = try #require(DayBoundary.behaviorWindow(for: c, sleeps: sleeps))
        #expect(window.upperBound == Date(timeIntervalSince1970: 23 * 3600))
    }

    @Test("当前周期尚无主睡眠时窗口开放到周期末")
    func openCycleFallsBackToCycleEnd() throws {
        let c = cycle("1", startHour: 8, endHour: nil)
        let window = DayBoundary.behaviorWindow(for: c, sleeps: [])
        #expect(window == nil)
    }

    @Test("主睡眠早于周期开始时不构成窗口")
    func sleepBeforeCycleStartIsIgnored() throws {
        let c = cycle("2", startHour: 8, endHour: 31)
        // 这条睡眠属于上一个周期
        let sleeps = [sleep("prev", startHour: 0, endHour: 8)]
        #expect(DayBoundary.behaviorWindow(for: c, sleeps: sleeps) == nil)
    }

    @Test("组装时把 recovery 按 cycleID 挂到对应的日")
    func assembleAttachesRecovery() throws {
        let c1 = cycle("1", startHour: 8, endHour: 31)
        let c2 = cycle("2", startHour: 31, endHour: 55)
        let s1 = sleep("s1", startHour: 23, endHour: 31)
        let s2 = sleep("s2", startHour: 47, endHour: 55)
        let r1 = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s1"),
            scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: 61, spo2Percentage: 96,
            skinTempCelsius: 33.1, updatedAt: Date(timeIntervalSince1970: 0)
        )
        let days = DayBoundary.assemble(cycles: [c1, c2], sleeps: [s1, s2], recoveries: [r1])
        #expect(days.count == 2)
        #expect(days[0].cycleID == CycleID("1"))
        #expect(days[0].morningRecovery?.hrvRMSSD == 61)
        #expect(days[1].morningRecovery == nil)
    }

    @Test("时区偏移随周期携带，跨时区日归属不变")
    func timezoneOffsetTravelsWithCycle() throws {
        // 东八区飞到零时区：周期的 offset 从 +8h 变成 0
        let c1 = cycle("1", startHour: 8, endHour: 31, offset: 8 * 3600)
        let c2 = cycle("2", startHour: 31, endHour: 55, offset: 0)
        let s1 = sleep("s1", startHour: 23, endHour: 31)
        let s2 = sleep("s2", startHour: 47, endHour: 55)
        let days = DayBoundary.assemble(cycles: [c1, c2], sleeps: [s1, s2], recoveries: [])
        #expect(days[0].timezoneOffset == 8 * 3600)
        #expect(days[1].timezoneOffset == 0)
    }

    @Test("组装结果按周期开始时间升序")
    func assembleIsSorted() throws {
        let c1 = cycle("1", startHour: 8, endHour: 31)
        let c2 = cycle("2", startHour: 31, endHour: 55)
        let s1 = sleep("s1", startHour: 23, endHour: 31)
        let s2 = sleep("s2", startHour: 47, endHour: 55)
        // 故意逆序传入
        let days = DayBoundary.assemble(cycles: [c2, c1], sleeps: [s2, s1], recoveries: [])
        #expect(days.map(\.cycleID) == [CycleID("1"), CycleID("2")])
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter DayBoundaryTests
```

期望：编译失败，`cannot find 'DayBoundary' in scope`。

- [ ] **Step 3: 写最小实现**

创建 `Sources/VitalsCore/PhysiologicalDay.swift`：

```swift
import Foundation

/// 一个生理日：一个 WHOOP 周期，加上它的行为聚合窗口与当日清晨的 recovery。
///
/// 规格 4.3：所有"一天"以 `cycle_id` 为键，不用日历日。
/// 这保证"昨天的行为"与"今晨的状态"属于同一个生理周期。
public struct PhysiologicalDay: Sendable, Equatable {
    public let cycleID: CycleID
    /// 行为项聚合区间：周期开始 到 下一次主睡眠入睡。
    public let behaviorWindow: Range<Date>
    /// 该周期结束时产生的 recovery。尚未打分时为 nil。
    public let morningRecovery: RecoveryRecord?
    public let timezoneOffset: TimeInterval

    public init(
        cycleID: CycleID, behaviorWindow: Range<Date>,
        morningRecovery: RecoveryRecord?, timezoneOffset: TimeInterval
    ) {
        self.cycleID = cycleID
        self.behaviorWindow = behaviorWindow
        self.morningRecovery = morningRecovery
        self.timezoneOffset = timezoneOffset
    }
}
```

创建 `Sources/VitalsCore/DayBoundary.swift`：

```swift
import Foundation

/// 把 WHOOP 的 cycle / sleep / recovery 三类记录组装成生理日。
public enum DayBoundary {

    /// 行为项的聚合窗口：周期开始 到 该周期内第一次主睡眠的入睡时刻。
    ///
    /// 返回 nil 表示该周期还没有对应的主睡眠（用户仍醒着，或数据尚未同步），
    /// 此时不应结算 —— 规格 4.4 要求缺失不插值。
    public static func behaviorWindow(for cycle: CycleRecord, sleeps: [SleepRecord]) -> Range<Date>? {
        let onset = sleeps
            .filter { $0.countsTowardNightlyTotal && $0.start > cycle.start }
            .min { $0.start < $1.start }?
            .start
        guard let onset, onset > cycle.start else { return nil }
        return cycle.start..<onset
    }

    /// 组装成按时间升序的生理日序列。没有完整行为窗口的周期被跳过。
    public static func assemble(
        cycles: [CycleRecord],
        sleeps: [SleepRecord],
        recoveries: [RecoveryRecord]
    ) -> [PhysiologicalDay] {
        let recoveryByCycle = Dictionary(
            recoveries.map { ($0.cycleID, $0) },
            uniquingKeysWith: { lhs, rhs in lhs.updatedAt >= rhs.updatedAt ? lhs : rhs }
        )
        return cycles
            .sorted { $0.start < $1.start }
            .compactMap { cycle in
                guard let window = behaviorWindow(for: cycle, sleeps: sleeps) else { return nil }
                return PhysiologicalDay(
                    cycleID: cycle.cycleID,
                    behaviorWindow: window,
                    morningRecovery: recoveryByCycle[cycle.cycleID],
                    timezoneOffset: cycle.timezoneOffset
                )
            }
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter DayBoundaryTests
```

期望：7 个测试全部 PASS。

- [ ] **Step 5: 提交**

```bash
git add Sources/VitalsCore Tests/VitalsCoreTests
git commit -m "feat(core): 以 WHOOP 生理周期为键的日边界

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 4：被动上下文标签

**Files:**
- Create: `Sources/VitalsCore/ContextLabel.swift`
- Create: `Sources/VitalsCore/ContextLabeler.swift`
- Test: `Tests/VitalsCoreTests/ContextLabelerTests.swift`

**Interfaces:**
- Consumes: Task 2 的 `CycleRecord`、`SleepRecord`
- Produces:
  - `enum ContextLabel: String` — `.travel` / `.training` / `.late` / `.weekend` / `.exogenous` / `.transientImmune`
  - `struct LabelInputs(cycle:previousCycle:mainSleep:strainPercentile90:medianSleepOnsetSecondsOfDay:activeTravelDaysRemaining:calendar:)`
  - `enum ContextLabeler`，静态方法 `labels(_:) -> Set<ContextLabel>` 与 `travelDurationDays(offsetChangeSeconds:) -> Double`

- [ ] **Step 1: 写失败的测试**

创建 `Tests/VitalsCoreTests/ContextLabelerTests.swift`：

```swift
import Foundation
import Testing
@testable import VitalsCore

@Suite("被动上下文标签")
struct ContextLabelerTests {

    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        // swiftlint:disable:next force_unwrapping — TimeZone(identifier: "UTC") 是编译期常量
        c.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return c
    }

    private func cycle(id: String, startEpoch: TimeInterval, offset: TimeInterval,
                       strain: Double?) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: Date(timeIntervalSince1970: startEpoch),
            end: nil, timezoneOffset: offset, strain: strain,
            scoreState: .scored, updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func sleep(startEpoch: TimeInterval) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID("s"), start: Date(timeIntervalSince1970: startEpoch),
            end: Date(timeIntervalSince1970: startEpoch + 28800), timezoneOffset: 0,
            isNap: false, scoreState: .scored, totalSleepTime: 27000,
            remTime: 5400, slowWaveTime: 4800, awakeTime: 1800,
            respiratoryRate: 14, sleepNeeded: 28800,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    @Test("东向跨 3 时区标 TRAVEL，持续 3 天")
    func eastwardTravel() {
        // 规格 5.2：东向每时区 1 天
        #expect(ContextLabeler.travelDurationDays(offsetChangeSeconds: 3 * 3600) == 3.0)
    }

    @Test("西向跨 6 时区持续 3 天")
    func westwardTravel() {
        // 规格 5.2：西向每时区 0.5 天
        #expect(ContextLabeler.travelDurationDays(offsetChangeSeconds: -6 * 3600) == 3.0)
    }

    @Test("跨 10 时区也封顶在 7 天")
    func travelCappedAtSevenDays() {
        #expect(ContextLabeler.travelDurationDays(offsetChangeSeconds: 10 * 3600) == 7.0)
    }

    @Test("时区变化不足 2 小时不算旅行")
    func smallOffsetChangeIsNotTravel() {
        // 夏令时切换是 1 小时，不应触发
        #expect(ContextLabeler.travelDurationDays(offsetChangeSeconds: 3600) == 0)
    }

    @Test("时区偏移变化 ≥2 小时时打 TRAVEL")
    func travelLabelFromOffsetChange() {
        let prev = cycle(id: "1", startEpoch: 0, offset: 8 * 3600, strain: 10)
        let cur = cycle(id: "2", startEpoch: 86400, offset: 0, strain: 10)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cur, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels.contains(.travel))
    }

    @Test("旅行余日未耗尽时继续带 TRAVEL")
    func travelCarryover() {
        let cur = cycle(id: "3", startEpoch: 172800, offset: 0, strain: 10)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cur, previousCycle: nil, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 1.5, calendar: utc
        ))
        #expect(labels.contains(.travel))
    }

    @Test("前一日 Strain 达到个人 90 分位时打 TRAINING")
    func trainingLabel() {
        let prev = cycle(id: "1", startEpoch: 0, offset: 0, strain: 17.2)
        let cur = cycle(id: "2", startEpoch: 86400, offset: 0, strain: 8)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cur, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16.0, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels.contains(.training))
    }

    @Test("前一日 Strain 低于 90 分位不打 TRAINING")
    func noTrainingLabelBelowThreshold() {
        let prev = cycle(id: "1", startEpoch: 0, offset: 0, strain: 12.0)
        let cur = cycle(id: "2", startEpoch: 86400, offset: 0, strain: 8)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cur, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16.0, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(!labels.contains(.training))
    }

    @Test("入睡晚于 28 日中位数 60 分钟时打 LATE")
    func lateLabel() {
        // 中位入睡 23:00 = 82800 秒；本夜 00:30 次日 = 1800 秒（跨午夜）
        let onset = Date(timeIntervalSince1970: 86400 + 1800)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cycle(id: "2", startEpoch: 86400, offset: 0, strain: 8),
            previousCycle: nil, mainSleep: sleep(startEpoch: onset.timeIntervalSince1970),
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: 82800,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels.contains(.late))
    }

    @Test("入睡只晚 20 分钟不打 LATE")
    func notLateWithinTolerance() {
        let onset = Date(timeIntervalSince1970: 82800 + 1200)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: cycle(id: "2", startEpoch: 0, offset: 0, strain: 8),
            previousCycle: nil, mainSleep: sleep(startEpoch: onset.timeIntervalSince1970),
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: 82800,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(!labels.contains(.late))
    }

    @Test("周五与周六夜打 WEEKEND")
    func weekendLabel() {
        // 1970-01-02 是周五
        let friday = cycle(id: "f", startEpoch: 86400 + 8 * 3600, offset: 0, strain: 8)
        let fridayLabels = ContextLabeler.labels(LabelInputs(
            cycle: friday, previousCycle: nil, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(fridayLabels.contains(.weekend))

        // 1970-01-05 是周一
        let monday = cycle(id: "m", startEpoch: 4 * 86400 + 8 * 3600, offset: 0, strain: 8)
        let mondayLabels = ContextLabeler.labels(LabelInputs(
            cycle: monday, previousCycle: nil, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(!mondayLabels.contains(.weekend))
    }

    @Test("标签可以叠加")
    func labelsCompose() {
        let prev = cycle(id: "1", startEpoch: 0, offset: 8 * 3600, strain: 18)
        let friday = cycle(id: "2", startEpoch: 86400 + 8 * 3600, offset: 0, strain: 8)
        let labels = ContextLabeler.labels(LabelInputs(
            cycle: friday, previousCycle: prev, mainSleep: nil,
            strainPercentile90: 16, medianSleepOnsetSecondsOfDay: nil,
            activeTravelDaysRemaining: 0, calendar: utc
        ))
        #expect(labels.isSuperset(of: [.travel, .training, .weekend]))
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter ContextLabelerTests
```

期望：编译失败，`cannot find 'ContextLabeler' in scope`。

- [ ] **Step 3: 写最小实现**

创建 `Sources/VitalsCore/ContextLabel.swift`：

```swift
import Foundation

/// 被动上下文标签。全部由 API 字段判定，不需要用户记录任何东西。
///
/// 规格 5.2。存在的理由：饮酒 1 杯即让夜间 RHR +2.4–2.8 bpm、HRV −3.3–3.8 ms，
/// 与感染早期同量级；不打标签的话，一次周末聚会加一次大强度训练就能凑齐动作触发条件。
public enum ContextLabel: String, Sendable, Codable, CaseIterable {
    /// 时区偏移变化 ≥2 小时。旅行后 RHR/HRV 偏离可持续 4 到 12 天。
    case travel = "TRAVEL"
    /// 前一日 Strain ≥ 个人 90 分位。高强度后副交感恢复需 ≥48 小时。
    case training = "TRAINING"
    /// 入睡晚于 28 日中位数 ≥60 分钟。晚睡 1 小时约 RHR +1.1 bpm。
    case late = "LATE"
    /// 周五、周六夜及公共假日。
    case weekend = "WEEKEND"
    /// 急性层规则 R1 判定的单夜外源扰动（饮酒模式）。
    case exogenous = "EXOGENOUS"
    /// 急性层规则 R3 事后改标的短暂免疫反应（疫苗模式）。
    case transientImmune = "TRANSIENT_IMMUNE"
}

extension ContextLabel {
    /// 该标签是否让当日退出模型的水平更新。规格 5.2。
    public var suppressesLevelUpdate: Bool {
        switch self {
        case .travel, .training, .exogenous, .transientImmune: true
        case .late, .weekend: false
        }
    }

    /// 该标签是否让当日不计入动作引擎的派生触发计数。规格 8.1 禁忌。
    public var pausesActionTriggerCounting: Bool {
        switch self {
        case .travel, .training, .exogenous, .transientImmune: true
        case .late, .weekend: false
        }
    }
}
```

创建 `Sources/VitalsCore/ContextLabeler.swift`：

```swift
import Foundation

/// 打标签所需的全部输入。调用方负责准备统计量，本类型只做判定。
public struct LabelInputs: Sendable {
    public let cycle: CycleRecord
    public let previousCycle: CycleRecord?
    public let mainSleep: SleepRecord?
    /// 个人 Strain 的 90 分位。样本不足时传 nil，此时不打 TRAINING。
    public let strainPercentile90: Double?
    /// 28 日中位入睡时刻，表示为"当地日内秒数"（0 到 86399）。样本不足时 nil。
    public let medianSleepOnsetSecondsOfDay: TimeInterval?
    /// 上一次旅行还剩多少天未消化。由调用方按前一日结果递减后传入。
    public let activeTravelDaysRemaining: Double
    public let calendar: Calendar

    public init(
        cycle: CycleRecord, previousCycle: CycleRecord?, mainSleep: SleepRecord?,
        strainPercentile90: Double?, medianSleepOnsetSecondsOfDay: TimeInterval?,
        activeTravelDaysRemaining: Double, calendar: Calendar
    ) {
        self.cycle = cycle
        self.previousCycle = previousCycle
        self.mainSleep = mainSleep
        self.strainPercentile90 = strainPercentile90
        self.medianSleepOnsetSecondsOfDay = medianSleepOnsetSecondsOfDay
        self.activeTravelDaysRemaining = activeTravelDaysRemaining
        self.calendar = calendar
    }
}

/// 规格 5.2 的标签判定。纯函数，无状态。
public enum ContextLabeler {

    /// 触发 TRAVEL 所需的最小时区偏移变化。夏令时切换是 1 小时，不应触发。
    public static let minimumTravelOffsetChange: TimeInterval = 2 * 3600
    /// 旅行影响的封顶天数。
    public static let maximumTravelDays: Double = 7
    /// 入睡比中位数晚多少才算 LATE。
    public static let lateOnsetThreshold: TimeInterval = 60 * 60

    /// 旅行影响持续多少天。东向每时区 1 天，西向每时区 0.5 天，封顶 7 天。
    ///
    /// 这是经验法则而非实证：文献里旅行后 RHR/HRV 偏离持续时间差异极大
    /// （西向跨 6 时区有报告持续 11 天，东向跨 8 时区未见变化）。规格 16.16。
    public static func travelDurationDays(offsetChangeSeconds: TimeInterval) -> Double {
        let magnitude = abs(offsetChangeSeconds)
        guard magnitude >= minimumTravelOffsetChange else { return 0 }
        let zones = magnitude / 3600
        let daysPerZone = offsetChangeSeconds > 0 ? 1.0 : 0.5
        return min(zones * daysPerZone, maximumTravelDays)
    }

    public static func labels(_ inputs: LabelInputs) -> Set<ContextLabel> {
        var result: Set<ContextLabel> = []

        if isTravelling(inputs) { result.insert(.travel) }
        if isTraining(inputs) { result.insert(.training) }
        if isLate(inputs) { result.insert(.late) }
        if isWeekend(inputs) { result.insert(.weekend) }

        return result
    }

    private static func isTravelling(_ inputs: LabelInputs) -> Bool {
        if inputs.activeTravelDaysRemaining > 0 { return true }
        guard let previous = inputs.previousCycle else { return false }
        let change = inputs.cycle.timezoneOffset - previous.timezoneOffset
        return travelDurationDays(offsetChangeSeconds: change) > 0
    }

    private static func isTraining(_ inputs: LabelInputs) -> Bool {
        guard let threshold = inputs.strainPercentile90,
              let previousStrain = inputs.previousCycle?.strain else { return false }
        return previousStrain >= threshold
    }

    private static func isLate(_ inputs: LabelInputs) -> Bool {
        guard let onset = inputs.mainSleep?.start,
              let median = inputs.medianSleepOnsetSecondsOfDay else { return false }
        let secondsOfDay = TimeInterval(
            inputs.calendar.component(.hour, from: onset) * 3600
                + inputs.calendar.component(.minute, from: onset) * 60
                + inputs.calendar.component(.second, from: onset)
        )
        // 入睡时刻跨午夜，差值要在环上取最短方向再判断是否"更晚"。
        var delta = secondsOfDay - median
        if delta < -43200 { delta += 86400 }
        if delta > 43200 { delta -= 86400 }
        return delta >= lateOnsetThreshold
    }

    private static func isWeekend(_ inputs: LabelInputs) -> Bool {
        // 周期从醒来开始，所以"周五夜"落在周五这个周期里。
        let weekday = inputs.calendar.component(.weekday, from: inputs.cycle.start)
        // Gregorian: 1 = 周日, 6 = 周五, 7 = 周六
        return weekday == 6 || weekday == 7
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter ContextLabelerTests
```

期望：12 个测试全部 PASS。

- [ ] **Step 5: 提交**

```bash
git add Sources/VitalsCore Tests/VitalsCoreTests
git commit -m "feat(core): 被动上下文标签 TRAVEL/TRAINING/LATE/WEEKEND

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

**计划续篇：** Task 5 到 Task 15（WhoopClient token actor、v2 端点、授权流程、Storage 三层 schema、幂等 ingest、HealthKit 来源过滤、anchored RHR、锻炼去重、后台交付、四级触发编排、数据质量、加密导出）在同一文件中续写。

---

## Task 5：WhoopClient 凭据存储与令牌 actor

**Files:**
- Modify: `Package.swift`（加 `WhoopClient` target 与 test target）
- Create: `Sources/WhoopClient/WhoopTokens.swift`
- Create: `Sources/WhoopClient/WhoopCredentialStore.swift`
- Create: `Sources/WhoopClient/KeychainCredentialStore.swift`
- Create: `Sources/WhoopClient/WhoopError.swift`
- Create: `Sources/WhoopClient/WhoopSession.swift`
- Test: `Tests/WhoopClientTests/TokenRefreshTests.swift`

**Interfaces:**
- Consumes: 无（`WhoopClient` 只依赖 Foundation 与 Security）
- Produces:
  - `struct WhoopTokens(accessToken:refreshToken:expiresAt:)`，`Sendable, Codable, Equatable`
  - `protocol WhoopCredentialStore: Sendable` — `clientID() throws -> String`、`clientSecret() throws -> String?`、`tokens() throws -> WhoopTokens?`、`save(_:) throws`、`clearTokens() throws`
  - `struct KeychainCredentialStore: WhoopCredentialStore`，`init(service: String = "com.longroad.app.whoop", accessGroup: String? = nil)` —— 无可变存储属性，Keychain API 本身线程安全，因此 struct 即可；写成 actor 而把协议方法全标 `nonisolated` 得不到任何隔离保护，只多一次分配
  - `enum WhoopError: Error, Sendable, Equatable` — `.needsReauthorization`、`.rateLimited(resetAfter: TimeInterval)`、`.notFound`、`.http(status: Int)`、`.decoding(String)`、`.missingCredentials`、`.keychain(status: Int32)`（Keychain 的 OSStatus 单列一个 case，不要塞进 `.http`）
  - `actor WhoopSession(credentials:transport:now:)` — `validAccessToken() async throws -> String`、`exchangeAuthorizationCode(_:verifier:) async throws`、`markNeedsReauthorization()`、`var needsReauthorization: Bool`
  - `protocol TokenTransport: Sendable` — `postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse)`

- [ ] **Step 1: 写失败的测试**

创建 `Tests/WhoopClientTests/TokenRefreshTests.swift`：

```swift
import Foundation
import Testing
@testable import WhoopClient

/// 记录调用次数的假 transport，用来验证单飞。
private actor RecordingTransport: TokenTransport {
    private(set) var callCount = 0
    private let responder: @Sendable (Int) -> (Data, Int)

    init(responder: @escaping @Sendable (Int) -> (Data, Int)) {
        self.responder = responder
    }

    func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse) {
        callCount += 1
        let call = callCount
        // 让并发调用真的重叠
        try await Task.sleep(for: .milliseconds(20))
        let (data, status) = responder(call)
        guard let response = HTTPURLResponse(
            url: url, statusCode: status, httpVersion: nil, headerFields: nil
        ) else {
            throw WhoopError.http(status: status)
        }
        return (data, response)
    }
}

private final class MemoryCredentialStore: WhoopCredentialStore, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: WhoopTokens?
    private let id: String
    private let secret: String?

    init(id: String = "client-1", secret: String? = "shh", tokens: WhoopTokens?) {
        self.id = id
        self.secret = secret
        self.stored = tokens
    }

    func clientID() throws -> String { id }
    func clientSecret() throws -> String? { secret }
    func tokens() throws -> WhoopTokens? { lock.withLock { stored } }
    func save(_ tokens: WhoopTokens) throws { lock.withLock { stored = tokens } }
    func clearTokens() throws { lock.withLock { stored = nil } }
}

private func tokenPayload(access: String, refresh: String, expiresIn: Int) -> Data {
    Data(#"{"access_token":"\#(access)","refresh_token":"\#(refresh)","expires_in":\#(expiresIn),"token_type":"bearer"}"#.utf8)
}

@Suite("WHOOP 令牌刷新")
struct TokenRefreshTests {

    @Test("未过期的令牌直接返回，不打网络")
    func validTokenSkipsNetwork() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "good", refreshToken: "r1", expiresAt: now.addingTimeInterval(3600)
        ))
        let transport = RecordingTransport { _ in (Data(), 200) }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        #expect(try await session.validAccessToken() == "good")
        #expect(await transport.callCount == 0)
    }

    @Test("剩余不足 10 分钟即主动刷新")
    func refreshesWithinLeadTime() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "stale", refreshToken: "r1", expiresAt: now.addingTimeInterval(300)
        ))
        let transport = RecordingTransport { _ in
            (tokenPayload(access: "fresh", refresh: "r2", expiresIn: 3600), 200)
        }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        #expect(try await session.validAccessToken() == "fresh")
        #expect(await transport.callCount == 1)
        // 轮换后的新 refresh token 必须落盘，否则下次刷新会用已失效的旧值
        #expect(try store.tokens()?.refreshToken == "r2")
    }

    @Test("并发调用只触发一次刷新")
    func concurrentCallsSingleFlight() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "stale", refreshToken: "r1", expiresAt: now.addingTimeInterval(60)
        ))
        let transport = RecordingTransport { _ in
            (tokenPayload(access: "fresh", refresh: "r2", expiresIn: 3600), 200)
        }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        let results = try await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0..<8 { group.addTask { try await session.validAccessToken() } }
            var collected: [String] = []
            for try await value in group { collected.append(value) }
            return collected
        }

        #expect(results == Array(repeating: "fresh", count: 8))
        // WHOOP 的 refresh token 轮换：并发刷新只有第一个成功，其余会拿到已失效的 token
        #expect(await transport.callCount == 1)
    }

    @Test("刷新失败一次即进入需重新授权，不重试")
    func refreshFailureIsTerminal() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: WhoopTokens(
            accessToken: "stale", refreshToken: "r1", expiresAt: now.addingTimeInterval(60)
        ))
        let transport = RecordingTransport { _ in
            (Data(#"{"error":"invalid_grant"}"#.utf8), 401)
        }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await session.validAccessToken()
        }
        #expect(await session.needsReauthorization)
        // 轮换后旧 refresh token 已失效，重试无意义
        #expect(try store.tokens() == nil)

        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await session.validAccessToken()
        }
        #expect(await transport.callCount == 1)
    }

    @Test("没有令牌时要求重新授权")
    func missingTokensNeedsAuth() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: nil)
        let transport = RecordingTransport { _ in (Data(), 200) }
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        await #expect(throws: WhoopError.needsReauthorization) {
            _ = try await session.validAccessToken()
        }
        #expect(await transport.callCount == 0)
    }

    @Test("授权码交换同时带 secret 与 code_verifier")
    func exchangeSendsBothSecretAndVerifier() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(tokens: nil)

        actor FieldCapture: TokenTransport {
            private(set) var fields: [String: String] = [:]
            func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse) {
                self.fields = fields
                guard let response = HTTPURLResponse(
                    url: url, statusCode: 200, httpVersion: nil, headerFields: nil
                ) else { throw WhoopError.http(status: 200) }
                return (tokenPayload(access: "a", refresh: "r", expiresIn: 3600), response)
            }
        }
        let transport = FieldCapture()
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        try await session.exchangeAuthorizationCode("the-code", verifier: "the-verifier")

        let sent = await transport.fields
        #expect(sent["grant_type"] == "authorization_code")
        #expect(sent["code"] == "the-code")
        #expect(sent["code_verifier"] == "the-verifier")
        #expect(sent["client_id"] == "client-1")
        // PKCE 与 secret 并行：WHOOP 文档要求 secret，Hydra 服务器也接受 PKCE 参数
        #expect(sent["client_secret"] == "shh")
        #expect(try store.tokens()?.accessToken == "a")
    }

    @Test("没有 secret 时也能发请求，为将来的纯 PKCE 留路")
    func exchangeWorksWithoutSecret() async throws {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let store = MemoryCredentialStore(secret: nil, tokens: nil)

        actor FieldCapture: TokenTransport {
            private(set) var fields: [String: String] = [:]
            func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse) {
                self.fields = fields
                guard let response = HTTPURLResponse(
                    url: url, statusCode: 200, httpVersion: nil, headerFields: nil
                ) else { throw WhoopError.http(status: 200) }
                return (tokenPayload(access: "a", refresh: "r", expiresIn: 3600), response)
            }
        }
        let transport = FieldCapture()
        let session = WhoopSession(credentials: store, transport: transport, now: { now })

        try await session.exchangeAuthorizationCode("c", verifier: "v")
        let sent = await transport.fields
        #expect(sent["client_secret"] == nil)
        #expect(sent["code_verifier"] == "v")
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter TokenRefreshTests
```

期望：编译失败，`no such module 'WhoopClient'`。

- [ ] **Step 3: 写最小实现**

修改 `Package.swift`，在 `products` 与 `targets` 里加上 `WhoopClient`：

```swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DualVitalsKit",
    // 过渡值。Xcode 27 到位后改回 .iOS(.v27) 并去掉 Task 11 的 #available 门控。
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "VitalsCore", targets: ["VitalsCore"]),
        .library(name: "WhoopClient", targets: ["WhoopClient"]),
    ],
    targets: [
        .target(name: "VitalsCore"),
        .testTarget(name: "VitalsCoreTests", dependencies: ["VitalsCore"]),
        .target(name: "WhoopClient", dependencies: ["VitalsCore"]),
        .testTarget(name: "WhoopClientTests", dependencies: ["WhoopClient"]),
    ]
)
```

创建 `Sources/WhoopClient/WhoopTokens.swift`：

```swift
import Foundation

/// WHOOP OAuth 令牌对。
///
/// 刷新是轮换式的：每次刷新都返回新的 refresh_token，旧的立即失效。
/// 因此新值必须原子落盘，且同一时刻只能有一个刷新在飞。
public struct WhoopTokens: Sendable, Codable, Equatable {
    public let accessToken: String
    public let refreshToken: String
    public let expiresAt: Date

    public init(accessToken: String, refreshToken: String, expiresAt: Date) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
    }

    public func isValid(at now: Date, leadTime: TimeInterval) -> Bool {
        expiresAt.timeIntervalSince(now) > leadTime
    }
}

/// 令牌端点的响应体。
struct TokenResponse: Decodable {
    let accessToken: String
    let refreshToken: String
    let expiresIn: Int

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresIn = "expires_in"
    }

    func tokens(issuedAt: Date) -> WhoopTokens {
        WhoopTokens(
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiresAt: issuedAt.addingTimeInterval(TimeInterval(expiresIn))
        )
    }
}
```

创建 `Sources/WhoopClient/WhoopError.swift`：

```swift
import Foundation

public enum WhoopError: Error, Sendable, Equatable {
    /// 需要用户重新走授权流程。刷新失败后立即进入此状态，不重试。
    case needsReauthorization
    /// 429。`resetAfter` 来自 `X-RateLimit-Reset` 响应头。
    case rateLimited(resetAfter: TimeInterval)
    /// 404。对 `/v2/cycle/{id}/recovery` 意味着该周期尚无 recovery。
    case notFound
    case http(status: Int)
    case decoding(String)
    /// 用户尚未在设置页填入 Client ID。
    case missingCredentials
}
```

创建 `Sources/WhoopClient/WhoopCredentialStore.swift`：

```swift
import Foundation

/// 凭据存取。实现必须是线程安全的。
///
/// `client_secret` 永远不进二进制：用户在设置页粘贴一次，存进 Keychain。
/// 一旦 WHOOP 把该 client 改为公共客户端（`token_endpoint_auth_method = none`），
/// `clientSecret()` 返回 nil 即可，其余代码不变。
public protocol WhoopCredentialStore: Sendable {
    func clientID() throws -> String
    func clientSecret() throws -> String?
    func tokens() throws -> WhoopTokens?
    func save(_ tokens: WhoopTokens) throws
    func clearTokens() throws
}
```

创建 `Sources/WhoopClient/KeychainCredentialStore.swift`：

```swift
import Foundation
import Security
import os

/// Keychain 实现。可访问性为 `AfterFirstUnlockThisDeviceOnly`：
/// 后台唤醒时（首次解锁之后）可读，但不随备份或 iCloud 钥匙串离开这台设备。
public struct KeychainCredentialStore: WhoopCredentialStore {
    private let service: String
    private let accessGroup: String?
    private let logger = Logger(subsystem: "com.longroad.app", category: "keychain")

    private enum Account: String {
        case clientID = "client_id"
        case clientSecret = "client_secret"
        case tokens = "tokens"
    }

    public init(
        service: String = "com.longroad.app.whoop",
        accessGroup: String? = nil
    ) {
        self.service = service
        self.accessGroup = accessGroup
    }

    public func clientID() throws -> String {
        guard let data = read(.clientID), let value = String(data: data, encoding: .utf8) else {
            throw WhoopError.missingCredentials
        }
        return value
    }

    public func clientSecret() throws -> String? {
        read(.clientSecret).flatMap { String(data: $0, encoding: .utf8) }
    }

    public func tokens() throws -> WhoopTokens? {
        guard let data = read(.tokens) else { return nil }
        return try JSONDecoder().decode(WhoopTokens.self, from: data)
    }

    public func save(_ tokens: WhoopTokens) throws {
        try write(.tokens, data: JSONEncoder().encode(tokens))
    }

    public func clearTokens() throws {
        delete(.tokens)
    }

    /// 设置页调用，用户粘贴一次。
    public func storeClientCredentials(id: String, secret: String?) throws {
        try write(.clientID, data: Data(id.utf8))
        if let secret, !secret.isEmpty {
            try write(.clientSecret, data: Data(secret.utf8))
        } else {
            delete(.clientSecret)
        }
    }

    // MARK: - Keychain 原语

    private func baseQuery(_ account: Account) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account.rawValue,
        ]
        if let accessGroup {
            query[kSecAttrAccessGroup as String] = accessGroup
        }
        return query
    }

    private func read(_ account: Account) -> Data? {
        var query = baseQuery(account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess else {
            if status != errSecItemNotFound {
                logger.error("Keychain 读取失败 account=\(account.rawValue, privacy: .public) status=\(status)")
            }
            return nil
        }
        return item as? Data
    }

    private func write(_ account: Account, data: Data) throws {
        let query = baseQuery(account)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else {
            throw WhoopError.http(status: Int(updateStatus))
        }

        var insert = query
        insert.merge(attributes) { current, _ in current }
        let addStatus = SecItemAdd(insert as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw WhoopError.http(status: Int(addStatus))
        }
    }

    private func delete(_ account: Account) {
        SecItemDelete(baseQuery(account) as CFDictionary)
    }
}
```

创建 `Sources/WhoopClient/WhoopSession.swift`：

```swift
import Foundation
import os

/// 令牌端点的网络抽象，便于测试。
public protocol TokenTransport: Sendable {
    func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse)
}

/// 默认实现，走 URLSession。
public struct URLSessionTokenTransport: TokenTransport {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func postForm(url: URL, fields: [String: String]) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var components = URLComponents()
        components.queryItems = fields.map { URLQueryItem(name: $0.key, value: $0.value) }
        request.httpBody = components.percentEncodedQuery.map { Data($0.utf8) }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw WhoopError.http(status: -1)
        }
        return (data, http)
    }
}

/// WHOOP 令牌的唯一持有者。
///
/// 全 app 只能有一个实例，且只在主 app 进程内运行 —— widget extension 永不刷新令牌。
/// 原因：WHOOP 的 refresh token 是轮换式的，两个进程并发刷新会互相踢掉会话。
public actor WhoopSession {
    public static let tokenEndpoint = URL(string: "https://api.prod.whoop.com/oauth/oauth2/token")
    /// 剩余不足这么久就主动刷新。
    public static let refreshLeadTime: TimeInterval = 10 * 60

    private let credentials: any WhoopCredentialStore
    private let transport: any TokenTransport
    private let now: @Sendable () -> Date
    private let logger = Logger(subsystem: "com.longroad.app", category: "whoop-session")

    private var refreshTask: Task<String, any Error>?
    public private(set) var needsReauthorization = false

    public init(
        credentials: any WhoopCredentialStore,
        transport: any TokenTransport = URLSessionTokenTransport(),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.credentials = credentials
        self.transport = transport
        self.now = now
    }

    /// 返回一个当前可用的 access token，必要时刷新。并发调用共享同一次刷新。
    public func validAccessToken() async throws -> String {
        if needsReauthorization { throw WhoopError.needsReauthorization }

        guard let existing = try credentials.tokens() else {
            needsReauthorization = true
            throw WhoopError.needsReauthorization
        }

        if existing.isValid(at: now(), leadTime: Self.refreshLeadTime) {
            return existing.accessToken
        }

        if let inFlight = refreshTask {
            return try await inFlight.value
        }

        let task = Task<String, any Error> { [weak self] in
            guard let self else { throw WhoopError.needsReauthorization }
            return try await self.performRefresh(using: existing.refreshToken)
        }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    /// 授权码换令牌。交换与刷新都带 client_secret，同时附 PKCE 的 code_verifier。
    public func exchangeAuthorizationCode(_ code: String, verifier: String) async throws {
        var fields = [
            "grant_type": "authorization_code",
            "code": code,
            "code_verifier": verifier,
            "client_id": try credentials.clientID(),
            "redirect_uri": WhoopSession.redirectURI,
        ]
        if let secret = try credentials.clientSecret() {
            fields["client_secret"] = secret
        }

        let tokens = try await requestTokens(fields: fields)
        try credentials.save(tokens)
        needsReauthorization = false
    }

    public func markNeedsReauthorization() {
        needsReauthorization = true
        try? credentials.clearTokens()
    }

    public static let redirectURI = "dualvitals://whoop/callback"

    // MARK: - 私有

    private func performRefresh(using refreshToken: String) async throws -> String {
        var fields = [
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": try credentials.clientID(),
            "scope": "offline",
        ]
        if let secret = try credentials.clientSecret() {
            fields["client_secret"] = secret
        }

        do {
            let tokens = try await requestTokens(fields: fields)
            try credentials.save(tokens)
            return tokens.accessToken
        } catch {
            // 轮换意味着旧 refresh token 此刻已失效，重试没有意义。
            logger.error("WHOOP 令牌刷新失败，需重新授权：\(String(describing: error), privacy: .public)")
            needsReauthorization = true
            try? credentials.clearTokens()
            throw WhoopError.needsReauthorization
        }
    }

    private func requestTokens(fields: [String: String]) async throws -> WhoopTokens {
        guard let endpoint = Self.tokenEndpoint else { throw WhoopError.http(status: -1) }
        let issuedAt = now()
        let (data, response) = try await transport.postForm(url: endpoint, fields: fields)
        guard response.statusCode == 200 else {
            throw WhoopError.http(status: response.statusCode)
        }
        do {
            return try JSONDecoder().decode(TokenResponse.self, from: data).tokens(issuedAt: issuedAt)
        } catch {
            throw WhoopError.decoding(String(describing: error))
        }
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter TokenRefreshTests
```

期望：7 个测试全部 PASS。

- [ ] **Step 5: 提交**

```bash
git add Package.swift Sources/WhoopClient Tests/WhoopClientTests
git commit -m "feat(whoop): Keychain 凭据存储与单飞令牌刷新

refresh token 轮换意味着并发刷新会互相踢掉会话，因此
只有主 app 进程的单一 actor 能调令牌端点，失败即终止不重试。

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 6：WhoopClient v2 端点与解码

**Files:**
- Create: `Sources/WhoopClient/WhoopAPI.swift`
- Create: `Sources/WhoopClient/WhoopDTO.swift`
- Create: `Sources/WhoopClient/APITransport.swift`
- Test: `Tests/WhoopClientTests/WhoopAPITests.swift`
- Test: `Tests/WhoopClientTests/Fixtures/WhoopFixtures.swift`

**Interfaces:**
- Consumes: Task 2 的 `CycleRecord` / `SleepRecord` / `RecoveryRecord` / `WorkoutRecord`；Task 5 的 `WhoopSession`、`WhoopError`
- Produces:
  - `protocol APITransport: Sendable` — `get(url: URL, bearer: String) async throws -> (Data, HTTPURLResponse)`
  - `struct WhoopAPI(tokenProvider:transport:)`，方法：
    - `latestCycle() async throws -> CycleRecord?`
    - `recovery(forCycle: CycleID) async throws -> RecoveryRecord?`（404 返回 nil，不抛）
    - `cycles(start: Date, end: Date?) async throws -> [CycleRecord]`
    - `sleeps(start: Date, end: Date?) async throws -> [SleepRecord]`
    - `workouts(start: Date, end: Date?) async throws -> [WorkoutRecord]`
  - `WhoopAPI.baseURL` = `https://api.prod.whoop.com/developer`

**关键解码规则（来自规格 4.2 与 WHOOP OpenAPI，2026-09-12 核实）：**
- `score` 对象只在 `score_state == "SCORED"` 时存在，其余情况整个键缺失。
- `recovery` 的 `user_calibrating` 位于 `score` 对象**内部**，因此校准期的记录仍然是 SCORED 且带完整读数。
- `cycle.end` 缺失表示用户正处于该周期。
- 分页用 `next_token`，`limit` 最大 25。
- 429 响应带 `X-RateLimit-Reset`。

- [ ] **Step 1: 写失败的测试**

创建 `Tests/WhoopClientTests/Fixtures/WhoopFixtures.swift`：

```swift
import Foundation

/// 按 WHOOP OpenAPI 的真实形状构造的响应体。
/// 注意 `score` 只在 SCORED 时出现，`user_calibrating` 在 `score` 内部。
enum WhoopFixtures {

    static let scoredRecovery = Data("""
    {
      "cycle_id": 93845,
      "sleep_id": "ecfc6a15-4661-442f-a9a4-f160dd7afae8",
      "user_id": 10129,
      "created_at": "2026-09-11T14:02:15.203Z",
      "updated_at": "2026-09-11T14:02:15.203Z",
      "score_state": "SCORED",
      "score": {
        "user_calibrating": false,
        "recovery_score": 44,
        "resting_heart_rate": 52,
        "hrv_rmssd_milli": 61.5,
        "spo2_percentage": 96.3,
        "skin_temp_celsius": 33.2
      }
    }
    """.utf8)

    static let calibratingRecovery = Data("""
    {
      "cycle_id": 93846,
      "sleep_id": "aaaaaaaa-4661-442f-a9a4-f160dd7afae8",
      "user_id": 10129,
      "created_at": "2026-09-12T14:02:15.203Z",
      "updated_at": "2026-09-12T14:02:15.203Z",
      "score_state": "SCORED",
      "score": {
        "user_calibrating": true,
        "recovery_score": 60,
        "resting_heart_rate": 54,
        "hrv_rmssd_milli": 58.0,
        "spo2_percentage": 95.1,
        "skin_temp_celsius": 33.4
      }
    }
    """.utf8)

    static let pendingRecovery = Data("""
    {
      "cycle_id": 93847,
      "sleep_id": "bbbbbbbb-4661-442f-a9a4-f160dd7afae8",
      "user_id": 10129,
      "created_at": "2026-09-13T14:02:15.203Z",
      "updated_at": "2026-09-13T14:02:15.203Z",
      "score_state": "PENDING_SCORE"
    }
    """.utf8)

    static let cyclePage = Data("""
    {
      "records": [
        {
          "id": 93845,
          "user_id": 10129,
          "created_at": "2026-09-11T06:01:00.000Z",
          "updated_at": "2026-09-11T14:02:15.203Z",
          "start": "2026-09-11T06:00:00.000Z",
          "end": "2026-09-12T06:30:00.000Z",
          "timezone_offset": "+08:00",
          "score_state": "SCORED",
          "score": {
            "strain": 14.2,
            "kilojoule": 8288.3,
            "average_heart_rate": 68,
            "max_heart_rate": 171
          }
        },
        {
          "id": 93846,
          "user_id": 10129,
          "created_at": "2026-09-12T06:31:00.000Z",
          "updated_at": "2026-09-12T06:31:00.000Z",
          "start": "2026-09-12T06:30:00.000Z",
          "timezone_offset": "-05:00",
          "score_state": "PENDING_SCORE"
        }
      ],
      "next_token": null
    }
    """.utf8)

    static let sleepPage = Data("""
    {
      "records": [
        {
          "id": "ecfc6a15-4661-442f-a9a4-f160dd7afae8",
          "user_id": 10129,
          "created_at": "2026-09-11T14:00:00.000Z",
          "updated_at": "2026-09-11T14:02:15.203Z",
          "start": "2026-09-10T22:10:00.000Z",
          "end": "2026-09-11T06:00:00.000Z",
          "timezone_offset": "+08:00",
          "nap": false,
          "score_state": "SCORED",
          "score": {
            "stage_summary": {
              "total_in_bed_time_milli": 28200000,
              "total_awake_time_milli": 1800000,
              "total_light_sleep_time_milli": 14400000,
              "total_slow_wave_sleep_time_milli": 5400000,
              "total_rem_sleep_time_milli": 6600000,
              "sleep_cycle_count": 5,
              "disturbance_count": 3
            },
            "sleep_needed": {
              "baseline_milli": 27000000,
              "need_from_sleep_debt_milli": 1200000,
              "need_from_recent_strain_milli": 600000,
              "need_from_recent_nap_milli": 0
            },
            "respiratory_rate": 14.2,
            "sleep_performance_percentage": 92,
            "sleep_consistency_percentage": 78,
            "sleep_efficiency_percentage": 93.6
          }
        },
        {
          "id": "11111111-4661-442f-a9a4-f160dd7afae8",
          "user_id": 10129,
          "created_at": "2026-09-11T15:00:00.000Z",
          "updated_at": "2026-09-11T15:00:00.000Z",
          "start": "2026-09-11T13:00:00.000Z",
          "end": "2026-09-11T13:35:00.000Z",
          "timezone_offset": "+08:00",
          "nap": true,
          "score_state": "SCORED",
          "score": {
            "stage_summary": {
              "total_in_bed_time_milli": 2100000,
              "total_awake_time_milli": 300000,
              "total_light_sleep_time_milli": 1500000,
              "total_slow_wave_sleep_time_milli": 300000,
              "total_rem_sleep_time_milli": 0,
              "sleep_cycle_count": 1,
              "disturbance_count": 0
            },
            "respiratory_rate": 13.8,
            "sleep_performance_percentage": 20,
            "sleep_efficiency_percentage": 85.7
          }
        }
      ],
      "next_token": null
    }
    """.utf8)

    static let workoutPage = Data("""
    {
      "records": [
        {
          "id": "cccccccc-4661-442f-a9a4-f160dd7afae8",
          "user_id": 10129,
          "created_at": "2026-09-11T11:00:00.000Z",
          "updated_at": "2026-09-11T11:00:00.000Z",
          "start": "2026-09-11T09:00:00.000Z",
          "end": "2026-09-11T10:00:00.000Z",
          "timezone_offset": "+08:00",
          "sport_name": "running",
          "score_state": "SCORED",
          "score": {
            "strain": 12.4,
            "average_heart_rate": 142,
            "max_heart_rate": 178,
            "kilojoule": 2100.0,
            "zone_durations": {
              "zone_zero_milli": 600000,
              "zone_one_milli": 900000,
              "zone_two_milli": 1200000,
              "zone_three_milli": 600000,
              "zone_four_milli": 240000,
              "zone_five_milli": 60000
            }
          }
        }
      ],
      "next_token": null
    }
    """.utf8)

    /// 两页数据，用来验证分页跟随。
    static let cyclePageOne = Data("""
    {
      "records": [
        {
          "id": 1,
          "user_id": 10129,
          "created_at": "2026-09-01T06:00:00.000Z",
          "updated_at": "2026-09-01T06:00:00.000Z",
          "start": "2026-09-01T06:00:00.000Z",
          "end": "2026-09-02T06:00:00.000Z",
          "timezone_offset": "+00:00",
          "score_state": "SCORED",
          "score": { "strain": 10.0, "kilojoule": 1.0, "average_heart_rate": 60, "max_heart_rate": 150 }
        }
      ],
      "next_token": "PAGE2"
    }
    """.utf8)

    static let cyclePageTwo = Data("""
    {
      "records": [
        {
          "id": 2,
          "user_id": 10129,
          "created_at": "2026-09-02T06:00:00.000Z",
          "updated_at": "2026-09-02T06:00:00.000Z",
          "start": "2026-09-02T06:00:00.000Z",
          "end": "2026-09-03T06:00:00.000Z",
          "timezone_offset": "+00:00",
          "score_state": "SCORED",
          "score": { "strain": 11.0, "kilojoule": 1.0, "average_heart_rate": 61, "max_heart_rate": 151 }
        }
      ],
      "next_token": null
    }
    """.utf8)
}
```

创建 `Tests/WhoopClientTests/WhoopAPITests.swift`：

```swift
import Foundation
import Testing
import VitalsCore
@testable import WhoopClient

private actor StubTransport: APITransport {
    private(set) var requestedURLs: [URL] = []
    private var responses: [(Data, Int, [String: String])]

    init(responses: [(Data, Int, [String: String])]) {
        self.responses = responses
    }

    func get(url: URL, bearer: String) async throws -> (Data, HTTPURLResponse) {
        requestedURLs.append(url)
        guard !responses.isEmpty else { throw WhoopError.http(status: 500) }
        let (data, status, headers) = responses.removeFirst()
        guard let response = HTTPURLResponse(
            url: url, statusCode: status, httpVersion: nil, headerFields: headers
        ) else { throw WhoopError.http(status: status) }
        return (data, response)
    }
}

private struct AlwaysValidSession: AccessTokenProviding {
    func validAccessToken() async throws -> String { "token" }
}

@Suite("WHOOP v2 端点")
struct WhoopAPITests {

    private func api(_ responses: [(Data, Int, [String: String])])
        -> (WhoopAPI, StubTransport) {
        let transport = StubTransport(responses: responses)
        return (WhoopAPI(tokenProvider: AlwaysValidSession(), transport: transport), transport)
    }

    @Test("SCORED 的 recovery 解出全部读数")
    func decodesScoredRecovery() async throws {
        let (api, _) = api([(WhoopFixtures.scoredRecovery, 200, [:])])
        let r = try #require(await api.recovery(forCycle: CycleID("93845")))
        #expect(r.scoreState == .scored)
        #expect(r.userCalibrating == false)
        #expect(r.restingHeartRate == 52)
        #expect(r.hrvRMSSD == 61.5)
        #expect(r.skinTempCelsius == 33.2)
        #expect(r.sleepID == SleepID("ecfc6a15-4661-442f-a9a4-f160dd7afae8"))
    }

    @Test("校准期的 recovery 仍是 SCORED 且带读数")
    func decodesCalibratingRecovery() async throws {
        // user_calibrating 在 score 对象内部，所以校准期不影响 score_state
        let (api, _) = api([(WhoopFixtures.calibratingRecovery, 200, [:])])
        let r = try #require(await api.recovery(forCycle: CycleID("93846")))
        #expect(r.scoreState == .scored)
        #expect(r.userCalibrating == true)
        #expect(r.hrvRMSSD == 58.0)
        #expect(r.isUsableForModelling)
        #expect(!r.isUsableForDetection)
    }

    @Test("PENDING 的 recovery 没有 score 对象")
    func decodesPendingRecovery() async throws {
        let (api, _) = api([(WhoopFixtures.pendingRecovery, 200, [:])])
        let r = try #require(await api.recovery(forCycle: CycleID("93847")))
        #expect(r.scoreState == .pendingScore)
        #expect(r.restingHeartRate == nil)
        #expect(!r.isUsableForModelling)
    }

    @Test("404 表示该周期尚无 recovery，返回 nil 而不抛")
    func notFoundReturnsNil() async throws {
        let (api, _) = api([(Data(), 404, [:])])
        #expect(try await api.recovery(forCycle: CycleID("99999")) == nil)
    }

    @Test("429 抛出带重置时长的限流错误")
    func rateLimitedCarriesReset() async throws {
        let (api, _) = api([(Data(), 429, ["X-RateLimit-Reset": "42"])])
        await #expect(throws: WhoopError.rateLimited(resetAfter: 42)) {
            _ = try await api.recovery(forCycle: CycleID("1"))
        }
    }

    @Test("时区偏移从 +08:00 解成秒")
    func parsesTimezoneOffset() async throws {
        let (api, _) = api([(WhoopFixtures.cyclePage, 200, [:])])
        let cycles = try await api.cycles(start: Date(timeIntervalSince1970: 0), end: nil)
        #expect(cycles[0].timezoneOffset == 8 * 3600)
        #expect(cycles[1].timezoneOffset == -5 * 3600)
    }

    @Test("缺失 end 的周期是开放周期")
    func openCycleHasNoEnd() async throws {
        let (api, _) = api([(WhoopFixtures.cyclePage, 200, [:])])
        let cycles = try await api.cycles(start: Date(timeIntervalSince1970: 0), end: nil)
        #expect(cycles[0].isOpen == false)
        #expect(cycles[1].isOpen == true)
        #expect(cycles[1].strain == nil)
    }

    @Test("TST 是分期总和减去清醒时间，单位秒")
    func sleepStagesConvertToSeconds() async throws {
        let (api, _) = api([(WhoopFixtures.sleepPage, 200, [:])])
        let sleeps = try await api.sleeps(start: Date(timeIntervalSince1970: 0), end: nil)
        let main = try #require(sleeps.first { !$0.isNap })
        // light 14400 + sws 5400 + rem 6600 = 26400 秒
        #expect(main.totalSleepTime == 26400)
        #expect(main.slowWaveTime == 5400)
        #expect(main.remTime == 6600)
        #expect(main.awakeTime == 1800)
        #expect(main.respiratoryRate == 14.2)
    }

    @Test("sleep_needed 是四个分量之和")
    func sleepNeededSumsComponents() async throws {
        let (api, _) = api([(WhoopFixtures.sleepPage, 200, [:])])
        let sleeps = try await api.sleeps(start: Date(timeIntervalSince1970: 0), end: nil)
        let main = try #require(sleeps.first { !$0.isNap })
        // 27000 + 1200 + 600 + 0 = 28800 秒
        #expect(main.sleepNeeded == 28800)
    }

    @Test("nap 被正确标记")
    func napFlagged() async throws {
        let (api, _) = api([(WhoopFixtures.sleepPage, 200, [:])])
        let sleeps = try await api.sleeps(start: Date(timeIntervalSince1970: 0), end: nil)
        #expect(sleeps.filter(\.isNap).count == 1)
        #expect(sleeps.first { $0.isNap }?.sleepNeeded == nil)
    }

    @Test("锻炼区间从 milli 转成秒并按 zone 索引排列")
    func workoutZones() async throws {
        let (api, _) = api([(WhoopFixtures.workoutPage, 200, [:])])
        let workouts = try await api.workouts(start: Date(timeIntervalSince1970: 0), end: nil)
        let w = try #require(workouts.first)
        #expect(w.zoneDurations == [600, 900, 1200, 600, 240, 60])
        #expect(w.source == .whoop)
        #expect(w.strain == 12.4)
    }

    @Test("分页自动跟随 next_token")
    func followsPagination() async throws {
        let (api, transport) = api([
            (WhoopFixtures.cyclePageOne, 200, [:]),
            (WhoopFixtures.cyclePageTwo, 200, [:]),
        ])
        let cycles = try await api.cycles(start: Date(timeIntervalSince1970: 0), end: nil)
        #expect(cycles.count == 2)
        let urls = await transport.requestedURLs
        #expect(urls.count == 2)
        #expect(urls[1].absoluteString.contains("nextToken=PAGE2"))
    }

    @Test("请求带 limit=25 与 ISO8601 的 start")
    func requestQueryShape() async throws {
        let (api, transport) = api([(WhoopFixtures.cyclePage, 200, [:])])
        _ = try await api.cycles(start: Date(timeIntervalSince1970: 1_757_000_000), end: nil)
        let url = try #require(await transport.requestedURLs.first)
        #expect(url.absoluteString.hasPrefix("https://api.prod.whoop.com/developer/v2/cycle"))
        #expect(url.absoluteString.contains("limit=25"))
        #expect(url.absoluteString.contains("start="))
    }

    @Test("最新周期取 limit=1 的第一条")
    func latestCycleUsesLimitOne() async throws {
        let (api, transport) = api([(WhoopFixtures.cyclePage, 200, [:])])
        let cycle = try await api.latestCycle()
        #expect(cycle?.cycleID == CycleID("93845"))
        let url = try #require(await transport.requestedURLs.first)
        #expect(url.absoluteString.contains("limit=1"))
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter WhoopAPITests
```

期望：编译失败，`cannot find 'WhoopAPI' in scope`。

- [ ] **Step 3: 写最小实现**

创建 `Sources/WhoopClient/APITransport.swift`：

```swift
import Foundation

/// 数据端点的网络抽象。
public protocol APITransport: Sendable {
    func get(url: URL, bearer: String) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionAPITransport: APITransport {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func get(url: URL, bearer: String) async throws -> (Data, HTTPURLResponse) {
        var request = URLRequest(url: url)
        request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw WhoopError.http(status: -1)
        }
        return (data, http)
    }
}

/// 令牌提供方。`WhoopSession` 满足它；测试可以传一个常量实现。
public protocol AccessTokenProviding: Sendable {
    func validAccessToken() async throws -> String
}

extension WhoopSession: AccessTokenProviding {}
```

创建 `Sources/WhoopClient/WhoopDTO.swift`：

```swift
import Foundation
import VitalsCore

/// 一页结果。WHOOP 的分页游标叫 next_token，缺失或 null 表示到底。
struct Page<Record: Decodable>: Decodable {
    let records: [Record]
    let nextToken: String?

    enum CodingKeys: String, CodingKey {
        case records
        case nextToken = "next_token"
    }
}

/// 把 "+08:00" / "-05:00" / "Z" 解析成相对 UTC 的秒数。
enum TimezoneOffsetParser {
    static func seconds(from raw: String?) -> TimeInterval {
        guard let raw, raw != "Z" else { return 0 }
        // 只在确实有符号位时才丢弃首字符。无条件 dropFirst 会把无符号形式
        // （"10:00"）的首位数字当成符号吞掉，静默解成 0 秒 —— 时区偏移错成 0
        // 会连锁破坏旅行标签与日边界，且不报错。
        let sign: TimeInterval = raw.hasPrefix("-") ? -1 : 1
        let digits = (raw.hasPrefix("+") || raw.hasPrefix("-")) ? raw.dropFirst() : raw[...]
        let parts = digits.split(separator: ":")
        guard let hours = Double(parts.first ?? "0") else { return 0 }
        let minutes = parts.count > 1 ? (Double(parts[1]) ?? 0) : 0
        return sign * (hours * 3600 + minutes * 60)
    }
}

// MARK: - Recovery

struct RecoveryDTO: Decodable {
    let cycleID: Int
    let sleepID: String
    let updatedAt: Date
    let scoreState: String
    let score: Score?

    struct Score: Decodable {
        let userCalibrating: Bool
        let restingHeartRate: Double?
        let hrvRMSSDMilli: Double?
        let spo2Percentage: Double?
        let skinTempCelsius: Double?

        enum CodingKeys: String, CodingKey {
            case userCalibrating = "user_calibrating"
            case restingHeartRate = "resting_heart_rate"
            case hrvRMSSDMilli = "hrv_rmssd_milli"
            case spo2Percentage = "spo2_percentage"
            case skinTempCelsius = "skin_temp_celsius"
        }
    }

    enum CodingKeys: String, CodingKey {
        case cycleID = "cycle_id"
        case sleepID = "sleep_id"
        case updatedAt = "updated_at"
        case scoreState = "score_state"
        case score
    }

    func toRecord() -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID(String(cycleID)),
            sleepID: SleepID(sleepID),
            scoreState: ScoreState(rawValue: scoreState) ?? .unscorable,
            userCalibrating: score?.userCalibrating ?? false,
            restingHeartRate: score?.restingHeartRate,
            hrvRMSSD: score?.hrvRMSSDMilli,
            spo2Percentage: score?.spo2Percentage,
            skinTempCelsius: score?.skinTempCelsius,
            updatedAt: updatedAt
        )
    }
}

// MARK: - Cycle

struct CycleDTO: Decodable {
    let id: Int
    let start: Date
    let end: Date?
    let timezoneOffset: String?
    let updatedAt: Date
    let scoreState: String
    let score: Score?

    struct Score: Decodable {
        let strain: Double?
    }

    enum CodingKeys: String, CodingKey {
        case id, start, end, score
        case timezoneOffset = "timezone_offset"
        case updatedAt = "updated_at"
        case scoreState = "score_state"
    }

    func toRecord() -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(String(id)),
            start: start,
            end: end,
            timezoneOffset: TimezoneOffsetParser.seconds(from: timezoneOffset),
            strain: score?.strain,
            scoreState: ScoreState(rawValue: scoreState) ?? .unscorable,
            updatedAt: updatedAt
        )
    }
}

// MARK: - Sleep

struct SleepDTO: Decodable {
    let id: String
    let start: Date
    let end: Date
    let timezoneOffset: String?
    let nap: Bool
    let updatedAt: Date
    let scoreState: String
    let score: Score?

    struct Score: Decodable {
        let stageSummary: StageSummary?
        let sleepNeeded: SleepNeeded?
        let respiratoryRate: Double?

        enum CodingKeys: String, CodingKey {
            case stageSummary = "stage_summary"
            case sleepNeeded = "sleep_needed"
            case respiratoryRate = "respiratory_rate"
        }
    }

    struct StageSummary: Decodable {
        let totalAwakeTimeMilli: Int?
        let totalLightSleepTimeMilli: Int?
        let totalSlowWaveSleepTimeMilli: Int?
        let totalRemSleepTimeMilli: Int?

        enum CodingKeys: String, CodingKey {
            case totalAwakeTimeMilli = "total_awake_time_milli"
            case totalLightSleepTimeMilli = "total_light_sleep_time_milli"
            case totalSlowWaveSleepTimeMilli = "total_slow_wave_sleep_time_milli"
            case totalRemSleepTimeMilli = "total_rem_sleep_time_milli"
        }

        /// 总睡眠时长 = 浅睡 + 慢波 + REM，不含清醒。
        var totalSleepSeconds: TimeInterval? {
            guard let light = totalLightSleepTimeMilli,
                  let sws = totalSlowWaveSleepTimeMilli,
                  let rem = totalRemSleepTimeMilli else { return nil }
            return TimeInterval(light + sws + rem) / 1000
        }
    }

    struct SleepNeeded: Decodable {
        let baselineMilli: Int?
        let needFromSleepDebtMilli: Int?
        let needFromRecentStrainMilli: Int?
        let needFromRecentNapMilli: Int?

        enum CodingKeys: String, CodingKey {
            case baselineMilli = "baseline_milli"
            case needFromSleepDebtMilli = "need_from_sleep_debt_milli"
            case needFromRecentStrainMilli = "need_from_recent_strain_milli"
            case needFromRecentNapMilli = "need_from_recent_nap_milli"
        }

        var totalSeconds: TimeInterval? {
            guard let baseline = baselineMilli else { return nil }
            let total = baseline
                + (needFromSleepDebtMilli ?? 0)
                + (needFromRecentStrainMilli ?? 0)
                + (needFromRecentNapMilli ?? 0)
            return TimeInterval(total) / 1000
        }
    }

    enum CodingKeys: String, CodingKey {
        case id, start, end, nap, score
        case timezoneOffset = "timezone_offset"
        case updatedAt = "updated_at"
        case scoreState = "score_state"
    }

    func toRecord() -> SleepRecord {
        let summary = score?.stageSummary
        return SleepRecord(
            sleepID: SleepID(id),
            start: start,
            end: end,
            timezoneOffset: TimezoneOffsetParser.seconds(from: timezoneOffset),
            isNap: nap,
            scoreState: ScoreState(rawValue: scoreState) ?? .unscorable,
            totalSleepTime: summary?.totalSleepSeconds,
            remTime: summary?.totalRemSleepTimeMilli.map { TimeInterval($0) / 1000 },
            slowWaveTime: summary?.totalSlowWaveSleepTimeMilli.map { TimeInterval($0) / 1000 },
            awakeTime: summary?.totalAwakeTimeMilli.map { TimeInterval($0) / 1000 },
            respiratoryRate: score?.respiratoryRate,
            sleepNeeded: score?.sleepNeeded?.totalSeconds,
            updatedAt: updatedAt
        )
    }
}

// MARK: - Workout

struct WorkoutDTO: Decodable {
    let id: String
    let start: Date
    let end: Date
    let sportName: String?
    let scoreState: String
    let score: Score?

    struct Score: Decodable {
        let strain: Double?
        let zoneDurations: ZoneDurations?

        enum CodingKeys: String, CodingKey {
            case strain
            case zoneDurations = "zone_durations"
        }
    }

    struct ZoneDurations: Decodable {
        let zoneZeroMilli: Int?
        let zoneOneMilli: Int?
        let zoneTwoMilli: Int?
        let zoneThreeMilli: Int?
        let zoneFourMilli: Int?
        let zoneFiveMilli: Int?

        enum CodingKeys: String, CodingKey {
            case zoneZeroMilli = "zone_zero_milli"
            case zoneOneMilli = "zone_one_milli"
            case zoneTwoMilli = "zone_two_milli"
            case zoneThreeMilli = "zone_three_milli"
            case zoneFourMilli = "zone_four_milli"
            case zoneFiveMilli = "zone_five_milli"
        }

        var seconds: [TimeInterval] {
            [zoneZeroMilli, zoneOneMilli, zoneTwoMilli,
             zoneThreeMilli, zoneFourMilli, zoneFiveMilli]
                .map { TimeInterval($0 ?? 0) / 1000 }
        }
    }

    enum CodingKeys: String, CodingKey {
        case id, start, end, score
        case sportName = "sport_name"
        case scoreState = "score_state"
    }

    func toRecord() -> WorkoutRecord {
        WorkoutRecord(
            workoutID: WorkoutID("whoop:\(id)"),
            start: start,
            end: end,
            sport: sportName,
            strain: score?.strain,
            zoneDurations: score?.zoneDurations?.seconds ?? [],
            source: .whoop
        )
    }
}
```

创建 `Sources/WhoopClient/WhoopAPI.swift`：

```swift
import Foundation
import os
import VitalsCore

/// WHOOP API v2 的只读客户端。
///
/// 速率限制 100 次/分、10,000 次/天；本 app 每日预算 ≤12 次，首次回填 90 天约 16 次。
/// 来源：https://developer.whoop.com/docs/developing/rate-limiting
public struct WhoopAPI: Sendable {
    public static let baseURL = URL(string: "https://api.prod.whoop.com/developer")
    /// WHOOP 分页每页上限。
    public static let maxPageSize = 25
    /// 防止分页失控的硬上限（90 天回填约需 4 页/资源）。
    public static let maxPages = 40

    private let tokenProvider: any AccessTokenProviding
    private let transport: any APITransport
    private let logger = Logger(subsystem: "com.longroad.app", category: "whoop-api")

    public init(tokenProvider: any AccessTokenProviding, transport: any APITransport = URLSessionAPITransport()) {
        self.tokenProvider = tokenProvider
        self.transport = transport
    }

    // MARK: - 公开端点

    /// 最新的一个周期。取今日 recovery 的官方路径的第一步。
    public func latestCycle() async throws -> CycleRecord? {
        let page: Page<CycleDTO> = try await fetchPage(
            path: "/v2/cycle", queryItems: [URLQueryItem(name: "limit", value: "1")]
        )
        return page.records.first?.toRecord()
    }

    /// 某周期的 recovery。该周期尚无 recovery 时返回 nil（WHOOP 返回 404）。
    public func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? {
        do {
            let dto: RecoveryDTO = try await fetchOne(path: "/v2/cycle/\(cycleID.rawValue)/recovery")
            return dto.toRecord()
        } catch WhoopError.notFound {
            return nil
        }
    }

    public func cycles(start: Date, end: Date?) async throws -> [CycleRecord] {
        try await fetchAll(path: "/v2/cycle", start: start, end: end) { (dto: CycleDTO) in
            dto.toRecord()
        }
    }

    public func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] {
        try await fetchAll(path: "/v2/activity/sleep", start: start, end: end) { (dto: SleepDTO) in
            dto.toRecord()
        }
    }

    public func workouts(start: Date, end: Date?) async throws -> [WorkoutRecord] {
        try await fetchAll(path: "/v2/activity/workout", start: start, end: end) { (dto: WorkoutDTO) in
            dto.toRecord()
        }
    }

    // MARK: - 私有

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601WithFractionalSeconds
        return decoder
    }()

    /// 每次调用新建实例：`ISO8601DateFormatter` 不是 `Sendable`，
    /// 在 Swift 6 严格并发下不能做共享的 static 存储。每次请求只调用一两次，代价可忽略。
    private static func timestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    private func fetchAll<DTO: Decodable, Record: Sendable>(
        path: String, start: Date, end: Date?,
        transform: @Sendable (DTO) -> Record
    ) async throws -> [Record] {
        var items = [
            URLQueryItem(name: "limit", value: String(Self.maxPageSize)),
            URLQueryItem(name: "start", value: Self.timestamp(start)),
        ]
        if let end {
            items.append(URLQueryItem(name: "end", value: Self.timestamp(end)))
        }

        var results: [Record] = []
        var nextToken: String?
        var pageCount = 0

        repeat {
            var pageItems = items
            if let nextToken {
                pageItems.append(URLQueryItem(name: "nextToken", value: nextToken))
            }
            let page: Page<DTO> = try await fetchPage(path: path, queryItems: pageItems)
            results.append(contentsOf: page.records.map(transform))
            nextToken = page.nextToken
            pageCount += 1
            if pageCount >= Self.maxPages {
                logger.error("分页超过 \(Self.maxPages) 页，提前停止 path=\(path, privacy: .public)")
                break
            }
        } while nextToken != nil

        return results
    }

    private func fetchPage<DTO: Decodable>(
        path: String, queryItems: [URLQueryItem]
    ) async throws -> Page<DTO> {
        try await fetchDecoded(path: path, queryItems: queryItems)
    }

    private func fetchOne<DTO: Decodable>(path: String) async throws -> DTO {
        try await fetchDecoded(path: path, queryItems: [])
    }

    private func fetchDecoded<T: Decodable>(
        path: String, queryItems: [URLQueryItem]
    ) async throws -> T {
        guard let base = Self.baseURL,
              var components = URLComponents(
                url: base.appending(path: path), resolvingAgainstBaseURL: false
              ) else {
            throw WhoopError.http(status: -1)
        }
        if !queryItems.isEmpty { components.queryItems = queryItems }
        guard let url = components.url else { throw WhoopError.http(status: -1) }

        let token = try await tokenProvider.validAccessToken()
        let (data, response) = try await transport.get(url: url, bearer: token)

        switch response.statusCode {
        case 200:
            break
        case 404:
            throw WhoopError.notFound
        case 401:
            throw WhoopError.needsReauthorization
        case 429:
            let reset = response.value(forHTTPHeaderField: "X-RateLimit-Reset")
                .flatMap(TimeInterval.init) ?? 60
            throw WhoopError.rateLimited(resetAfter: reset)
        default:
            throw WhoopError.http(status: response.statusCode)
        }

        do {
            return try Self.decoder.decode(T.self, from: data)
        } catch {
            throw WhoopError.decoding(String(describing: error))
        }
    }
}

extension JSONDecoder.DateDecodingStrategy {
    /// WHOOP 的时间戳带毫秒，标准 .iso8601 解不了。
    static var iso8601WithFractionalSeconds: Self {
        .custom { decoder in
            let raw = try decoder.singleValueContainer().decode(String.self)
            let withFraction = ISO8601DateFormatter()
            withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = withFraction.date(from: raw) { return date }
            let plain = ISO8601DateFormatter()
            plain.formatOptions = [.withInternetDateTime]
            if let date = plain.date(from: raw) { return date }
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "无法解析时间戳 \(raw)")
            )
        }
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter WhoopAPITests
```

期望：14 个测试全部 PASS。

- [ ] **Step 5: 提交**

```bash
git add Sources/WhoopClient Tests/WhoopClientTests
git commit -m "feat(whoop): v2 端点、分页、429 与三种 score_state 的解码

score 对象只在 SCORED 时存在，user_calibrating 在 score 内部，
因此校准期的记录仍带完整读数 —— 按规格 5.7 降权而非丢弃。

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 7：WhoopClient 授权流程（PKCE + 回调解析）

**Files:**
- Create: `Sources/WhoopClient/PKCE.swift`
- Create: `Sources/WhoopClient/AuthorizationRequest.swift`
- Create: `Sources/WhoopClient/WebAuthenticator.swift`
- Test: `Tests/WhoopClientTests/AuthorizationTests.swift`

**Interfaces:**
- Consumes: Task 5 的 `WhoopSession`、`WhoopError`、`WhoopCredentialStore`
- Produces:
  - `struct PKCE(verifier:challenge:)`，静态方法 `PKCE.generate() -> PKCE`，`challenge` 为 verifier 的 SHA256 再 base64url 无填充
  - `struct AuthorizationRequest(clientID:scopes:redirectURI:state:pkce:)`，属性 `url: URL?`
  - `enum AuthorizationCallback`，静态方法 `parse(_ url: URL, expectedState: String) throws -> String`（返回 code）
  - `AuthorizationRequest.defaultScopes: [String]`
  - `@MainActor final class WebAuthenticator`，方法 `authorize(credentials:session:anchor:) async throws`

**关键约束：** WHOOP 要求 `state` 恰好 8 个字符（文档硬性要求）。回调 scheme 为 `dualvitals`。

- [ ] **Step 1: 写失败的测试**

创建 `Tests/WhoopClientTests/AuthorizationTests.swift`：

```swift
import Foundation
import Testing
@testable import WhoopClient

@Suite("WHOOP 授权流程")
struct AuthorizationTests {

    @Test("PKCE verifier 长度落在 RFC 7636 的 43 到 128 之间")
    func verifierLength() {
        let pkce = PKCE.generate()
        #expect(pkce.verifier.count >= 43)
        #expect(pkce.verifier.count <= 128)
    }

    @Test("PKCE verifier 只含 unreserved 字符")
    func verifierAlphabet() {
        let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        let pkce = PKCE.generate()
        #expect(pkce.verifier.allSatisfy { allowed.contains($0) })
    }

    @Test("每次生成的 verifier 不同")
    func verifierIsRandom() {
        #expect(PKCE.generate().verifier != PKCE.generate().verifier)
    }

    @Test("challenge 是 verifier 的 SHA256 base64url 无填充")
    func challengeIsKnownVector() {
        // RFC 7636 附录 B 的官方测试向量
        let pkce = PKCE(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")
        #expect(pkce.challenge == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    @Test("challenge 不含 base64 的填充或非 URL 安全字符")
    func challengeIsURLSafe() {
        let pkce = PKCE.generate()
        #expect(!pkce.challenge.contains("="))
        #expect(!pkce.challenge.contains("+"))
        #expect(!pkce.challenge.contains("/"))
    }

    @Test("state 恰好 8 字符，WHOOP 文档的硬性要求")
    func stateLength() {
        let request = AuthorizationRequest(
            clientID: "abc", scopes: AuthorizationRequest.defaultScopes,
            redirectURI: "dualvitals://whoop/callback",
            state: AuthorizationRequest.generateState(), pkce: PKCE.generate()
        )
        #expect(request.state.count == 8)
    }

    @Test("授权 URL 带齐 PKCE、state、scope 与回调")
    func authorizationURLShape() throws {
        let pkce = PKCE(verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")
        let request = AuthorizationRequest(
            clientID: "client-1", scopes: ["read:recovery", "offline"],
            redirectURI: "dualvitals://whoop/callback", state: "abcd1234", pkce: pkce
        )
        let url = try #require(request.url)
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let items = Dictionary(
            uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value) }
        )

        #expect(components.host == "api.prod.whoop.com")
        #expect(components.path == "/oauth/oauth2/auth")
        #expect(items["response_type"] == "code")
        #expect(items["client_id"] == "client-1")
        #expect(items["redirect_uri"] == "dualvitals://whoop/callback")
        #expect(items["state"] == "abcd1234")
        #expect(items["code_challenge"] == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
        #expect(items["code_challenge_method"] == "S256")
        // scope 用空格分隔
        #expect(items["scope"] == "read:recovery offline")
    }

    @Test("默认 scope 覆盖规格要求的六项加 offline")
    func defaultScopes() {
        #expect(Set(AuthorizationRequest.defaultScopes) == Set([
            "read:recovery", "read:cycles", "read:sleep",
            "read:workout", "read:profile", "read:body_measurement", "offline",
        ]))
    }

    @Test("回调解析出授权码")
    func parsesCode() throws {
        // swiftlint:disable:next force_unwrapping — 测试内的字面量 URL
        let url = try #require(URL(string: "dualvitals://whoop/callback?code=THE_CODE&state=abcd1234"))
        let code = try AuthorizationCallback.parse(url, expectedState: "abcd1234")
        #expect(code == "THE_CODE")
    }

    @Test("state 不匹配即拒绝，防 CSRF")
    func rejectsStateMismatch() throws {
        let url = try #require(URL(string: "dualvitals://whoop/callback?code=X&state=WRONG"))
        #expect(throws: WhoopError.needsReauthorization) {
            _ = try AuthorizationCallback.parse(url, expectedState: "abcd1234")
        }
    }

    @Test("回调里带 error 时抛出")
    func rejectsErrorCallback() throws {
        let url = try #require(URL(string: "dualvitals://whoop/callback?error=access_denied&state=abcd1234"))
        #expect(throws: WhoopError.needsReauthorization) {
            _ = try AuthorizationCallback.parse(url, expectedState: "abcd1234")
        }
    }

    @Test("没有 code 时抛出")
    func rejectsMissingCode() throws {
        let url = try #require(URL(string: "dualvitals://whoop/callback?state=abcd1234"))
        #expect(throws: WhoopError.needsReauthorization) {
            _ = try AuthorizationCallback.parse(url, expectedState: "abcd1234")
        }
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter AuthorizationTests
```

期望：编译失败，`cannot find 'PKCE' in scope`。

- [ ] **Step 3: 写最小实现**

创建 `Sources/WhoopClient/PKCE.swift`：

```swift
import CryptoKit
import Foundation

/// RFC 7636 的 code verifier 与 challenge。
///
/// WHOOP 文档没有提到 PKCE，但它的 OAuth 服务是 ORY Hydra，
/// discovery 文档里 `token_endpoint_auth_methods_supported` 含 `none`，
/// 服务器层支持公共客户端。我们始终带上 PKCE 参数（无害），
/// 一旦 WHOOP 把该 client 改成公共客户端就能直接去掉 secret。
public struct PKCE: Sendable, Equatable {
    public let verifier: String
    public let challenge: String

    public init(verifier: String) {
        self.verifier = verifier
        let digest = SHA256.hash(data: Data(verifier.utf8))
        self.challenge = Data(digest).base64URLEncodedString()
    }

    public static func generate() -> PKCE {
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        if status != errSecSuccess {
            // 极罕见。退回到 SystemRandomNumberGenerator，它同样是密码学安全的。
            var generator = SystemRandomNumberGenerator()
            bytes = (0..<32).map { _ in UInt8.random(in: 0...255, using: &generator) }
        }
        return PKCE(verifier: Data(bytes).base64URLEncodedString())
    }
}

extension Data {
    /// base64url，去掉填充。
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
```

创建 `Sources/WhoopClient/AuthorizationRequest.swift`：

```swift
import Foundation

/// 构造 WHOOP 的授权 URL。
public struct AuthorizationRequest: Sendable {
    /// 规格 11.3 的 scope 清单。`offline` 是拿到 refresh token 的前提。
    public static let defaultScopes = [
        "read:recovery", "read:cycles", "read:sleep",
        "read:workout", "read:profile", "read:body_measurement", "offline",
    ]

    /// WHOOP 文档要求 state 恰好 8 个字符。
    public static let stateLength = 8

    public let clientID: String
    public let scopes: [String]
    public let redirectURI: String
    public let state: String
    public let pkce: PKCE

    public init(clientID: String, scopes: [String], redirectURI: String, state: String, pkce: PKCE) {
        self.clientID = clientID
        self.scopes = scopes
        self.redirectURI = redirectURI
        self.state = state
        self.pkce = pkce
    }

    public static func generateState() -> String {
        let alphabet = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        var generator = SystemRandomNumberGenerator()
        return String((0..<stateLength).map { _ in
            alphabet[Int.random(in: 0..<alphabet.count, using: &generator)]
        })
    }

    public var url: URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.prod.whoop.com"
        components.path = "/oauth/oauth2/auth"
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "scope", value: scopes.joined(separator: " ")),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: pkce.challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]
        return components.url
    }
}

/// 解析回调 URL。
public enum AuthorizationCallback {
    public static func parse(_ url: URL, expectedState: String) throws -> String {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let items = components.queryItems else {
            throw WhoopError.needsReauthorization
        }
        let values = Dictionary(
            items.map { ($0.name, $0.value) }, uniquingKeysWith: { first, _ in first }
        )

        if values["error"] != nil { throw WhoopError.needsReauthorization }
        guard values["state"] ?? nil == expectedState else { throw WhoopError.needsReauthorization }
        guard let code = values["code"] ?? nil, !code.isEmpty else {
            throw WhoopError.needsReauthorization
        }
        return code
    }
}
```

创建 `Sources/WhoopClient/WebAuthenticator.swift`：

```swift
#if canImport(AuthenticationServices)
import AuthenticationServices
import Foundation
import os

/// 用系统浏览器完成一次 WHOOP 授权。
///
/// `prefersEphemeralWebBrowserSession` 为 true：不共享 Safari 的 cookie，
/// 每次授权都要求用户显式登录，避免误用别人的会话。
@MainActor
public final class WebAuthenticator: NSObject {
    private let logger = Logger(subsystem: "com.longroad.app", category: "whoop-auth")
    private var anchorProvider: (@MainActor @Sendable () -> ASPresentationAnchor)?

    public override init() { super.init() }

    /// 走完授权并把令牌存进 Keychain。
    public func authorize(
        credentials: any WhoopCredentialStore,
        session: WhoopSession,
        anchor: @escaping @MainActor @Sendable () -> ASPresentationAnchor
    ) async throws {
        anchorProvider = anchor

        let pkce = PKCE.generate()
        let request = AuthorizationRequest(
            clientID: try credentials.clientID(),
            scopes: AuthorizationRequest.defaultScopes,
            redirectURI: WhoopSession.redirectURI,
            state: AuthorizationRequest.generateState(),
            pkce: pkce
        )
        guard let url = request.url else { throw WhoopError.needsReauthorization }

        let callbackURL: URL = try await withCheckedThrowingContinuation { continuation in
            let authSession = ASWebAuthenticationSession(
                url: url,
                callback: .customScheme("dualvitals")
            ) { url, error in
                if let url {
                    continuation.resume(returning: url)
                } else {
                    self.logger.error("授权会话失败：\(String(describing: error), privacy: .public)")
                    continuation.resume(throwing: WhoopError.needsReauthorization)
                }
            }
            authSession.presentationContextProvider = self
            authSession.prefersEphemeralWebBrowserSession = true
            if !authSession.start() {
                continuation.resume(throwing: WhoopError.needsReauthorization)
            }
        }

        let code = try AuthorizationCallback.parse(callbackURL, expectedState: request.state)
        try await session.exchangeAuthorizationCode(code, verifier: pkce.verifier)
        logger.info("WHOOP 授权完成")
    }
}

extension WebAuthenticator: ASWebAuthenticationPresentationContextProviding {
    public func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            anchorProvider?() ?? ASPresentationAnchor()
        }
    }
}
#endif
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter AuthorizationTests
```

期望：12 个测试全部 PASS。特别确认 RFC 7636 官方测试向量那条通过 —— 它证明 SHA256 与 base64url 都算对了。

- [ ] **Step 5: 提交**

```bash
git add Sources/WhoopClient Tests/WhoopClientTests
git commit -m "feat(whoop): PKCE 生成、授权 URL 与回调解析

state 固定 8 字符（WHOOP 文档硬性要求），challenge 用 RFC 7636
官方测试向量验证。PKCE 参数始终带上，为将来去掉 secret 留路。

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 8：Storage 三层 SwiftData schema

**Files:**
- Modify: `Package.swift`（加 `Storage` target）
- Create: `Sources/Storage/RawObservation.swift`
- Create: `Sources/Storage/EngineState.swift`
- Create: `Sources/Storage/EventLogEntry.swift`
- Create: `Sources/Storage/DailySettlement.swift`
- Create: `Sources/Storage/JournalTag.swift`
- Create: `Sources/Storage/VitalsSchema.swift`
- Test: `Tests/StorageTests/SchemaTests.swift`

**Interfaces:**
- Consumes: Task 2 的值类型、Task 4 的 `ContextLabel`
- Produces：五个 `@Model` 类与一个 schema 工厂
  - `@Model final class RawObservation` — 字段 `kind: String`、`externalID: String`、`payload: Data`、`observedAt: Date`、`fetchedAt: Date`、`sourceUpdatedAt: Date`
  - `@Model final class EngineStateRecord` — `featureKey: String`、`engineVersion: String`、`mean: [Double]`、`covariance: [Double]`、`degreesOfFreedom: Double`、`scale: Double`、`updatedAt: Date`
  - `@Model final class EventLogEntry` — 追加写不可变，`recordedAt`、`cycleID`、`kind`、`detail: Data`
  - `@Model final class DailySettlement` — widget 唯一读取的表
  - `@Model final class JournalTag` — WHOOP 导出的事后标签
  - `enum VitalsSchema` — `static var schema: Schema`、`static func configuration(inMemory:) -> ModelConfiguration`、`static func container(inMemory:) throws -> ModelContainer`、`static let appGroupIdentifier`、`static let engineVersion`
  - `enum DataQuality: String` — `.complete` / `.partial` / `.unavailable`
  - `enum ObservationKind: String` — `.cycle` / `.sleep` / `.recovery` / `.workout` / `.healthDaily`

**硬约束（来自 CLAUDE.md）：** 每个 `@Model` 属性必须有默认值或为 optional；所有 relationship 为 optional；**禁止 `@Attribute(.unique)`**。幂等靠 Task 9 的先查后写。

- [ ] **Step 1: 写失败的测试**

创建 `Tests/StorageTests/SchemaTests.swift`：

```swift
import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

@Suite("SwiftData schema")
struct SchemaTests {

    @Test("内存容器可以建起来")
    func inMemoryContainer() throws {
        let container = try VitalsSchema.container(inMemory: true)
        #expect(container.schema.entities.count == 5)
    }

    @Test("原始观测可以写入并读回")
    func rawObservationRoundTrip() throws {
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)

        let observation = RawObservation(
            kind: ObservationKind.recovery.rawValue,
            externalID: "93845",
            payload: Data(#"{"a":1}"#.utf8),
            observedAt: Date(timeIntervalSince1970: 1000),
            fetchedAt: Date(timeIntervalSince1970: 2000),
            sourceUpdatedAt: Date(timeIntervalSince1970: 1500)
        )
        context.insert(observation)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<RawObservation>())
        #expect(fetched.count == 1)
        #expect(fetched[0].externalID == "93845")
        #expect(fetched[0].sourceUpdatedAt == Date(timeIntervalSince1970: 1500))
    }

    @Test("同一 externalID 可以存在多条 —— 幂等由查询层保证，不靠唯一约束")
    func noUniqueConstraint() throws {
        // CLAUDE.md 禁止 @Attribute(.unique)：它在 CloudKit 关闭时行为也不稳定，
        // 且会把"重放"变成"冲突"。幂等在 Task 9 用先查后写实现。
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)
        for _ in 0..<2 {
            context.insert(RawObservation(
                kind: ObservationKind.cycle.rawValue, externalID: "dup",
                payload: Data(), observedAt: .init(timeIntervalSince1970: 0),
                fetchedAt: .init(timeIntervalSince1970: 0),
                sourceUpdatedAt: .init(timeIntervalSince1970: 0)
            ))
        }
        try context.save()
        #expect(try context.fetch(FetchDescriptor<RawObservation>()).count == 2)
    }

    @Test("引擎状态以 Double 数组存矩阵，带版本号")
    func engineStateRoundTrip() throws {
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)

        let state = EngineStateRecord(
            featureKey: "lnRMSSD", engineVersion: "1.0.0",
            mean: [3.9], covariance: [0.25],
            degreesOfFreedom: 12, scale: 0.0225,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
        context.insert(state)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<EngineStateRecord>())
        #expect(fetched[0].mean == [3.9])
        #expect(fetched[0].engineVersion == "1.0.0")
    }

    @Test("事件日志按时间可查")
    func eventLogQueryable() throws {
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)

        for index in 0..<3 {
            context.insert(EventLogEntry(
                recordedAt: Date(timeIntervalSince1970: TimeInterval(index) * 100),
                cycleID: "c\(index)", kind: "settlement", detail: Data()
            ))
        }
        try context.save()

        var descriptor = FetchDescriptor<EventLogEntry>(
            sortBy: [SortDescriptor(\.recordedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        let latest = try context.fetch(descriptor)
        #expect(latest[0].cycleID == "c2")
    }

    @Test("结算记录带上下文标签与临时结算标志")
    func settlementRoundTrip() throws {
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)

        let settlement = DailySettlement(
            cycleID: "93845", sleepID: "s1",
            sourceUpdatedAt: Date(timeIntervalSince1970: 100),
            settledAt: Date(timeIntervalSince1970: 200),
            microlives: 1.5, microlivesLower: 0.5, microlivesUpper: 2.5,
            baselineAgeLower: 35, baselineAgeUpper: 39,
            statusTier: 2, contextLabels: ["TRAVEL", "WEEKEND"],
            headline: "比实际 −3 岁", advice: "今天走 25 分钟",
            dataQuality: DataQuality.partial.rawValue, isProvisional: true
        )
        context.insert(settlement)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<DailySettlement>())
        #expect(fetched[0].contextLabels.contains("TRAVEL"))
        #expect(fetched[0].isProvisional)
        #expect(fetched[0].dataQuality == "partial")
    }

    @Test("模型的所有属性都有默认值，空初始化不崩")
    func modelsHaveDefaults() throws {
        // CLAUDE.md：@Model 属性必须有默认值或为 optional，否则 SwiftData 迁移会炸
        let container = try VitalsSchema.container(inMemory: true)
        let context = ModelContext(container)
        context.insert(RawObservation())
        context.insert(EngineStateRecord())
        context.insert(EventLogEntry())
        context.insert(DailySettlement())
        context.insert(JournalTag())
        try context.save()
        #expect(try context.fetch(FetchDescriptor<DailySettlement>()).count == 1)
    }

    @Test("配置为 App Group 且关闭 CloudKit")
    func configurationIsLocalOnly() throws {
        // App Store 5.1.3(ii) 禁止个人健康信息进 iCloud
        let configuration = VitalsSchema.configuration(inMemory: true)
        // ModelConfiguration.CloudKitDatabase 不遵循 Equatable，只能比调试描述。
        // 已核实 .none / .automatic / .private 三者的描述互不相同，断言有效。
        #expect(String(describing: configuration.cloudKitDatabase) == String(describing: ModelConfiguration.CloudKitDatabase.none))
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter SchemaTests
```

期望：编译失败，`no such module 'Storage'`。

- [ ] **Step 3: 写最小实现**

修改 `Package.swift`，追加 `Storage`：

```swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DualVitalsKit",
    // 过渡值。Xcode 27 到位后改回 .iOS(.v27) 并去掉 Task 11 的 #available 门控。
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "VitalsCore", targets: ["VitalsCore"]),
        .library(name: "WhoopClient", targets: ["WhoopClient"]),
        .library(name: "Storage", targets: ["Storage"]),
    ],
    targets: [
        .target(name: "VitalsCore"),
        .testTarget(name: "VitalsCoreTests", dependencies: ["VitalsCore"]),
        .target(name: "WhoopClient", dependencies: ["VitalsCore"]),
        .testTarget(name: "WhoopClientTests", dependencies: ["WhoopClient"]),
        .target(name: "Storage", dependencies: ["VitalsCore"]),
        .testTarget(name: "StorageTests", dependencies: ["Storage"]),
    ]
)
```

创建 `Sources/Storage/RawObservation.swift`：

```swift
import Foundation
import SwiftData

/// 观测的种类。用字符串而非枚举存，避免 schema 迁移时的枚举值变更问题。
public enum ObservationKind: String, Sendable, CaseIterable {
    case cycle
    case sleep
    case recovery
    case workout
    /// HealthKit 的日聚合（步数、站立、步速等）。
    case healthDaily
}

/// 第一层：原样保存的观测。
///
/// 保留原始 JSON 是"从原始观测重放到任意日期"的前提 —— 检测器校准与
/// 实验事后分析都依赖它。引擎版本升级后可以整段重放而不必重新拉网络。
@Model
public final class RawObservation {
    public var kind: String = ""
    /// WHOOP 的 cycle_id / sleep_id / workout_id，或 HealthKit 的日期键。
    public var externalID: String = ""
    public var payload: Data = Data()
    /// 这条观测描述的时刻（周期开始、睡眠开始等）。
    public var observedAt: Date = Date(timeIntervalSince1970: 0)
    /// 我们把它拉下来的时刻。
    public var fetchedAt: Date = Date(timeIntervalSince1970: 0)
    /// 来源系统标记的最后修改时刻。变化即触发重放。
    public var sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0)

    public init(
        kind: String = "", externalID: String = "", payload: Data = Data(),
        observedAt: Date = Date(timeIntervalSince1970: 0),
        fetchedAt: Date = Date(timeIntervalSince1970: 0),
        sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0)
    ) {
        self.kind = kind
        self.externalID = externalID
        self.payload = payload
        self.observedAt = observedAt
        self.fetchedAt = fetchedAt
        self.sourceUpdatedAt = sourceUpdatedAt
    }
}
```

创建 `Sources/Storage/EngineState.swift`：

```swift
import Foundation
import SwiftData

/// 第二层：每个特征的滤波器状态。
///
/// 矩阵以扁平 `[Double]` 存，因为状态维度 ≤6，不值得引入依赖。
/// `engineVersion` 让升级后能判断是否需要整段重放。
@Model
public final class EngineStateRecord {
    /// 特征键，如 "lnRMSSD"、"sleepRHR"、"steps"。
    public var featureKey: String = ""
    public var engineVersion: String = ""
    /// 后验均值 m。
    public var mean: [Double] = []
    /// 后验协方差 C，按行优先扁平化。
    public var covariance: [Double] = []
    /// 观测方差的自由度 n。
    public var degreesOfFreedom: Double = 0
    /// 观测方差的尺度 S。
    public var scale: Double = 0
    public var updatedAt: Date = Date(timeIntervalSince1970: 0)

    public init(
        featureKey: String = "", engineVersion: String = "",
        mean: [Double] = [], covariance: [Double] = [],
        degreesOfFreedom: Double = 0, scale: Double = 0,
        updatedAt: Date = Date(timeIntervalSince1970: 0)
    ) {
        self.featureKey = featureKey
        self.engineVersion = engineVersion
        self.mean = mean
        self.covariance = covariance
        self.degreesOfFreedom = degreesOfFreedom
        self.scale = scale
        self.updatedAt = updatedAt
    }
}
```

创建 `Sources/Storage/EventLogEntry.swift`：

```swift
import Foundation
import SwiftData

/// 第三层：追加写、不可变的事件日志。
///
/// 随机化实验的分析需要逐日的 I_t、p_t、A_t；检测器的误报率复盘需要
/// 当时的统计量。这张表只加不改。
@Model
public final class EventLogEntry {
    public var recordedAt: Date = Date(timeIntervalSince1970: 0)
    public var cycleID: String = ""
    /// "settlement" / "randomization" / "notification" / "detector" / "correction"
    public var kind: String = ""
    /// 该事件的结构化负载，JSON。
    public var detail: Data = Data()

    public init(
        recordedAt: Date = Date(timeIntervalSince1970: 0),
        cycleID: String = "", kind: String = "", detail: Data = Data()
    ) {
        self.recordedAt = recordedAt
        self.cycleID = cycleID
        self.kind = kind
        self.detail = detail
    }
}
```

创建 `Sources/Storage/DailySettlement.swift`：

```swift
import Foundation
import SwiftData

/// 数据质量。规格 10.1 的降级显示依据。
public enum DataQuality: String, Sendable, CaseIterable {
    /// 全部来源齐备。
    case complete
    /// 部分缺失（WHOOP 未打分、Apple Watch 佩戴不足）。
    case partial
    /// 无法评估（旅行日）。
    case unavailable
}

/// 结算结果。widget 只读这一张表的最新一行。
@Model
public final class DailySettlement {
    public var cycleID: String = ""
    public var sleepID: String = ""
    /// 结算所依据的 recovery.updated_at。用来检测 WHOOP 事后重算。
    public var sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0)
    public var settledAt: Date = Date(timeIntervalSince1970: 0)

    /// 当日微生命及其不确定性区间。
    public var microlives: Double = 0
    public var microlivesLower: Double = 0
    public var microlivesUpper: Double = 0

    /// 周更基准年龄的区间。
    public var baselineAgeLower: Double = 0
    public var baselineAgeUpper: Double = 0

    /// 四档状态，0 最低（Recover）到 3 最高（Go For It）。
    public var statusTier: Int = 0
    /// 上下文标签的 rawValue 列表。
    public var contextLabels: [String] = []

    public var headline: String = ""
    public var advice: String = ""
    public var dataQuality: String = DataQuality.complete.rawValue
    /// 14:00 截止仍未 SCORED 时的临时结算。SCORED 出现后会被覆盖。
    public var isProvisional: Bool = false

    public init(
        cycleID: String = "", sleepID: String = "",
        sourceUpdatedAt: Date = Date(timeIntervalSince1970: 0),
        settledAt: Date = Date(timeIntervalSince1970: 0),
        microlives: Double = 0, microlivesLower: Double = 0, microlivesUpper: Double = 0,
        baselineAgeLower: Double = 0, baselineAgeUpper: Double = 0,
        statusTier: Int = 0, contextLabels: [String] = [],
        headline: String = "", advice: String = "",
        dataQuality: String = DataQuality.complete.rawValue,
        isProvisional: Bool = false
    ) {
        self.cycleID = cycleID
        self.sleepID = sleepID
        self.sourceUpdatedAt = sourceUpdatedAt
        self.settledAt = settledAt
        self.microlives = microlives
        self.microlivesLower = microlivesLower
        self.microlivesUpper = microlivesUpper
        self.baselineAgeLower = baselineAgeLower
        self.baselineAgeUpper = baselineAgeUpper
        self.statusTier = statusTier
        self.contextLabels = contextLabels
        self.headline = headline
        self.advice = advice
        self.dataQuality = dataQuality
        self.isProvisional = isProvisional
    }
}
```

创建 `Sources/Storage/JournalTag.swift`：

```swift
import Foundation
import SwiftData

/// WHOOP 数据导出里的 journal 条目。可选、事后导入。
///
/// WHOOP API v2 没有 journal 端点，但 app 内的 Data Export 里有
/// `journal_entries.csv`。这是唯一能把"酒精夜"与"疾病夜"真正分开的数据。
@Model
public final class JournalTag {
    public var cycleStart: Date = Date(timeIntervalSince1970: 0)
    public var cycleEnd: Date = Date(timeIntervalSince1970: 0)
    /// 问题原文，如 "Have any alcoholic drinks?"
    public var question: String = ""
    public var answeredYes: Bool = false
    public var notes: String = ""

    public init(
        cycleStart: Date = Date(timeIntervalSince1970: 0),
        cycleEnd: Date = Date(timeIntervalSince1970: 0),
        question: String = "", answeredYes: Bool = false, notes: String = ""
    ) {
        self.cycleStart = cycleStart
        self.cycleEnd = cycleEnd
        self.question = question
        self.answeredYes = answeredYes
        self.notes = notes
    }
}
```

创建 `Sources/Storage/VitalsSchema.swift`：

```swift
import Foundation
import SwiftData

/// Schema 与容器工厂。
///
/// 从第一版就用 App Group 容器：事后再加会让 SwiftData 静默换存储路径，
/// 旧数据看起来"消失"。CloudKit 必须关闭 —— App Store 5.1.3(ii)
/// 禁止把个人健康信息存进 iCloud。
public enum VitalsSchema {
    public static let appGroupIdentifier = "group.com.longroad.app"
    public static let engineVersion = "1.0.0"

    public enum V1: VersionedSchema {
        public static var versionIdentifier: Schema.Version { .init(1, 0, 0) }
        public static var models: [any PersistentModel.Type] {
            [
                RawObservation.self,
                EngineStateRecord.self,
                EventLogEntry.self,
                DailySettlement.self,
                JournalTag.self,
            ]
        }
    }

    public enum MigrationPlan: SchemaMigrationPlan {
        public static var schemas: [any VersionedSchema.Type] { [V1.self] }
        public static var stages: [MigrationStage] { [] }
    }

    public static var schema: Schema { Schema(versionedSchema: V1.self) }

    public static func configuration(inMemory: Bool) -> ModelConfiguration {
        if inMemory {
            return ModelConfiguration(
                schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none
            )
        }
        return ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            groupContainer: .identifier(appGroupIdentifier),
            cloudKitDatabase: .none
        )
    }

    /// 建容器。
    ///
    /// 迁移只允许主 app 进程执行 —— widget 与主 app 同时跑迁移会有竞态。
    /// 阶段 1 只有 V1 一个版本、`stages` 为空，实际不会发生迁移，因此暂不需要开关；
    /// 等真的加 V2 时再引入「widget 只读、不迁移」的路径。
    public static func container(inMemory: Bool) throws -> ModelContainer {
        try ModelContainer(
            for: schema,
            migrationPlan: MigrationPlan.self,
            configurations: [configuration(inMemory: inMemory)]
        )
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter SchemaTests
```

期望：8 个测试全部 PASS。

- [ ] **Step 5: 提交**

```bash
git add Package.swift Sources/Storage Tests/StorageTests
git commit -m "feat(storage): 三层 SwiftData schema，App Group 且不开 CloudKit

原始观测 / 引擎状态 / 事件日志三层加 DailySettlement 与 JournalTag。
不用 @Attribute(.unique)：幂等在查询层做，这样重放不会变成冲突。

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 9：Storage 幂等 ingest 与重放

**Files:**
- Create: `Sources/Storage/IngestOutcome.swift`
- Create: `Sources/Storage/VitalsStore.swift`
- Test: `Tests/StorageTests/IngestTests.swift`

**Interfaces:**
- Consumes: Task 8 的五个 `@Model`、`VitalsSchema`；Task 2 的值类型
- Produces:
  - `enum IngestOutcome: Sendable, Equatable` — `.inserted` / `.unchanged` / `.replaced(previousUpdatedAt: Date)`
  - `@ModelActor actor VitalsStore`，方法：
    - `ingest(cycle: CycleRecord, fetchedAt: Date) throws -> IngestOutcome`
    - `ingest(sleep: SleepRecord, fetchedAt: Date) throws -> IngestOutcome`
    - `ingest(recovery: RecoveryRecord, fetchedAt: Date) throws -> IngestOutcome`
    - `ingest(workout: WorkoutRecord, fetchedAt: Date) throws -> IngestOutcome`
    - `cycles(from: Date, to: Date) throws -> [CycleRecord]`
    - `sleeps(from: Date, to: Date) throws -> [SleepRecord]`
    - `recovery(forCycle: CycleID) throws -> RecoveryRecord?`
    - `invalidateDerivedState(fromCycleStart: Date) throws -> Int`（返回删除的引擎状态条数）
    - `latestSettlement() throws -> DailySettlementSnapshot?`
    - `upsertSettlement(_: DailySettlementSnapshot) throws`
    - `appendEvent(cycleID:kind:detail:at:) throws`
  - `struct DailySettlementSnapshot: Sendable, Equatable`（`DailySettlement` 的值类型镜像，跨隔离域传递用）

**幂等规则：** 先按 `(kind, externalID)` 查；不存在则插入并返回 `.inserted`；存在且 `sourceUpdatedAt` 相同则 `.unchanged`；存在且来源更新更晚则覆盖 payload 并返回 `.replaced(previousUpdatedAt:)`，同时作废该日之后的引擎状态以便重放。

- [ ] **Step 1: 写失败的测试**

创建 `Tests/StorageTests/IngestTests.swift`：

```swift
import Foundation
import SwiftData
import Testing
import VitalsCore
@testable import Storage

@Suite("幂等 ingest 与重放")
struct IngestTests {

    private func makeStore() throws -> VitalsStore {
        VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
    }

    private func recovery(
        cycle: String, updatedAt: TimeInterval, hrv: Double
    ) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID(cycle), sleepID: SleepID("s-\(cycle)"),
            scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: hrv,
            spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    private func cycle(_ id: String, startEpoch: TimeInterval, updatedAt: TimeInterval) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: Date(timeIntervalSince1970: startEpoch),
            end: Date(timeIntervalSince1970: startEpoch + 86400),
            timezoneOffset: 0, strain: 12,
            scoreState: .scored, updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    @Test("首次写入返回 inserted")
    func firstIngestInserts() async throws {
        let store = try makeStore()
        let outcome = try await store.ingest(
            recovery: recovery(cycle: "1", updatedAt: 100, hrv: 61),
            fetchedAt: Date(timeIntervalSince1970: 200)
        )
        #expect(outcome == .inserted)
    }

    @Test("重复写入同一版本返回 unchanged，不产生第二条")
    func duplicateIngestIsNoOp() async throws {
        let store = try makeStore()
        let record = recovery(cycle: "1", updatedAt: 100, hrv: 61)
        _ = try await store.ingest(recovery: record, fetchedAt: Date(timeIntervalSince1970: 200))
        let second = try await store.ingest(recovery: record, fetchedAt: Date(timeIntervalSince1970: 300))

        #expect(second == .unchanged)
        let stored = try await store.recovery(forCycle: CycleID("1"))
        #expect(stored?.hrvRMSSD == 61)
    }

    @Test("来源更新更晚时覆盖并报告旧版本时刻")
    func laterUpdateReplaces() async throws {
        let store = try makeStore()
        _ = try await store.ingest(
            recovery: recovery(cycle: "1", updatedAt: 100, hrv: 61),
            fetchedAt: Date(timeIntervalSince1970: 200)
        )
        // 用户编辑了睡眠，WHOOP 重算 recovery
        let outcome = try await store.ingest(
            recovery: recovery(cycle: "1", updatedAt: 500, hrv: 58),
            fetchedAt: Date(timeIntervalSince1970: 600)
        )

        #expect(outcome == .replaced(previousUpdatedAt: Date(timeIntervalSince1970: 100)))
        let stored = try await store.recovery(forCycle: CycleID("1"))
        #expect(stored?.hrvRMSSD == 58)
    }

    @Test("来源更新更早时忽略，防乱序响应写坏数据")
    func earlierUpdateIsIgnored() async throws {
        let store = try makeStore()
        _ = try await store.ingest(
            recovery: recovery(cycle: "1", updatedAt: 500, hrv: 58),
            fetchedAt: Date(timeIntervalSince1970: 600)
        )
        let outcome = try await store.ingest(
            recovery: recovery(cycle: "1", updatedAt: 100, hrv: 61),
            fetchedAt: Date(timeIntervalSince1970: 700)
        )

        #expect(outcome == .unchanged)
        let stored = try await store.recovery(forCycle: CycleID("1"))
        #expect(stored?.hrvRMSSD == 58)
    }

    @Test("覆盖后作废该日之后的引擎状态，触发重放")
    func replaceInvalidatesDownstreamState() async throws {
        let container = try VitalsSchema.container(inMemory: true)
        let store = VitalsStore(modelContainer: container)

        // 先放一个比该周期更晚的引擎状态
        let context = ModelContext(container)
        context.insert(EngineStateRecord(
            featureKey: "lnRMSSD", engineVersion: VitalsSchema.engineVersion,
            mean: [3.9], covariance: [0.25], degreesOfFreedom: 10, scale: 0.02,
            updatedAt: Date(timeIntervalSince1970: 900)
        ))
        try context.save()

        _ = try await store.ingest(
            cycle: cycle("1", startEpoch: 800, updatedAt: 100),
            fetchedAt: Date(timeIntervalSince1970: 200)
        )
        let removed = try await store.invalidateDerivedState(
            fromCycleStart: Date(timeIntervalSince1970: 800)
        )
        #expect(removed == 1)
    }

    @Test("按时间范围取回周期，按开始时间升序")
    func fetchCyclesInRange() async throws {
        let store = try makeStore()
        for index in 0..<3 {
            _ = try await store.ingest(
                cycle: cycle("\(index)", startEpoch: TimeInterval(index) * 86400, updatedAt: 100),
                fetchedAt: Date(timeIntervalSince1970: 200)
            )
        }
        let fetched = try await store.cycles(
            from: Date(timeIntervalSince1970: 0),
            to: Date(timeIntervalSince1970: 2 * 86400)
        )
        #expect(fetched.map(\.cycleID) == [CycleID("0"), CycleID("1")])
    }

    @Test("PENDING 的 recovery 也落盘，供后续覆盖")
    func pendingIsPersisted() async throws {
        let store = try makeStore()
        let pending = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s1"),
            scoreState: .pendingScore, userCalibrating: false,
            restingHeartRate: nil, hrvRMSSD: nil,
            spo2Percentage: nil, skinTempCelsius: nil,
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        _ = try await store.ingest(recovery: pending, fetchedAt: Date(timeIntervalSince1970: 200))
        let stored = try await store.recovery(forCycle: CycleID("1"))
        #expect(stored?.scoreState == .pendingScore)
    }

    @Test("结算记录 upsert 同一周期只留一条")
    func settlementUpsert() async throws {
        let store = try makeStore()
        let provisional = DailySettlementSnapshot(
            cycleID: "1", sleepID: "s1",
            sourceUpdatedAt: Date(timeIntervalSince1970: 100),
            settledAt: Date(timeIntervalSince1970: 200),
            microlives: 1.0, microlivesLower: 0, microlivesUpper: 2,
            baselineAgeLower: 35, baselineAgeUpper: 39, statusTier: 1,
            contextLabels: [], headline: "h", advice: "a",
            dataQuality: .partial, isProvisional: true
        )
        try await store.upsertSettlement(provisional)

        var final = provisional
        final.isProvisional = false
        final.microlives = 1.5
        final.dataQuality = .complete
        try await store.upsertSettlement(final)

        let latest = try await store.latestSettlement()
        #expect(latest?.microlives == 1.5)
        #expect(latest?.isProvisional == false)
        #expect(try await store.settlementCount() == 1)
    }

    @Test("最新结算按结算时刻取，不按周期号")
    func latestSettlementByTime() async throws {
        let store = try makeStore()
        for (index, settledAt) in [(0, 500.0), (1, 300.0)] {
            try await store.upsertSettlement(DailySettlementSnapshot(
                cycleID: "\(index)", sleepID: "s", 
                sourceUpdatedAt: Date(timeIntervalSince1970: 0),
                settledAt: Date(timeIntervalSince1970: settledAt),
                microlives: Double(index), microlivesLower: 0, microlivesUpper: 0,
                baselineAgeLower: 0, baselineAgeUpper: 0, statusTier: 0,
                contextLabels: [], headline: "", advice: "",
                dataQuality: .complete, isProvisional: false
            ))
        }
        #expect(try await store.latestSettlement()?.cycleID == "0")
    }

    @Test("事件日志追加写")
    func appendEvent() async throws {
        let store = try makeStore()
        try await store.appendEvent(
            cycleID: "1", kind: "settlement", detail: Data(#"{"x":1}"#.utf8),
            at: Date(timeIntervalSince1970: 100)
        )
        try await store.appendEvent(
            cycleID: "1", kind: "randomization", detail: Data(),
            at: Date(timeIntervalSince1970: 200)
        )
        #expect(try await store.eventCount() == 2)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter IngestTests
```

期望：编译失败，`cannot find 'VitalsStore' in scope`。

- [ ] **Step 3: 写最小实现**

创建 `Sources/Storage/IngestOutcome.swift`：

```swift
import Foundation

/// 一次 ingest 的结果。
public enum IngestOutcome: Sendable, Equatable {
    /// 首次见到这条记录。
    case inserted
    /// 已存在且来源未更新（或来源更旧，属于乱序响应）。
    case unchanged
    /// 来源更新更晚，已覆盖。调用方需要重放下游状态。
    case replaced(previousUpdatedAt: Date)

    public var requiresReplay: Bool {
        if case .replaced = self { return true }
        return false
    }
}

/// `DailySettlement` 的值类型镜像，用于跨隔离域传递。
public struct DailySettlementSnapshot: Sendable, Equatable {
    public var cycleID: String
    public var sleepID: String
    public var sourceUpdatedAt: Date
    public var settledAt: Date
    public var microlives: Double
    public var microlivesLower: Double
    public var microlivesUpper: Double
    public var baselineAgeLower: Double
    public var baselineAgeUpper: Double
    public var statusTier: Int
    public var contextLabels: [String]
    public var headline: String
    public var advice: String
    public var dataQuality: DataQuality
    public var isProvisional: Bool

    public init(
        cycleID: String, sleepID: String, sourceUpdatedAt: Date, settledAt: Date,
        microlives: Double, microlivesLower: Double, microlivesUpper: Double,
        baselineAgeLower: Double, baselineAgeUpper: Double, statusTier: Int,
        contextLabels: [String], headline: String, advice: String,
        dataQuality: DataQuality, isProvisional: Bool
    ) {
        self.cycleID = cycleID
        self.sleepID = sleepID
        self.sourceUpdatedAt = sourceUpdatedAt
        self.settledAt = settledAt
        self.microlives = microlives
        self.microlivesLower = microlivesLower
        self.microlivesUpper = microlivesUpper
        self.baselineAgeLower = baselineAgeLower
        self.baselineAgeUpper = baselineAgeUpper
        self.statusTier = statusTier
        self.contextLabels = contextLabels
        self.headline = headline
        self.advice = advice
        self.dataQuality = dataQuality
        self.isProvisional = isProvisional
    }
}
```

创建 `Sources/Storage/VitalsStore.swift`：

```swift
import Foundation
import os
import SwiftData
import VitalsCore

/// 唯一的写入者。app 侧只有这一个 actor 能写，widget 只读。
@ModelActor
public actor VitalsStore {
    private var logger: Logger {
        Logger(subsystem: "com.longroad.app", category: "store")
    }

    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()

    // MARK: - Ingest

    public func ingest(cycle: CycleRecord, fetchedAt: Date) throws -> IngestOutcome {
        try upsertObservation(
            kind: .cycle, externalID: cycle.cycleID.rawValue,
            record: cycle, observedAt: cycle.start,
            sourceUpdatedAt: cycle.updatedAt, fetchedAt: fetchedAt
        )
    }

    public func ingest(sleep: SleepRecord, fetchedAt: Date) throws -> IngestOutcome {
        try upsertObservation(
            kind: .sleep, externalID: sleep.sleepID.rawValue,
            record: sleep, observedAt: sleep.start,
            sourceUpdatedAt: sleep.updatedAt, fetchedAt: fetchedAt
        )
    }

    public func ingest(recovery: RecoveryRecord, fetchedAt: Date) throws -> IngestOutcome {
        try upsertObservation(
            kind: .recovery, externalID: recovery.cycleID.rawValue,
            record: recovery, observedAt: recovery.updatedAt,
            sourceUpdatedAt: recovery.updatedAt, fetchedAt: fetchedAt
        )
    }

    public func ingest(workout: WorkoutRecord, fetchedAt: Date) throws -> IngestOutcome {
        try upsertObservation(
            kind: .workout, externalID: workout.workoutID.rawValue,
            record: workout, observedAt: workout.start,
            // 锻炼没有 updated_at，用结束时刻当版本戳。
            sourceUpdatedAt: workout.end, fetchedAt: fetchedAt
        )
    }

    // MARK: - 读取

    public func cycles(from: Date, to: Date) throws -> [CycleRecord] {
        try observations(kind: .cycle, from: from, to: to)
            .compactMap { try? Self.decoder.decode(CycleRecord.self, from: $0.payload) }
            .sorted { $0.start < $1.start }
    }

    public func sleeps(from: Date, to: Date) throws -> [SleepRecord] {
        try observations(kind: .sleep, from: from, to: to)
            .compactMap { try? Self.decoder.decode(SleepRecord.self, from: $0.payload) }
            .sorted { $0.start < $1.start }
    }

    public func recovery(forCycle cycleID: CycleID) throws -> RecoveryRecord? {
        guard let stored = try findObservation(kind: .recovery, externalID: cycleID.rawValue) else {
            return nil
        }
        return try Self.decoder.decode(RecoveryRecord.self, from: stored.payload)
    }

    // MARK: - 重放

    /// 删除该时刻之后的全部引擎状态，迫使下次运行从原始观测重放。
    /// 返回删除条数。
    @discardableResult
    public func invalidateDerivedState(fromCycleStart: Date) throws -> Int {
        let descriptor = FetchDescriptor<EngineStateRecord>(
            predicate: #Predicate { $0.updatedAt >= fromCycleStart }
        )
        let stale = try modelContext.fetch(descriptor)
        for state in stale { modelContext.delete(state) }
        try modelContext.save()
        if !stale.isEmpty {
            logger.info("作废 \(stale.count) 条引擎状态以便重放")
        }
        return stale.count
    }

    // MARK: - 结算

    public func upsertSettlement(_ snapshot: DailySettlementSnapshot) throws {
        let cycleID = snapshot.cycleID
        let descriptor = FetchDescriptor<DailySettlement>(
            predicate: #Predicate { $0.cycleID == cycleID }
        )
        let existing = try modelContext.fetch(descriptor).first
        let target = existing ?? {
            let fresh = DailySettlement()
            modelContext.insert(fresh)
            return fresh
        }()

        target.cycleID = snapshot.cycleID
        target.sleepID = snapshot.sleepID
        target.sourceUpdatedAt = snapshot.sourceUpdatedAt
        target.settledAt = snapshot.settledAt
        target.microlives = snapshot.microlives
        target.microlivesLower = snapshot.microlivesLower
        target.microlivesUpper = snapshot.microlivesUpper
        target.baselineAgeLower = snapshot.baselineAgeLower
        target.baselineAgeUpper = snapshot.baselineAgeUpper
        target.statusTier = snapshot.statusTier
        target.contextLabels = snapshot.contextLabels
        target.headline = snapshot.headline
        target.advice = snapshot.advice
        target.dataQuality = snapshot.dataQuality.rawValue
        target.isProvisional = snapshot.isProvisional

        try modelContext.save()
    }

    public func latestSettlement() throws -> DailySettlementSnapshot? {
        var descriptor = FetchDescriptor<DailySettlement>(
            sortBy: [SortDescriptor(\.settledAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        guard let model = try modelContext.fetch(descriptor).first else { return nil }
        return DailySettlementSnapshot(
            cycleID: model.cycleID, sleepID: model.sleepID,
            sourceUpdatedAt: model.sourceUpdatedAt, settledAt: model.settledAt,
            microlives: model.microlives, microlivesLower: model.microlivesLower,
            microlivesUpper: model.microlivesUpper,
            baselineAgeLower: model.baselineAgeLower, baselineAgeUpper: model.baselineAgeUpper,
            statusTier: model.statusTier, contextLabels: model.contextLabels,
            headline: model.headline, advice: model.advice,
            dataQuality: DataQuality(rawValue: model.dataQuality) ?? .partial,
            isProvisional: model.isProvisional
        )
    }

    public func settlementCount() throws -> Int {
        try modelContext.fetchCount(FetchDescriptor<DailySettlement>())
    }

    // MARK: - 事件日志

    public func appendEvent(cycleID: String, kind: String, detail: Data, at: Date) throws {
        modelContext.insert(EventLogEntry(
            recordedAt: at, cycleID: cycleID, kind: kind, detail: detail
        ))
        try modelContext.save()
    }

    public func eventCount() throws -> Int {
        try modelContext.fetchCount(FetchDescriptor<EventLogEntry>())
    }

    // MARK: - 私有

    private func upsertObservation(
        kind: ObservationKind, externalID: String,
        record: some Encodable, observedAt: Date,
        sourceUpdatedAt: Date, fetchedAt: Date
    ) throws -> IngestOutcome {
        let payload = try Self.encoder.encode(record)

        guard let existing = try findObservation(kind: kind, externalID: externalID) else {
            modelContext.insert(RawObservation(
                kind: kind.rawValue, externalID: externalID, payload: payload,
                observedAt: observedAt, fetchedAt: fetchedAt,
                sourceUpdatedAt: sourceUpdatedAt
            ))
            try modelContext.save()
            return .inserted
        }

        // 来源未更新，或响应乱序拿到了更旧的版本，都不写。
        guard sourceUpdatedAt > existing.sourceUpdatedAt else {
            return .unchanged
        }

        let previous = existing.sourceUpdatedAt
        existing.payload = payload
        existing.observedAt = observedAt
        existing.fetchedAt = fetchedAt
        existing.sourceUpdatedAt = sourceUpdatedAt
        try modelContext.save()
        logger.info("\(kind.rawValue, privacy: .public) \(externalID, privacy: .public) 被来源重算，已覆盖")
        return .replaced(previousUpdatedAt: previous)
    }

    private func findObservation(kind: ObservationKind, externalID: String) throws -> RawObservation? {
        let kindValue = kind.rawValue
        let descriptor = FetchDescriptor<RawObservation>(
            predicate: #Predicate { $0.kind == kindValue && $0.externalID == externalID }
        )
        return try modelContext.fetch(descriptor).first
    }

    private func observations(kind: ObservationKind, from: Date, to: Date) throws -> [RawObservation] {
        let kindValue = kind.rawValue
        let descriptor = FetchDescriptor<RawObservation>(
            predicate: #Predicate {
                $0.kind == kindValue && $0.observedAt >= from && $0.observedAt < to
            },
            sortBy: [SortDescriptor(\.observedAt)]
        )
        return try modelContext.fetch(descriptor)
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter IngestTests
```

期望：10 个测试全部 PASS。

- [ ] **Step 5: 提交**

```bash
git add Sources/Storage Tests/StorageTests
git commit -m "feat(storage): 按 updated_at 的幂等 ingest 与下游重放

先查后写代替唯一约束。来源更旧时忽略，防乱序响应写坏数据；
更晚时覆盖并作废下游引擎状态，让用户编辑睡眠后的重算能正确重放。

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 10：锻炼跨源去重（纯逻辑）

**Files:**
- Create: `Sources/VitalsCore/WorkoutDeduplicator.swift`
- Test: `Tests/VitalsCoreTests/WorkoutDeduplicatorTests.swift`

**Interfaces:**
- Consumes: Task 2 的 `WorkoutRecord`、`WorkoutSource`
- Produces:
  - `struct MergedWorkout(start:end:sport:strain:zoneDurations:appleID:whoopID:)`，属性 `hasZoneData: Bool`
  - `enum WorkoutDeduplicator`，静态方法 `merge(apple:whoop:) -> [MergedWorkout]` 与 `isSameSession(_:_:) -> Bool`

**规则（规格 4.2）：** 时间重叠 ≥50%（取两者时长的较短者为分母）且起始时刻相差 ≤10 分钟，视为同一次。保留 Apple 记录取心率区间，WHOOP 记录只供 strain。

放在 `VitalsCore` 而不是 `HealthKitSource`：它是纯时间区间运算，不需要模拟器就能测。

- [ ] **Step 1: 写失败的测试**

创建 `Tests/VitalsCoreTests/WorkoutDeduplicatorTests.swift`：

```swift
import Foundation
import Testing
@testable import VitalsCore

@Suite("锻炼跨源去重")
struct WorkoutDeduplicatorTests {

    private func workout(
        _ id: String, startMin: Double, durationMin: Double,
        source: WorkoutSource, strain: Double? = nil,
        zones: [TimeInterval] = []
    ) -> WorkoutRecord {
        WorkoutRecord(
            workoutID: WorkoutID(id),
            start: Date(timeIntervalSince1970: startMin * 60),
            end: Date(timeIntervalSince1970: (startMin + durationMin) * 60),
            sport: "running", strain: strain, zoneDurations: zones, source: source
        )
    }

    @Test("完全重叠且同时开始视为同一次")
    func identicalSessionsMerge() {
        let apple = workout("a", startMin: 0, durationMin: 60, source: .appleWatch)
        let whoop = workout("w", startMin: 0, durationMin: 60, source: .whoop)
        #expect(WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("起始差 8 分钟、重叠 87% 视为同一次")
    func nearlyAlignedSessionsMerge() {
        // Apple 0-60 分，WHOOP 8-68 分：重叠 52 分，较短时长 60 分，比例 0.87
        let apple = workout("a", startMin: 0, durationMin: 60, source: .appleWatch)
        let whoop = workout("w", startMin: 8, durationMin: 60, source: .whoop)
        #expect(WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("起始差 15 分钟即使重叠很多也不合并")
    func startTooFarApartDoesNotMerge() {
        let apple = workout("a", startMin: 0, durationMin: 120, source: .appleWatch)
        let whoop = workout("w", startMin: 15, durationMin: 120, source: .whoop)
        #expect(!WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("重叠不足 50% 不合并")
    func lowOverlapDoesNotMerge() {
        // Apple 0-20 分，WHOOP 18-38 分：重叠 2 分，较短时长 20 分，比例 0.1
        let apple = workout("a", startMin: 0, durationMin: 20, source: .appleWatch)
        let whoop = workout("w", startMin: 18, durationMin: 20, source: .whoop)
        #expect(!WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("时长差异悬殊但短的那条被完全覆盖时合并")
    func containedSessionMerges() {
        // Apple 0-20 分，WHOOP 0-200 分：重叠 20 分 ÷ 较短时长 20 分 = 1.0，起始差 0。
        // 分母取较短者而非较长者，否则手表记的一段与 WHOOP 记的整场永远配不上。
        let apple = workout("a", startMin: 0, durationMin: 20, source: .appleWatch)
        let whoop = workout("w", startMin: 0, durationMin: 200, source: .whoop)
        #expect(WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("完全不重叠不合并")
    func disjointDoesNotMerge() {
        let apple = workout("a", startMin: 0, durationMin: 30, source: .appleWatch)
        let whoop = workout("w", startMin: 120, durationMin: 30, source: .whoop)
        #expect(!WorkoutDeduplicator.isSameSession(apple, whoop))
    }

    @Test("合并后区间来自 Apple，strain 来自 WHOOP")
    func mergeTakesZonesFromAppleAndStrainFromWhoop() throws {
        let apple = workout(
            "a", startMin: 0, durationMin: 60, source: .appleWatch,
            zones: [600, 900, 1200, 600, 240, 60]
        )
        let whoop = workout("w", startMin: 2, durationMin: 60, source: .whoop, strain: 12.4)
        let merged = WorkoutDeduplicator.merge(apple: [apple], whoop: [whoop])

        #expect(merged.count == 1)
        let one = try #require(merged.first)
        #expect(one.zoneDurations == [600, 900, 1200, 600, 240, 60])
        #expect(one.strain == 12.4)
        #expect(one.appleID == WorkoutID("a"))
        #expect(one.whoopID == WorkoutID("w"))
        #expect(one.hasZoneData)
    }

    @Test("只有 WHOOP 记录时保留，但标记无区间数据")
    func whoopOnlySessionKept() throws {
        let whoop = workout("w", startMin: 0, durationMin: 60, source: .whoop, strain: 9.0)
        let merged = WorkoutDeduplicator.merge(apple: [], whoop: [whoop])
        let one = try #require(merged.first)
        #expect(one.appleID == nil)
        #expect(one.whoopID == WorkoutID("w"))
        #expect(!one.hasZoneData)
    }

    @Test("只有 Apple 记录时保留，strain 为 nil")
    func appleOnlySessionKept() throws {
        let apple = workout(
            "a", startMin: 0, durationMin: 60, source: .appleWatch,
            zones: [600, 900, 1200, 600, 240, 60]
        )
        let merged = WorkoutDeduplicator.merge(apple: [apple], whoop: [])
        let one = try #require(merged.first)
        #expect(one.strain == nil)
        #expect(one.hasZoneData)
    }

    @Test("一条 Apple 记录只配对一条 WHOOP 记录")
    func eachAppleMatchesAtMostOneWhoop() {
        let apple = workout("a", startMin: 0, durationMin: 60, source: .appleWatch)
        let w1 = workout("w1", startMin: 1, durationMin: 60, source: .whoop, strain: 10)
        let w2 = workout("w2", startMin: 2, durationMin: 60, source: .whoop, strain: 11)
        let merged = WorkoutDeduplicator.merge(apple: [apple], whoop: [w1, w2])
        // 一条合并，另一条 WHOOP 记录独立保留
        #expect(merged.count == 2)
        #expect(merged.filter { $0.appleID != nil }.count == 1)
    }

    @Test("结果按开始时间升序")
    func resultIsSorted() {
        let a1 = workout("a1", startMin: 300, durationMin: 30, source: .appleWatch)
        let a2 = workout("a2", startMin: 60, durationMin: 30, source: .appleWatch)
        let merged = WorkoutDeduplicator.merge(apple: [a1, a2], whoop: [])
        #expect(merged.map(\.appleID) == [WorkoutID("a2"), WorkoutID("a1")])
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter WorkoutDeduplicatorTests
```

期望：编译失败，`cannot find 'WorkoutDeduplicator' in scope`。

- [ ] **Step 3: 写最小实现**

创建 `Sources/VitalsCore/WorkoutDeduplicator.swift`：

```swift
import Foundation

/// 合并后的一次锻炼。
public struct MergedWorkout: Sendable, Equatable {
    public let start: Date
    public let end: Date
    public let sport: String?
    /// 只有 WHOOP 提供 strain。
    public let strain: Double?
    /// 只有 Apple 提供心率区间（iOS 27 的 `HKWorkout.zoneGroupsByType`）。
    public let zoneDurations: [TimeInterval]
    public let appleID: WorkoutID?
    public let whoopID: WorkoutID?

    public init(
        start: Date, end: Date, sport: String?, strain: Double?,
        zoneDurations: [TimeInterval], appleID: WorkoutID?, whoopID: WorkoutID?
    ) {
        self.start = start
        self.end = end
        self.sport = sport
        self.strain = strain
        self.zoneDurations = zoneDurations
        self.appleID = appleID
        self.whoopID = whoopID
    }

    /// 动作 D 的采纳判据需要区间数据；没有时要回退到 WHOOP 的 zone_durations。
    public var hasZoneData: Bool { !zoneDurations.isEmpty }
}

/// 跨源锻炼去重。
///
/// WHOOP app 也会把锻炼写进 Apple Health，同一次训练会出现两条。
/// 规格 4.2：重叠 ≥50% 且起始差 ≤10 分钟视为同一次，保留 Apple 记录取区间，
/// WHOOP 记录只供 strain。
public enum WorkoutDeduplicator {
    /// 起始时刻允许的最大差异。
    public static let maximumStartDelta: TimeInterval = 10 * 60
    /// 重叠时长占较短那条时长的最小比例。
    public static let minimumOverlapFraction: Double = 0.5

    public static func isSameSession(_ lhs: WorkoutRecord, _ rhs: WorkoutRecord) -> Bool {
        let startDelta = abs(lhs.start.timeIntervalSince(rhs.start))
        guard startDelta <= maximumStartDelta else { return false }

        let overlapStart = max(lhs.start, rhs.start)
        let overlapEnd = min(lhs.end, rhs.end)
        let overlap = overlapEnd.timeIntervalSince(overlapStart)
        guard overlap > 0 else { return false }

        let shorter = min(lhs.duration, rhs.duration)
        guard shorter > 0 else { return false }
        return overlap / shorter >= minimumOverlapFraction
    }

    public static func merge(apple: [WorkoutRecord], whoop: [WorkoutRecord]) -> [MergedWorkout] {
        var unmatchedWhoop = whoop
        var results: [MergedWorkout] = []

        for appleWorkout in apple {
            if let index = unmatchedWhoop.firstIndex(where: { isSameSession(appleWorkout, $0) }) {
                let match = unmatchedWhoop.remove(at: index)
                results.append(MergedWorkout(
                    start: appleWorkout.start, end: appleWorkout.end,
                    sport: appleWorkout.sport ?? match.sport,
                    strain: match.strain,
                    zoneDurations: appleWorkout.zoneDurations,
                    appleID: appleWorkout.workoutID, whoopID: match.workoutID
                ))
            } else {
                results.append(MergedWorkout(
                    start: appleWorkout.start, end: appleWorkout.end,
                    sport: appleWorkout.sport, strain: nil,
                    zoneDurations: appleWorkout.zoneDurations,
                    appleID: appleWorkout.workoutID, whoopID: nil
                ))
            }
        }

        for leftover in unmatchedWhoop {
            results.append(MergedWorkout(
                start: leftover.start, end: leftover.end,
                sport: leftover.sport, strain: leftover.strain,
                // WHOOP 的 zone_durations 在这里不填：动作 D 的判据优先用 Apple 的，
                // 回退逻辑在动作引擎里显式处理，避免两种口径被悄悄混用。
                zoneDurations: [],
                appleID: nil, whoopID: leftover.workoutID
            ))
        }

        return results.sorted { $0.start < $1.start }
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter WorkoutDeduplicatorTests
```

期望：11 个测试全部 PASS。

- [ ] **Step 5: 提交**

```bash
git add Sources/VitalsCore Tests/VitalsCoreTests
git commit -m "feat(core): 锻炼跨源去重，重叠 50% 且起始差 10 分钟内

WHOOP 也向 Apple Health 写锻炼，同一次训练会出现两条。
保留 Apple 记录取心率区间，WHOOP 记录只供 strain。

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 11：HealthKitSource 来源过滤与日聚合

**Files:**
- Modify: `Package.swift`（加 `HealthKitSource` target）
- Create: `Sources/HealthKitSource/SourceAllowlist.swift`
- Create: `Sources/HealthKitSource/HealthQuerying.swift`
- Create: `Sources/HealthKitSource/HealthKitQuerying.swift`
- Create: `Sources/HealthKitSource/DailyAggregates.swift`
- Create: `Sources/HealthKitSource/HealthKitSource.swift`
- Test: `Tests/HealthKitSourceTests/SourceAllowlistTests.swift`
- Test: `Tests/HealthKitSourceTests/DailyAggregateTests.swift`

**Interfaces:**
- Consumes: Task 2 的 `WorkoutRecord`、Task 10 的 `MergedWorkout`
- Produces:
  - `struct SourceDescriptor(bundleIdentifier:name:)`，`Sendable, Hashable`
  - `enum SourceAllowlist`，`static func classify(_ bundleIdentifier: String) -> SourceCategory`，`enum SourceCategory { case appleWatch, iPhone, whoop, other }`，`static func isAllowed(_:for:) -> Bool`，`static func filter(_:for:) -> [SourceDescriptor]`，`static func workoutSources(_:) -> [SourceDescriptor]`
  - `protocol HealthQuerying: Sendable` — `sources(forQuantity:) async throws -> [SourceDescriptor]`、`dailySums(quantity:from:to:allowedSources:) async throws -> [Date: Double]`、`latestSample(quantity:on:allowedSources:) async throws -> Double?`、`workouts(from:to:allowedSources:) async throws -> [WorkoutRecord]`
  - `struct HealthKitQuerying: HealthQuerying`（真实实现，`#if canImport(HealthKit)`）
  - `actor HealthKitSource(querying:)` — `refreshSourceCache() async throws`、`dailySteps(from:to:) async throws -> [Date: Double]`、`dailyStandHours(from:to:) async throws -> [Date: Double]`、`appleWorkouts(from:to:) async throws -> [WorkoutRecord]`、`hasWhoopStepWrites() throws -> Bool`、`latestWalkingSpeed(on:) async throws -> Double?`
  - `enum HealthQuantity: String, CaseIterable` — `.stepCount` / `.appleStandTime` / `.walkingSpeed` / `.vo2Max` / `.restingHeartRate`

**关键规则（规格 4.5）：** `HKStatisticsQuery` 默认按 Apple 私有算法合并多来源重叠样本，且受用户在健康 app 里的数据源排序影响，**不能依赖它剔除 WHOOP 的整批写入**。所有统计查询必须显式带来源谓词。

- [ ] **Step 1: 写失败的测试**

创建 `Tests/HealthKitSourceTests/SourceAllowlistTests.swift`：

```swift
import Foundation
import Testing
@testable import HealthKitSource

@Suite("HealthKit 来源分类")
struct SourceAllowlistTests {

    @Test("Apple Watch 的 bundle id 带 UUID 后缀")
    func classifiesAppleWatch() {
        #expect(SourceAllowlist.classify("com.apple.health.A1B2C3D4-0000-1111-2222-333344445555") == .appleWatch)
    }

    @Test("iPhone 自身写入的来源")
    func classifiesIPhone() {
        #expect(SourceAllowlist.classify("com.apple.Health") == .iPhone)
    }

    @Test("WHOOP app 的 bundle id")
    func classifiesWhoop() {
        // 规格 4.5：实测来源为 com.whoop.iphone
        #expect(SourceAllowlist.classify("com.whoop.iphone") == .whoop)
    }

    @Test("第三方 app 归为 other")
    func classifiesOther() {
        #expect(SourceAllowlist.classify("com.strava.stravaride") == .other)
    }

    @Test("步数只接受 Apple Watch 与 iPhone")
    func stepsExcludeWhoop() {
        #expect(SourceAllowlist.isAllowed(.appleWatch, for: .stepCount))
        #expect(SourceAllowlist.isAllowed(.iPhone, for: .stepCount))
        // WHOOP 把 24 小时步数整批倾倒进 Health，会让步数翻倍
        #expect(!SourceAllowlist.isAllowed(.whoop, for: .stepCount))
        #expect(!SourceAllowlist.isAllowed(.other, for: .stepCount))
    }

    @Test("步速只接受 iPhone —— 它由手机而非手表产生")
    func walkingSpeedIsIPhoneOnly() {
        #expect(SourceAllowlist.isAllowed(.iPhone, for: .walkingSpeed))
        #expect(!SourceAllowlist.isAllowed(.appleWatch, for: .walkingSpeed))
    }

    @Test("VO2 max 只接受 Apple Watch —— 该类型第三方可写")
    func vo2MaxIsWatchOnly() {
        #expect(SourceAllowlist.isAllowed(.appleWatch, for: .vo2Max))
        #expect(!SourceAllowlist.isAllowed(.iPhone, for: .vo2Max))
        #expect(!SourceAllowlist.isAllowed(.whoop, for: .vo2Max))
    }

    @Test("日间静息心率只接受 Apple Watch")
    func restingHeartRateIsWatchOnly() {
        #expect(SourceAllowlist.isAllowed(.appleWatch, for: .restingHeartRate))
        // WHOOP 每天写一条睡眠期 RHR，与 Apple 的清醒期 RHR 不是同一个生理量
        #expect(!SourceAllowlist.isAllowed(.whoop, for: .restingHeartRate))
    }

    @Test("站立时长只接受 Apple Watch")
    func standTimeIsWatchOnly() {
        #expect(SourceAllowlist.isAllowed(.appleWatch, for: .appleStandTime))
        #expect(!SourceAllowlist.isAllowed(.iPhone, for: .appleStandTime))
    }

    @Test("锻炼来源只留 Apple Watch")
    func workoutSourcesAreWatchOnly() {
        let sources = [
            SourceDescriptor(bundleIdentifier: "com.apple.health.UUID", name: "Watch"),
            SourceDescriptor(bundleIdentifier: "com.apple.Health", name: "iPhone"),
            SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP"),
        ]
        let filtered = SourceAllowlist.workoutSources(sources)
        #expect(filtered.map(\.name) == ["Watch"])
    }
}
```

创建 `Tests/HealthKitSourceTests/DailyAggregateTests.swift`：

```swift
import Foundation
import Testing
import VitalsCore
@testable import HealthKitSource

/// 假的查询层，记录传进来的来源过滤条件。
private actor FakeHealthQuerying: HealthQuerying {
    let availableSources: [SourceDescriptor]
    var dailyValues: [Date: Double]
    var latest: Double?
    var workoutRecords: [WorkoutRecord]
    private(set) var lastAllowedSources: [SourceDescriptor] = []
    private(set) var dailySumCallCount = 0

    init(
        availableSources: [SourceDescriptor],
        dailyValues: [Date: Double] = [:],
        latest: Double? = nil,
        workoutRecords: [WorkoutRecord] = []
    ) {
        self.availableSources = availableSources
        self.dailyValues = dailyValues
        self.latest = latest
        self.workoutRecords = workoutRecords
    }

    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] {
        availableSources
    }

    func dailySums(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        lastAllowedSources = allowedSources
        dailySumCallCount += 1
        return dailyValues
    }

    func latestSample(
        quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? {
        lastAllowedSources = allowedSources
        return latest
    }

    func workouts(
        from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [WorkoutRecord] {
        lastAllowedSources = allowedSources
        return workoutRecords
    }
}

@Suite("日聚合与来源过滤")
struct DailyAggregateTests {

    private let watch = SourceDescriptor(
        bundleIdentifier: "com.apple.health.A1B2C3D4-0000-1111-2222-333344445555",
        name: "Roger 的 Apple Watch"
    )
    private let phone = SourceDescriptor(bundleIdentifier: "com.apple.Health", name: "iPhone")
    private let whoop = SourceDescriptor(bundleIdentifier: "com.whoop.iphone", name: "WHOOP")

    @Test("步数查询把 WHOOP 排除在允许来源之外")
    func stepsExcludeWhoopSource() async throws {
        let fake = FakeHealthQuerying(
            availableSources: [watch, phone, whoop],
            dailyValues: [Date(timeIntervalSince1970: 0): 8123]
        )
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        _ = try await source.dailySteps(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
        )

        let allowed = await fake.lastAllowedSources
        #expect(allowed.contains(watch))
        #expect(allowed.contains(phone))
        #expect(!allowed.contains(whoop))
    }

    @Test("步速查询只允许 iPhone")
    func walkingSpeedOnlyFromPhone() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop], latest: 1.32)
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        _ = try await source.latestWalkingSpeed(on: Date(timeIntervalSince1970: 0))

        let allowed = await fake.lastAllowedSources
        #expect(allowed == [phone])
    }

    @Test("检测到 WHOOP 写步数时返回 true，供 UI 提示用户关闭")
    func detectsWhoopStepWrites() async throws {
        let withWhoop = FakeHealthQuerying(availableSources: [watch, phone, whoop])
        let sourceA = HealthKitSource(querying: withWhoop)
        try await sourceA.refreshSourceCache()
        #expect(try await sourceA.hasWhoopStepWrites())

        let withoutWhoop = FakeHealthQuerying(availableSources: [watch, phone])
        let sourceB = HealthKitSource(querying: withoutWhoop)
        try await sourceB.refreshSourceCache()
        #expect(!(try await sourceB.hasWhoopStepWrites()))
    }

    @Test("来源缓存刷新后才查询，避免每次查都枚举一遍")
    func cachesSources() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone], dailyValues: [:])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        _ = try await source.dailySteps(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
        )
        _ = try await source.dailySteps(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
        )
        #expect(await fake.dailySumCallCount == 2)
    }

    @Test("未刷新缓存就查询会抛出，防止悄悄拿到未过滤的数据")
    func requiresCacheBeforeQuery() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone])
        let source = HealthKitSource(querying: fake)
        await #expect(throws: HealthSourceError.sourceCacheNotReady) {
            _ = try await source.dailySteps(
                from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
            )
        }
    }

    @Test("锻炼查询只允许 Apple Watch 来源")
    func workoutsOnlyFromWatch() async throws {
        let fake = FakeHealthQuerying(availableSources: [watch, phone, whoop], workoutRecords: [])
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        _ = try await source.appleWorkouts(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
        )
        let allowed = await fake.lastAllowedSources
        #expect(allowed == [watch])
    }

    @Test("没有任何允许的来源时返回空结果而不是崩")
    func noAllowedSourcesYieldsEmpty() async throws {
        let fake = FakeHealthQuerying(
            availableSources: [whoop], dailyValues: [Date(timeIntervalSince1970: 0): 9999]
        )
        let source = HealthKitSource(querying: fake)
        try await source.refreshSourceCache()
        let steps = try await source.dailySteps(
            from: Date(timeIntervalSince1970: 0), to: Date(timeIntervalSince1970: 86400)
        )
        #expect(steps.isEmpty)
        #expect(await fake.dailySumCallCount == 0)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter SourceAllowlistTests
```

期望：编译失败，`no such module 'HealthKitSource'`。

- [ ] **Step 3: 写最小实现**

修改 `Package.swift`，追加 `HealthKitSource`：

```swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DualVitalsKit",
    // 过渡值。Xcode 27 到位后改回 .iOS(.v27) 并去掉 Task 11 的 #available 门控。
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "VitalsCore", targets: ["VitalsCore"]),
        .library(name: "WhoopClient", targets: ["WhoopClient"]),
        .library(name: "Storage", targets: ["Storage"]),
        .library(name: "HealthKitSource", targets: ["HealthKitSource"]),
    ],
    targets: [
        .target(name: "VitalsCore"),
        .testTarget(name: "VitalsCoreTests", dependencies: ["VitalsCore"]),
        .target(name: "WhoopClient", dependencies: ["VitalsCore"]),
        .testTarget(name: "WhoopClientTests", dependencies: ["WhoopClient"]),
        .target(name: "Storage", dependencies: ["VitalsCore"]),
        .testTarget(name: "StorageTests", dependencies: ["Storage"]),
        .target(name: "HealthKitSource", dependencies: ["VitalsCore"]),
        .testTarget(name: "HealthKitSourceTests", dependencies: ["HealthKitSource"]),
    ]
)
```

创建 `Sources/HealthKitSource/SourceAllowlist.swift`：

```swift
import Foundation

/// 我们关心的 HealthKit 数量类型。
public enum HealthQuantity: String, Sendable, CaseIterable {
    case stepCount
    case appleStandTime
    case walkingSpeed
    case vo2Max
    case restingHeartRate
}

/// 一个 HealthKit 数据来源。
public struct SourceDescriptor: Sendable, Hashable {
    public let bundleIdentifier: String
    public let name: String

    public init(bundleIdentifier: String, name: String) {
        self.bundleIdentifier = bundleIdentifier
        self.name = name
    }
}

public enum SourceCategory: Sendable, Hashable {
    case appleWatch
    case iPhone
    case whoop
    case other
}

/// 来源白名单。
///
/// 规格 4.5：`HKStatisticsQuery` 默认按 Apple 私有算法合并多来源重叠样本，
/// 且受用户在健康 app 里的数据源排序影响。不能依赖它剔除 WHOOP 的整批写入，
/// 必须显式带来源谓词。
public enum SourceAllowlist {
    public static let appleWatchPrefix = "com.apple.health."
    public static let iPhoneBundle = "com.apple.Health"
    public static let whoopBundle = "com.whoop.iphone"

    public static func classify(_ bundleIdentifier: String) -> SourceCategory {
        if bundleIdentifier == iPhoneBundle { return .iPhone }
        if bundleIdentifier.hasPrefix(appleWatchPrefix) { return .appleWatch }
        if bundleIdentifier.hasPrefix("com.whoop.") { return .whoop }
        return .other
    }

    /// 每个量的合法来源。依据规格 4.2 的来源表。
    public static func isAllowed(_ category: SourceCategory, for quantity: HealthQuantity) -> Bool {
        switch quantity {
        case .stepCount:
            // 手表与手机都会写步数，HealthKit 自己会去重；WHOOP 的整批写入必须排除。
            return category == .appleWatch || category == .iPhone
        case .appleStandTime:
            return category == .appleWatch
        case .walkingSpeed:
            // 步速由 iPhone 在腰部口袋时产生，不是手表数据。
            return category == .iPhone
        case .vo2Max:
            // 该类型第三方可写，必须锁死在手表。
            return category == .appleWatch
        case .restingHeartRate:
            // WHOOP 每天写一条睡眠期 RHR，与 Apple 的清醒期 RHR 不是同一个生理量。
            return category == .appleWatch
        }
    }

    public static func filter(
        _ sources: [SourceDescriptor], for quantity: HealthQuantity
    ) -> [SourceDescriptor] {
        sources.filter { isAllowed(classify($0.bundleIdentifier), for: quantity) }
    }

    /// 锻炼不是数量型，单列一个白名单：只要 Apple Watch 的记录。
    /// WHOOP 也向 Health 写 HKWorkout，同一次训练会出现两条。
    public static func workoutSources(_ sources: [SourceDescriptor]) -> [SourceDescriptor] {
        sources.filter { classify($0.bundleIdentifier) == .appleWatch }
    }
}
```

创建 `Sources/HealthKitSource/HealthQuerying.swift`：

```swift
import Foundation
import VitalsCore

public enum HealthSourceError: Error, Sendable, Equatable {
    /// 还没调用 `refreshSourceCache()` 就查询。
    case sourceCacheNotReady
    case authorizationDenied
    case unsupportedPlatform
}

/// HealthKit 查询的抽象，便于在 macOS 上测试过滤逻辑。
public protocol HealthQuerying: Sendable {
    func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor]

    /// 按本地日历日求和，只统计 `allowedSources` 里的样本。
    func dailySums(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double]

    /// 某日最后一条样本的值。
    func latestSample(
        quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double?

    func workouts(
        from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [WorkoutRecord]
}
```

创建 `Sources/HealthKitSource/HealthKitSource.swift`：

```swift
import Foundation
import os
import VitalsCore

/// HealthKit 侧的唯一入口。所有查询都带来源谓词。
public actor HealthKitSource {
    private let querying: any HealthQuerying
    private let logger = Logger(subsystem: "com.longroad.app", category: "healthkit")
    private var sourceCache: [HealthQuantity: [SourceDescriptor]] = [:]
    private var workoutSourceCache: [SourceDescriptor]?
    private var allSourcesSeen: Set<SourceDescriptor> = []

    public init(querying: any HealthQuerying) {
        self.querying = querying
    }

    /// 枚举每个量的来源并缓存。app 启动时调用一次。
    public func refreshSourceCache() async throws {
        var cache: [HealthQuantity: [SourceDescriptor]] = [:]
        var seen: Set<SourceDescriptor> = []
        for quantity in HealthQuantity.allCases {
            let sources = try await querying.sources(forQuantity: quantity)
            seen.formUnion(sources)
            cache[quantity] = SourceAllowlist.filter(sources, for: quantity)
        }
        sourceCache = cache
        workoutSourceCache = SourceAllowlist.workoutSources(Array(seen))
        allSourcesSeen = seen
        logger.info("来源缓存刷新完成，共 \(seen.count) 个来源")
    }

    /// WHOOP 是否在往 Health 写步数。规格 4.4：存在则在长期页提示用户关闭。
    public func hasWhoopStepWrites() throws -> Bool {
        guard !sourceCache.isEmpty else { throw HealthSourceError.sourceCacheNotReady }
        return allSourcesSeen.contains {
            SourceAllowlist.classify($0.bundleIdentifier) == .whoop
        }
    }

    public func dailySteps(from: Date, to: Date) async throws -> [Date: Double] {
        try await dailySums(.stepCount, from: from, to: to)
    }

    public func dailyStandHours(from: Date, to: Date) async throws -> [Date: Double] {
        try await dailySums(.appleStandTime, from: from, to: to)
    }

    public func latestWalkingSpeed(on day: Date) async throws -> Double? {
        let allowed = try allowedSources(for: .walkingSpeed)
        guard !allowed.isEmpty else { return nil }
        return try await querying.latestSample(
            quantity: .walkingSpeed, on: day, allowedSources: allowed
        )
    }

    public func appleWorkouts(from: Date, to: Date) async throws -> [WorkoutRecord] {
        guard let allowed = workoutSourceCache else {
            throw HealthSourceError.sourceCacheNotReady
        }
        guard !allowed.isEmpty else { return [] }
        return try await querying.workouts(from: from, to: to, allowedSources: allowed)
    }

    // MARK: - 私有

    private func allowedSources(for quantity: HealthQuantity) throws -> [SourceDescriptor] {
        guard let allowed = sourceCache[quantity] else {
            throw HealthSourceError.sourceCacheNotReady
        }
        return allowed
    }

    private func dailySums(
        _ quantity: HealthQuantity, from: Date, to: Date
    ) async throws -> [Date: Double] {
        let allowed = try allowedSources(for: quantity)
        guard !allowed.isEmpty else {
            logger.notice("\(quantity.rawValue, privacy: .public) 没有可用来源，返回空")
            return [:]
        }
        return try await querying.dailySums(
            quantity: quantity, from: from, to: to, allowedSources: allowed
        )
    }
}
```

创建 `Sources/HealthKitSource/HealthKitQuerying.swift`：

```swift
#if canImport(HealthKit)
import Foundation
import HealthKit
import os
import VitalsCore

/// 真实的 HealthKit 实现。薄封装，逻辑都在 `HealthKitSource` 里。
public struct HealthKitQuerying: HealthQuerying {
    private let store: HKHealthStore
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.longroad.app", category: "healthkit-query")

    public init(store: HKHealthStore = HKHealthStore(), calendar: Calendar = .current) {
        self.store = store
        self.calendar = calendar
    }

    public func sources(forQuantity quantity: HealthQuantity) async throws -> [SourceDescriptor] {
        guard let type = Self.quantityType(quantity) else { return [] }
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSourceQuery(sampleType: type, samplePredicate: nil) { _, sources, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let descriptors = (sources ?? []).map {
                    SourceDescriptor(bundleIdentifier: $0.bundleIdentifier, name: $0.name)
                }
                continuation.resume(returning: descriptors)
            }
            store.execute(query)
        }
    }

    public func dailySums(
        quantity: HealthQuantity, from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [Date: Double] {
        guard let type = Self.quantityType(quantity),
              let unit = Self.unit(quantity) else { return [:] }

        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let timePredicate = HKQuery.predicateForSamples(withStart: from, end: to)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            timePredicate, sourcePredicate,
        ])

        let anchor = calendar.startOfDay(for: from)
        var interval = DateComponents()
        interval.day = 1

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: type,
                quantitySamplePredicate: combined,
                options: .cumulativeSum,
                anchorDate: anchor,
                intervalComponents: interval
            )
            query.initialResultsHandler = { _, collection, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                var result: [Date: Double] = [:]
                collection?.enumerateStatistics(from: from, to: to) { statistics, _ in
                    if let sum = statistics.sumQuantity() {
                        result[statistics.startDate] = sum.doubleValue(for: unit)
                    }
                }
                continuation.resume(returning: result)
            }
            store.execute(query)
        }
    }

    public func latestSample(
        quantity: HealthQuantity, on day: Date, allowedSources: [SourceDescriptor]
    ) async throws -> Double? {
        guard let type = Self.quantityType(quantity),
              let unit = Self.unit(quantity) else { return nil }

        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return nil }
        let sourcePredicate = try await predicate(for: type, allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: start, end: end), sourcePredicate,
        ])

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type, predicate: combined, limit: 1,
                sortDescriptors: [SortDescriptor(\HKSample.startDate, order: .reverse)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let value = (samples?.first as? HKQuantitySample)?.quantity.doubleValue(for: unit)
                continuation.resume(returning: value)
            }
            store.execute(query)
        }
    }

    public func workouts(
        from: Date, to: Date, allowedSources: [SourceDescriptor]
    ) async throws -> [WorkoutRecord] {
        let sourcePredicate = try await predicate(for: .workoutType(), allowing: allowedSources)
        let combined = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: from, end: to), sourcePredicate,
        ])

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: .workoutType(), predicate: combined,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [SortDescriptor(\HKSample.startDate)]
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let records = (samples as? [HKWorkout] ?? []).map(Self.record(from:))
                continuation.resume(returning: records)
            }
            store.execute(query)
        }
    }

    // MARK: - 私有

    /// 只放行白名单里的来源。没有匹配到任何来源时用一个恒假谓词，
    /// 避免退化成"不过滤"。
    private func predicate(
        for type: HKSampleType, allowing allowed: [SourceDescriptor]
    ) async throws -> NSPredicate {
        let identifiers = Set(allowed.map(\.bundleIdentifier))
        let live: [HKSource] = try await withCheckedThrowingContinuation { continuation in
            let query = HKSourceQuery(sampleType: type, samplePredicate: nil) { _, sources, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: Array(sources ?? []))
                }
            }
            store.execute(query)
        }
        let matched = live.filter { identifiers.contains($0.bundleIdentifier) }
        guard !matched.isEmpty else { return NSPredicate(value: false) }
        return HKQuery.predicateForObjects(from: Set(matched))
    }

    private static func quantityType(_ quantity: HealthQuantity) -> HKQuantityType? {
        switch quantity {
        case .stepCount: HKQuantityType(.stepCount)
        case .appleStandTime: HKQuantityType(.appleStandTime)
        case .walkingSpeed: HKQuantityType(.walkingSpeed)
        case .vo2Max: HKQuantityType(.vo2Max)
        case .restingHeartRate: HKQuantityType(.restingHeartRate)
        }
    }

    private static func unit(_ quantity: HealthQuantity) -> HKUnit? {
        switch quantity {
        case .stepCount: .count()
        case .appleStandTime: .minute()
        case .walkingSpeed: HKUnit.meter().unitDivided(by: .second())
        case .vo2Max: HKUnit.literUnit(with: .milli)
            .unitDivided(by: HKUnit.gramUnit(with: .kilo).unitMultiplied(by: .minute()))
        case .restingHeartRate: HKUnit.count().unitDivided(by: .minute())
        }
    }

    private static func record(from workout: HKWorkout) -> WorkoutRecord {
        WorkoutRecord(
            workoutID: WorkoutID("apple:\(workout.uuid.uuidString)"),
            start: workout.startDate,
            end: workout.endDate,
            sport: workout.workoutActivityType.name,
            strain: nil,
            zoneDurations: zoneDurations(from: workout),
            source: .appleWatch
        )
    }

    /// iOS 27 起 `HKWorkout.zoneGroupsByType` 直接给出各心率区间的时长。
    ///
    /// 过渡期（Xcode 26 工具链）下返回空数组：动作 D 的采纳信号会按规格 8.2
    /// 回退到 WHOOP 的 `zone_durations`，这本来就是设计好的回退路径。
    /// Xcode 27 到位后按 Task 0 Step 4 删掉门控。
    private static func zoneDurations(from workout: HKWorkout) -> [TimeInterval] {
        guard #available(iOS 27, watchOS 27, *) else { return [] }
        guard let group = workout.zoneGroupsByType?[HKQuantityType(.heartRate)] else { return [] }
        // 索引即 zone 编号，缺失补 0。
        let byZone = Dictionary(
            group.zoneDurations.enumerated().map { ($0.offset, $0.element) },
            uniquingKeysWith: { first, _ in first }
        )
        let maximumZone = byZone.keys.max() ?? -1
        guard maximumZone >= 0 else { return [] }
        return (0...maximumZone).map { byZone[$0] ?? 0 }
    }
}

extension HKWorkoutActivityType {
    var name: String {
        switch self {
        case .running: "running"
        case .walking: "walking"
        case .hiking: "hiking"
        case .cycling: "cycling"
        case .traditionalStrengthTraining, .functionalStrengthTraining: "strength"
        default: "other"
        }
    }
}
#endif
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter SourceAllowlistTests
swift test --filter DailyAggregateTests
```

期望：10 + 7 = 17 个测试全部 PASS。

真实 HealthKit 适配器只在模拟器上编译，用完整回路验证它能编过：

```bash
xcodebuild build -scheme DualVitalsKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

- [ ] **Step 5: 提交**

```bash
git add Package.swift Sources/HealthKitSource Tests/HealthKitSourceTests
git commit -m "feat(healthkit): 来源白名单与带谓词的日聚合查询

HKStatisticsQuery 的默认合并算法未公开且受用户的数据源排序影响，
不能依赖它剔除 WHOOP 的 24 小时整批步数写入，因此一律显式带来源谓词；
没有匹配来源时用恒假谓词，避免退化成不过滤。

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 12：日间静息心率的 anchored 查询与后台交付注册

**Files:**
- Create: `Sources/HealthKitSource/RestingHeartRateReader.swift`
- Create: `Sources/HealthKitSource/BackgroundDeliveryPlan.swift`
- Create: `Sources/HealthKitSource/HealthKitBackgroundDelivery.swift`
- Test: `Tests/HealthKitSourceTests/RestingHeartRateTests.swift`
- Test: `Tests/HealthKitSourceTests/BackgroundDeliveryPlanTests.swift`

**Interfaces:**
- Consumes: Task 11 的 `SourceDescriptor`、`HealthQuerying`、`HealthSourceError`
- Produces:
  - `struct RestingHeartRateSample(value:startDate:uuid:)`，`Sendable, Equatable`
  - `enum RestingHeartRateReader`，静态方法 `finalValue(for day: Date, samples: [RestingHeartRateSample], deleted: Set<UUID>, now: Date, calendar: Calendar) -> Double?`
  - `struct BackgroundDeliveryPlan`，内含 `struct Entry { let identifier: String; let frequency: DeliveryFrequency }`，`static let entries: [Entry]`；`enum DeliveryFrequency { case immediate, hourly, daily, weekly }`
  - `struct HealthKitBackgroundDelivery`（`#if canImport(HealthKit)`），`enable(store:) async throws`、`observers(store:onUpdate:) -> [HKObserverQuery]`

**关键规则：**
- Apple 会在当天与前一天内删除并替换早期的 `restingHeartRate` 估计（文档明写）。因此必须处理 `deletedObjects`，且**只在次日 04:00 之后取前一天的终值**。
- 所有 observer 分支都必须调用 `completionHandler`，否则退避 3 次后系统永久停止交付。
- 用户强杀 app 后系统不再后台唤醒，直到用户手动打开。

- [ ] **Step 1: 写失败的测试**

创建 `Tests/HealthKitSourceTests/RestingHeartRateTests.swift`：

```swift
import Foundation
import Testing
@testable import HealthKitSource

@Suite("日间静息心率终值")
struct RestingHeartRateTests {

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    private func sample(_ value: Double, hour: Double, uuid: UUID = UUID()) -> RestingHeartRateSample {
        RestingHeartRateSample(
            value: value, startDate: Date(timeIntervalSince1970: hour * 3600), uuid: uuid
        )
    }

    @Test("次日 04:00 之后才返回前一天的终值")
    func waitsUntilNextDayFourAM() {
        let day = Date(timeIntervalSince1970: 0)  // 1970-01-01
        let samples = [sample(58, hour: 10), sample(54, hour: 20)]

        // 当天 22:00 查：还早，Apple 可能继续替换
        let tooEarly = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [],
            now: Date(timeIntervalSince1970: 22 * 3600), calendar: utc
        )
        #expect(tooEarly == nil)

        // 次日 03:00 查：仍然太早
        let stillEarly = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [],
            now: Date(timeIntervalSince1970: 27 * 3600), calendar: utc
        )
        #expect(stillEarly == nil)

        // 次日 05:00 查：可以定稿
        let ready = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [],
            now: Date(timeIntervalSince1970: 29 * 3600), calendar: utc
        )
        #expect(ready == 54)
    }

    @Test("取当日最后一条样本，不是最小值也不是平均值")
    func takesLastSampleOfDay() {
        let day = Date(timeIntervalSince1970: 0)
        let samples = [sample(60, hour: 8), sample(52, hour: 12), sample(56, hour: 21)]
        let value = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [],
            now: Date(timeIntervalSince1970: 29 * 3600), calendar: utc
        )
        // Apple 的 RHR 是全天滚动估计，越晚越准
        #expect(value == 56)
    }

    @Test("被删除的样本不参与，哪怕它最晚")
    func skipsDeletedSamples() {
        let day = Date(timeIntervalSince1970: 0)
        let staleID = UUID()
        let samples = [
            sample(58, hour: 10),
            sample(99, hour: 22, uuid: staleID),
        ]
        let value = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [staleID],
            now: Date(timeIntervalSince1970: 29 * 3600), calendar: utc
        )
        #expect(value == 58)
    }

    @Test("当日没有样本返回 nil，不插值")
    func noSamplesYieldsNil() {
        let day = Date(timeIntervalSince1970: 0)
        let value = RestingHeartRateReader.finalValue(
            for: day, samples: [], deleted: [],
            now: Date(timeIntervalSince1970: 29 * 3600), calendar: utc
        )
        #expect(value == nil)
    }

    @Test("其他日期的样本不混入")
    func ignoresOtherDays() {
        let day = Date(timeIntervalSince1970: 0)
        let samples = [
            sample(58, hour: 10),
            sample(44, hour: 30),  // 次日
        ]
        let value = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [],
            now: Date(timeIntervalSince1970: 53 * 3600), calendar: utc
        )
        #expect(value == 58)
    }

    @Test("全部样本都被删除时返回 nil")
    func allDeletedYieldsNil() {
        let day = Date(timeIntervalSince1970: 0)
        let a = UUID()
        let b = UUID()
        let samples = [sample(58, hour: 10, uuid: a), sample(54, hour: 20, uuid: b)]
        let value = RestingHeartRateReader.finalValue(
            for: day, samples: samples, deleted: [a, b],
            now: Date(timeIntervalSince1970: 29 * 3600), calendar: utc
        )
        #expect(value == nil)
    }
}
```

创建 `Tests/HealthKitSourceTests/BackgroundDeliveryPlanTests.swift`：

```swift
import Foundation
import Testing
@testable import HealthKitSource

@Suite("后台交付注册表")
struct BackgroundDeliveryPlanTests {

    @Test("睡眠分析用 immediate —— 它是结算的主触发源")
    func sleepIsImmediate() {
        let entry = BackgroundDeliveryPlan.entries.first { $0.identifier == "sleepAnalysis" }
        #expect(entry?.frequency == .immediate)
    }

    @Test("步数受 iOS 的 hourly 上限约束")
    func stepsAreHourly() {
        // Apple 文档：iOS 上 stepCount 的后台交付最小频率是 hourly
        let entry = BackgroundDeliveryPlan.entries.first { $0.identifier == "stepCount" }
        #expect(entry?.frequency == .hourly)
    }

    @Test("VO2 max 用 immediate —— 它稀疏且每条都重要")
    func vo2MaxIsImmediate() {
        let entry = BackgroundDeliveryPlan.entries.first { $0.identifier == "vo2Max" }
        #expect(entry?.frequency == .immediate)
    }

    @Test("步速每天一次就够，它由 iPhone 产生且变化慢")
    func walkingSpeedIsDaily() {
        let entry = BackgroundDeliveryPlan.entries.first { $0.identifier == "walkingSpeed" }
        #expect(entry?.frequency == .daily)
    }

    @Test("注册表覆盖规格要求的六个类型")
    func coversRequiredTypes() {
        let identifiers = Set(BackgroundDeliveryPlan.entries.map(\.identifier))
        #expect(identifiers == Set([
            "sleepAnalysis", "vo2Max", "stepCount",
            "restingHeartRate", "walkingSpeed", "workoutType",
        ]))
    }

    @Test("没有重复注册")
    func noDuplicates() {
        let identifiers = BackgroundDeliveryPlan.entries.map(\.identifier)
        #expect(identifiers.count == Set(identifiers).count)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter RestingHeartRateTests
```

期望：编译失败，`cannot find 'RestingHeartRateReader' in scope`。

- [ ] **Step 3: 写最小实现**

创建 `Sources/HealthKitSource/RestingHeartRateReader.swift`：

```swift
import Foundation

/// 一条日间静息心率样本。
public struct RestingHeartRateSample: Sendable, Equatable {
    public let value: Double
    public let startDate: Date
    public let uuid: UUID

    public init(value: Double, startDate: Date, uuid: UUID) {
        self.value = value
        self.startDate = startDate
        self.uuid = uuid
    }
}

/// 取某日的静息心率终值。
///
/// Apple 文档明写：系统分析全天的久坐心率来估计静息心率，
/// 估计随时间推移越来越准，**会删除较早的样本并用更好的估计替换**，
/// 替换范围是当天与前一天。因此必须处理 `deletedObjects`，
/// 且只在次日 04:00 之后才把前一天的值当作终值。
public enum RestingHeartRateReader {
    /// 次日几点之后认为前一天的估计已定稿。
    public static let finalizeHour = 4

    public static func finalValue(
        for day: Date,
        samples: [RestingHeartRateSample],
        deleted: Set<UUID>,
        now: Date,
        calendar: Calendar
    ) -> Double? {
        let dayStart = calendar.startOfDay(for: day)
        guard let nextDay = calendar.date(byAdding: .day, value: 1, to: dayStart),
              let finalizeAt = calendar.date(
                bySettingHour: finalizeHour, minute: 0, second: 0, of: nextDay
              ) else { return nil }

        // 还没到定稿时刻，Apple 可能继续替换。
        guard now >= finalizeAt else { return nil }

        return samples
            .filter { !deleted.contains($0.uuid) }
            .filter { $0.startDate >= dayStart && $0.startDate < nextDay }
            .max { $0.startDate < $1.startDate }?
            .value
    }
}
```

创建 `Sources/HealthKitSource/BackgroundDeliveryPlan.swift`：

```swift
import Foundation

/// 后台交付频率。对应 `HKUpdateFrequency`。
public enum DeliveryFrequency: String, Sendable, Equatable, CaseIterable {
    case immediate
    case hourly
    case daily
    case weekly
}

/// 要注册后台交付的类型及其频率。
///
/// 注意：iOS 对数量型类型有最小频率限制（`stepCount` 上限 hourly）。
/// `sleepAnalysis` 的最小频率官方未文档化，需实机验证 `.immediate` 是否生效
/// （见规格第 18 节实机验证清单）。
public struct BackgroundDeliveryPlan: Sendable {
    public struct Entry: Sendable, Equatable {
        public let identifier: String
        public let frequency: DeliveryFrequency

        public init(identifier: String, frequency: DeliveryFrequency) {
            self.identifier = identifier
            self.frequency = frequency
        }
    }

    public static let entries: [Entry] = [
        // WHOOP 把睡眠写进 Health 发生在其云端打分之后，是"已 SCORED"的强信号。
        .init(identifier: "sleepAnalysis", frequency: .immediate),
        // 稀疏且每条都重要：只在户外走跑徒步 ≥20 分钟时产生。
        .init(identifier: "vo2Max", frequency: .immediate),
        .init(identifier: "workoutType", frequency: .immediate),
        // iOS 对 stepCount 的后台交付上限就是 hourly。
        .init(identifier: "stepCount", frequency: .hourly),
        .init(identifier: "restingHeartRate", frequency: .hourly),
        // 由 iPhone 产生，变化慢。
        .init(identifier: "walkingSpeed", frequency: .daily),
    ]
}
```

创建 `Sources/HealthKitSource/HealthKitBackgroundDelivery.swift`：

```swift
#if canImport(HealthKit)
import Foundation
import HealthKit
import os

/// 注册后台交付与观察者。
///
/// 三条硬规则：
/// 1. 每个 observer 的**所有分支**都必须调用 `completionHandler`，
///    否则系统退避 3 次后永久停止向本 app 交付。
/// 2. 设备锁定时 HealthKit 存储加密，后台被唤醒也可能读不到，此时静默退出不重试。
/// 3. 用户强杀 app 后系统不再后台唤醒，直到用户手动打开 app。
public struct HealthKitBackgroundDelivery: Sendable {
    private let logger = Logger(subsystem: "com.longroad.app", category: "hk-background")

    public init() {}

    public func enable(store: HKHealthStore) async throws {
        for entry in BackgroundDeliveryPlan.entries {
            guard let type = Self.sampleType(entry.identifier) else { continue }
            do {
                try await store.enableBackgroundDelivery(
                    for: type, frequency: Self.frequency(entry.frequency)
                )
            } catch {
                // 单个类型失败不应阻断其余注册。
                logger.error(
                    "后台交付注册失败 \(entry.identifier, privacy: .public)：\(String(describing: error), privacy: .public)"
                )
            }
        }
    }

    /// 返回创建好的观察者，调用方负责持有并 `store.execute`。
    public func observers(
        store: HKHealthStore,
        onUpdate: @escaping @Sendable (String) async -> Void
    ) -> [HKObserverQuery] {
        BackgroundDeliveryPlan.entries.compactMap { entry in
            guard let type = Self.sampleType(entry.identifier) else { return nil }
            return HKObserverQuery(sampleType: type, predicate: nil) { _, completionHandler, error in
                // 每条路径都必须调用 completionHandler，包括出错路径。
                if let error {
                    self.logger.error(
                        "观察者错误 \(entry.identifier, privacy: .public)：\(String(describing: error), privacy: .public)"
                    )
                    completionHandler()
                    return
                }
                Task {
                    await onUpdate(entry.identifier)
                    completionHandler()
                }
            }
        }
    }

    private static func sampleType(_ identifier: String) -> HKSampleType? {
        switch identifier {
        case "sleepAnalysis": HKCategoryType(.sleepAnalysis)
        case "vo2Max": HKQuantityType(.vo2Max)
        case "stepCount": HKQuantityType(.stepCount)
        case "restingHeartRate": HKQuantityType(.restingHeartRate)
        case "walkingSpeed": HKQuantityType(.walkingSpeed)
        case "workoutType": HKSampleType.workoutType()
        default: nil
        }
    }

    private static func frequency(_ frequency: DeliveryFrequency) -> HKUpdateFrequency {
        switch frequency {
        case .immediate: .immediate
        case .hourly: .hourly
        case .daily: .daily
        case .weekly: .weekly
        }
    }
}
#endif
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter RestingHeartRateTests
swift test --filter BackgroundDeliveryPlanTests
```

期望：RestingHeartRateTests 与 BackgroundDeliveryPlanTests 全部 PASS（简报给出 11 条，实现时可能按需拆分，以实际为准）。再确认模拟器能编过：

```bash
xcodebuild build -scheme DualVitalsKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

- [ ] **Step 5: 提交**

```bash
git add Sources/HealthKitSource Tests/HealthKitSourceTests
git commit -m "feat(healthkit): 静息心率终值取次日 04:00，后台交付注册表

Apple 会在当天与前一天内删除并替换早期的静息心率估计，
所以必须处理 deletedObjects 且只在次日定稿后取值。
观察者的每条路径都调用 completionHandler，否则三次退避后永久断供。

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 13：重试排程（纯逻辑）

**Files:**
- Create: `Sources/VitalsCore/RetrySchedule.swift`
- Test: `Tests/VitalsCoreTests/RetryScheduleTests.swift`

**Interfaces:**
- Consumes: 无
- Produces:
  - `enum RetrySchedule`，静态方法 `nextAttempt(sleepEnd: Date, now: Date, calendar: Calendar) -> Date?`（nil 表示已过当日截止）与 `hasPassedCutoff(sleepEnd: Date, now: Date, calendar: Calendar) -> Bool`
  - 常量 `earlyWindow`、`earlyInterval`、`midWindow`、`midInterval`、`lateInterval`、`cutoffHour`

**排程（规格 11.4，实证前的默认值，上线后用自身 2 周轮询数据校准）：** 从睡眠结束起，前 60 分钟每 5 分钟、60 到 240 分钟每 15 分钟、之后每 60 分钟，截止当地时间 14:00。

- [ ] **Step 1: 写失败的测试**

创建 `Tests/VitalsCoreTests/RetryScheduleTests.swift`：

```swift
import Foundation
import Testing
@testable import VitalsCore

@Suite("PENDING 重试排程")
struct RetryScheduleTests {

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    /// 1970-01-01 06:30 起床
    private let sleepEnd = Date(timeIntervalSince1970: 6.5 * 3600)

    private func at(_ hour: Double) -> Date { Date(timeIntervalSince1970: hour * 3600) }

    @Test("起床后 10 分钟：下一次在 5 分钟后")
    func earlyWindowUsesFiveMinutes() {
        let next = RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: at(6.5 + 10.0 / 60), calendar: utc)
        #expect(next == at(6.5 + 15.0 / 60))
    }

    @Test("起床即查：下一次在 5 分钟后")
    func immediatelyAfterWake() {
        let next = RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: sleepEnd, calendar: utc)
        #expect(next == sleepEnd.addingTimeInterval(300))
    }

    @Test("起床后 90 分钟：进入 15 分钟档")
    func midWindowUsesFifteenMinutes() {
        let now = sleepEnd.addingTimeInterval(90 * 60)
        let next = RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: now, calendar: utc)
        #expect(next == now.addingTimeInterval(15 * 60))
    }

    @Test("恰好 60 分钟边界进入 15 分钟档")
    func boundaryAtSixtyMinutes() {
        let now = sleepEnd.addingTimeInterval(60 * 60)
        let next = RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: now, calendar: utc)
        #expect(next == now.addingTimeInterval(15 * 60))
    }

    @Test("起床后 5 小时：进入 60 分钟档")
    func lateWindowUsesHourly() {
        let now = sleepEnd.addingTimeInterval(5 * 3600)
        let next = RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: now, calendar: utc)
        #expect(next == now.addingTimeInterval(3600))
    }

    @Test("下一次落在 14:00 之后时返回 nil")
    func nilAfterCutoff() {
        // 13:30 查，下一次按 60 分钟档落在 14:30，超过截止
        let now = at(13.5)
        #expect(RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: now, calendar: utc) == nil)
    }

    @Test("13:10 查，下一次 14:10 也超截止")
    func nilWhenNextExceedsCutoff() {
        #expect(RetrySchedule.nextAttempt(sleepEnd: sleepEnd, now: at(13 + 10.0 / 60), calendar: utc) == nil)
    }

    @Test("已过 14:00 时 hasPassedCutoff 为真")
    func cutoffPredicate() {
        #expect(!RetrySchedule.hasPassedCutoff(sleepEnd: sleepEnd, now: at(13.9), calendar: utc))
        #expect(RetrySchedule.hasPassedCutoff(sleepEnd: sleepEnd, now: at(14.0), calendar: utc))
        #expect(RetrySchedule.hasPassedCutoff(sleepEnd: sleepEnd, now: at(15.0), calendar: utc))
    }

    @Test("截止时刻按睡眠结束那天的当地 14:00 算，不是起床后固定小时数")
    func cutoffIsLocalWallClock() {
        // 凌晨 03:00 起床的人，截止仍是当天 14:00（11 小时后）
        let earlyRiser = at(3)
        #expect(!RetrySchedule.hasPassedCutoff(sleepEnd: earlyRiser, now: at(13), calendar: utc))
        #expect(RetrySchedule.hasPassedCutoff(sleepEnd: earlyRiser, now: at(14), calendar: utc))

        // 11:00 起床的人，截止只剩 3 小时
        let lateRiser = at(11)
        #expect(RetrySchedule.hasPassedCutoff(sleepEnd: lateRiser, now: at(14.5), calendar: utc))
    }

    @Test("睡眠结束晚于当日 14:00 时立即视为过截止")
    func wakeAfterCutoffIsImmediatelyPast() {
        // 下午 15:00 才结束的睡眠（罕见，但会发生）
        let veryLate = at(15)
        #expect(RetrySchedule.hasPassedCutoff(sleepEnd: veryLate, now: at(15.1), calendar: utc))
        #expect(RetrySchedule.nextAttempt(sleepEnd: veryLate, now: at(15.1), calendar: utc) == nil)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter RetryScheduleTests
```

期望：编译失败，`cannot find 'RetrySchedule' in scope`。

- [ ] **Step 3: 写最小实现**

创建 `Sources/VitalsCore/RetrySchedule.swift`：

```swift
import Foundation

/// WHOOP recovery 尚未打分时的重试节奏。
///
/// 第三方运营经验是"通常几分钟内打分"，但社区也有卡数小时的长尾报告，
/// 官方没有任何分钟级 SLA。因此用分段退避而非固定间隔。
/// 这些是实证前的默认值，上线后用自身 2 周轮询数据（第 18 节）校准。
public enum RetrySchedule {
    /// 前 60 分钟密集重试。
    public static let earlyWindow: TimeInterval = 60 * 60
    public static let earlyInterval: TimeInterval = 5 * 60
    /// 60 到 240 分钟中等频率。
    public static let midWindow: TimeInterval = 240 * 60
    public static let midInterval: TimeInterval = 15 * 60
    /// 之后每小时一次。
    public static let lateInterval: TimeInterval = 60 * 60
    /// 当地时间的截止小时。之后转临时结算。
    public static let cutoffHour = 14

    /// 下一次尝试的时刻。返回 nil 有两种成因，调用方要分清：
    ///
    /// 1. 已过当日截止（`now >= cutoff`）。
    /// 2. **尚未过截止，但按当前档位排定的下一次会越过截止线** —— 例如 13:30 查询时
    ///    已进入 60 分钟档，下一次落在 14:30，超过 14:00 的截止。
    ///
    /// 第 2 种是离散间隔叠加硬截止线的必然产物，数学上无法避免：截止前的
    /// 最后一个间隔宽度内总会出现这样的缓冲区。调用方此时应当被动等待下一次
    /// 触发（前台、解锁、后台刷新）重新进入结算，而不是当成「已过截止」处理。
    public static func nextAttempt(sleepEnd: Date, now: Date, calendar: Calendar) -> Date? {
        guard let cutoff = cutoff(sleepEnd: sleepEnd, calendar: calendar) else { return nil }
        guard now < cutoff else { return nil }

        let elapsed = now.timeIntervalSince(sleepEnd)
        let interval: TimeInterval = if elapsed < earlyWindow {
            earlyInterval
        } else if elapsed < midWindow {
            midInterval
        } else {
            lateInterval
        }

        let next = now.addingTimeInterval(interval)
        return next <= cutoff ? next : nil
    }

    /// 是否已过当日截止，应转临时结算。
    public static func hasPassedCutoff(sleepEnd: Date, now: Date, calendar: Calendar) -> Bool {
        guard let cutoff = cutoff(sleepEnd: sleepEnd, calendar: calendar) else { return true }
        return now >= cutoff
    }

    /// 截止时刻 = 睡眠结束那天的当地 14:00。睡眠结束本身就晚于它时立即截止。
    private static func cutoff(sleepEnd: Date, calendar: Calendar) -> Date? {
        guard let sameDayCutoff = calendar.date(
            bySettingHour: cutoffHour, minute: 0, second: 0, of: sleepEnd
        ) else { return nil }
        return sameDayCutoff > sleepEnd ? sameDayCutoff : sleepEnd
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter RetryScheduleTests
```

期望：10 个测试全部 PASS。

- [ ] **Step 5: 提交**

```bash
git add Sources/VitalsCore Tests/VitalsCoreTests
git commit -m "feat(core): PENDING 重试的分段退避与当地 14:00 截止

WHOOP 打分延迟是短中位数加长尾，没有官方 SLA，
所以用 5/15/60 分钟三档而非固定间隔；截止按当地墙钟而非起床后固定时长。

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 14：四级触发结算编排器

**Files:**
- Modify: `Package.swift`（加 `Ingestion` target）
- Create: `Sources/Ingestion/SettlementTrigger.swift`
- Create: `Sources/Ingestion/SettlementResult.swift`
- Create: `Sources/Ingestion/DataQualityAssessor.swift`
- Create: `Sources/Ingestion/SettlementCoordinator.swift`
- Test: `Tests/IngestionTests/SettlementCoordinatorTests.swift`

**Interfaces:**
- Consumes: `VitalsCore`（`RetrySchedule`、`DayBoundary`、`ContextLabeler`、记录类型）、`WhoopClient`（`WhoopAPI`、`WhoopError`）、`Storage`（`VitalsStore`、`DailySettlementSnapshot`）、`HealthKitSource`
- Produces:
  - `enum SettlementTrigger: String` — `.healthKitSleepObserver` / `.foreground` / `.protectedDataAvailable` / `.backgroundRefresh`
  - `enum SettlementResult: Sendable, Equatable` — `.settled(CycleID)` / `.alreadySettled(CycleID)` / `.pending(nextAttempt: Date?)` / `.provisional(CycleID)` / `.corrected(CycleID)` / `.noData` / `.needsReauthorization` / `.rateLimited(retryAfter: TimeInterval)`
  - `enum DataQualityAssessor`，静态方法 `assess(hasScoredRecovery:hasMainSleep:appleHeartSampleCount:labels:) -> DataQuality`（传布尔判定结果而非记录对象）
  - `protocol WhoopReading`（`latestCycle()` / `recovery(forCycle:)` / `sleeps(start:end:)`）、`enum WhoopReadError`（`.needsReauthorization` / `.rateLimited(resetAfter:)` / `.transient`）、`protocol HealthSummarising`（`appleHeartSampleCount(on:)` / `steps(in:)`）、`struct WhoopAPIAdapter: WhoopReading`
  - `actor SettlementCoordinator(whoop:store:health:now:calendar:)`，方法 `settle(trigger:) async -> SettlementResult`

**幂等要求：** 同一 cycle 重复触发不重复结算。已结算且来源 `updated_at` 未变 → `.alreadySettled`；`updated_at` 变了 → `.corrected` 并重放。

- [ ] **Step 1: 写失败的测试**

创建 `Tests/IngestionTests/SettlementCoordinatorTests.swift`：

```swift
import Foundation
import Testing
import VitalsCore
@testable import Ingestion
@testable import Storage

/// 可编排的假 WHOOP 源。
private actor FakeWhoopSource: WhoopReading {
    var cycle: CycleRecord?
    var recoveryByCycle: [CycleID: RecoveryRecord] = [:]
    var sleepRecords: [SleepRecord] = []
    var error: WhoopReadError?
    private(set) var recoveryFetchCount = 0

    init(cycle: CycleRecord?) { self.cycle = cycle }

    func setRecovery(_ recovery: RecoveryRecord, for cycleID: CycleID) {
        recoveryByCycle[cycleID] = recovery
    }

    func setSleeps(_ sleeps: [SleepRecord]) { sleepRecords = sleeps }
    func setError(_ error: WhoopReadError?) { self.error = error }

    func latestCycle() async throws -> CycleRecord? {
        if let error { throw error }
        return cycle
    }

    func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? {
        if let error { throw error }
        recoveryFetchCount += 1
        return recoveryByCycle[cycleID]
    }

    func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] {
        if let error { throw error }
        return sleepRecords
    }
}

private struct FakeHealthSummary: HealthSummarising {
    var heartSampleCount: Int = 900
    var steps: Double = 8200

    func appleHeartSampleCount(on day: Date) async throws -> Int { heartSampleCount }
    func steps(in window: Range<Date>) async throws -> Double { steps }
}

@Suite("四级触发结算")
struct SettlementCoordinatorTests {

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }

    private func cycle(_ id: String, startHour: Double, endHour: Double?) -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(id), start: Date(timeIntervalSince1970: startHour * 3600),
            end: endHour.map { Date(timeIntervalSince1970: $0 * 3600) },
            timezoneOffset: 0, strain: 12, scoreState: .scored,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func sleep(_ id: String, startHour: Double, endHour: Double) -> SleepRecord {
        SleepRecord(
            sleepID: SleepID(id), start: Date(timeIntervalSince1970: startHour * 3600),
            end: Date(timeIntervalSince1970: endHour * 3600), timezoneOffset: 0,
            isNap: false, scoreState: .scored, totalSleepTime: 26400,
            remTime: 6600, slowWaveTime: 5400, awakeTime: 1800,
            respiratoryRate: 14.2, sleepNeeded: 28800,
            updatedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func scoredRecovery(
        cycle: String, sleep: String, updatedAt: TimeInterval, hrv: Double = 61
    ) -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID(cycle), sleepID: SleepID(sleep),
            scoreState: .scored, userCalibrating: false,
            restingHeartRate: 52, hrvRMSSD: hrv,
            spo2Percentage: 96, skinTempCelsius: 33.2,
            updatedAt: Date(timeIntervalSince1970: updatedAt)
        )
    }

    private func makeCoordinator(
        whoop: FakeWhoopSource, health: FakeHealthSummary = FakeHealthSummary(),
        now: Date
    ) throws -> (SettlementCoordinator, VitalsStore) {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: health,
            now: { now }, calendar: utc
        )
        return (coordinator, store)
    }

    @Test("拿到 SCORED 时完成结算")
    func settlesWhenScored() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 6.5, endHour: 30.5))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let (coordinator, store) = try makeCoordinator(whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600))
        let result = await coordinator.settle(trigger: .foreground)

        #expect(result == .settled(CycleID("1")))
        #expect(try await store.latestSettlement()?.cycleID == "1")
        #expect(try await store.latestSettlement()?.isProvisional == false)
    }

    @Test("同一周期重复触发不重复结算")
    func idempotentAcrossTriggers() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 6.5, endHour: 30.5))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let (coordinator, store) = try makeCoordinator(whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600))
        #expect(await coordinator.settle(trigger: .healthKitSleepObserver) == .settled(CycleID("1")))
        #expect(await coordinator.settle(trigger: .foreground) == .alreadySettled(CycleID("1")))
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .alreadySettled(CycleID("1")))
        #expect(try await store.settlementCount() == 1)
    }

    @Test("PENDING 时返回下一次重试时刻，不结算")
    func pendingSchedulesRetry() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 6.5, endHour: 30.5))
        let pending = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s1"),
            scoreState: .pendingScore, userCalibrating: false,
            restingHeartRate: nil, hrvRMSSD: nil, spo2Percentage: nil,
            skinTempCelsius: nil, updatedAt: Date(timeIntervalSince1970: 100)
        )
        await whoop.setRecovery(pending, for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        // 起床 30.5 小时（次日 06:30），此刻 06:40
        let now = Date(timeIntervalSince1970: 30.5 * 3600 + 600)
        let (coordinator, store) = try makeCoordinator(whoop: whoop, now: now)
        let result = await coordinator.settle(trigger: .foreground)

        guard case .pending(let nextAttempt) = result else {
            Issue.record("期望 pending，实际 \(result)")
            return
        }
        #expect(nextAttempt == now.addingTimeInterval(300))
        #expect(try await store.settlementCount() == 0)
    }

    @Test("过了 14:00 仍未打分时转临时结算")
    func provisionalAfterCutoff() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 6.5, endHour: 30.5))
        let pending = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s1"),
            scoreState: .pendingScore, userCalibrating: false,
            restingHeartRate: nil, hrvRMSSD: nil, spo2Percentage: nil,
            skinTempCelsius: nil, updatedAt: Date(timeIntervalSince1970: 100)
        )
        await whoop.setRecovery(pending, for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        // 次日 15:00，已过当地 14:00
        let now = Date(timeIntervalSince1970: 39 * 3600)
        let (coordinator, store) = try makeCoordinator(whoop: whoop, now: now)
        let result = await coordinator.settle(trigger: .backgroundRefresh)

        #expect(result == .provisional(CycleID("1")))
        let settlement = try await store.latestSettlement()
        #expect(settlement?.isProvisional == true)
        #expect(settlement?.dataQuality == .partial)
    }

    @Test("临时结算后拿到 SCORED 会被覆盖")
    func scoredOverwritesProvisional() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 6.5, endHour: 30.5))
        let pending = RecoveryRecord(
            cycleID: CycleID("1"), sleepID: SleepID("s1"),
            scoreState: .pendingScore, userCalibrating: false,
            restingHeartRate: nil, hrvRMSSD: nil, spo2Percentage: nil,
            skinTempCelsius: nil, updatedAt: Date(timeIntervalSince1970: 100)
        )
        await whoop.setRecovery(pending, for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let late = Date(timeIntervalSince1970: 39 * 3600)
        let coordinator = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(),
            now: { late }, calendar: utc
        )
        #expect(await coordinator.settle(trigger: .backgroundRefresh) == .provisional(CycleID("1")))

        // WHOOP 后来打分了
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 500), for: CycleID("1"))
        let later = Date(timeIntervalSince1970: 40 * 3600)
        let coordinator2 = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(),
            now: { later }, calendar: utc
        )
        #expect(await coordinator2.settle(trigger: .foreground) == .settled(CycleID("1")))

        let settlement = try await store.latestSettlement()
        #expect(settlement?.isProvisional == false)
        #expect(try await store.settlementCount() == 1)
    }

    @Test("来源 updated_at 变化触发重算并标记已修正")
    func updatedAtChangeTriggersCorrection() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 6.5, endHour: 30.5))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        let now = Date(timeIntervalSince1970: 31 * 3600)
        let first = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), now: { now }, calendar: utc
        )
        #expect(await first.settle(trigger: .foreground) == .settled(CycleID("1")))

        // 用户编辑了睡眠，WHOOP 重算
        await whoop.setRecovery(
            scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 900, hrv: 55), for: CycleID("1")
        )
        let later = Date(timeIntervalSince1970: 33 * 3600)
        let second = SettlementCoordinator(
            whoop: whoop, store: store, health: FakeHealthSummary(), now: { later }, calendar: utc
        )
        #expect(await second.settle(trigger: .foreground) == .corrected(CycleID("1")))
        #expect(try await store.settlementCount() == 1)
    }

    @Test("Apple Watch 佩戴不足时数据质量降级为 partial")
    func lowWearTimeDegradesQuality() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 6.5, endHour: 30.5))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])

        // 规格 4.4：当日心率样本 <600 条约等于佩戴 <10 小时
        var health = FakeHealthSummary()
        health.heartSampleCount = 400

        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, health: health, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .settled(CycleID("1")))
        #expect(try await store.latestSettlement()?.dataQuality == .partial)
    }

    @Test("周期还没有主睡眠时不结算")
    func noMainSleepYieldsNoData() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 6.5, endHour: nil))
        await whoop.setSleeps([])
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 12 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .noData)
        #expect(try await store.settlementCount() == 0)
    }

    @Test("没有任何周期时返回 noData")
    func noCycleYieldsNoData() async throws {
        let whoop = FakeWhoopSource(cycle: nil)
        let (coordinator, _) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .noData)
    }

    @Test("需要重新授权时如实上报，不吞错")
    func surfacesReauthorization() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 6.5, endHour: 30.5))
        await whoop.setError(.needsReauthorization)
        let (coordinator, _) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .needsReauthorization)
    }

    @Test("限流时上报重试等待，不重试")
    func surfacesRateLimit() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 6.5, endHour: 30.5))
        await whoop.setError(.rateLimited(resetAfter: 42))
        let (coordinator, _) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        #expect(await coordinator.settle(trigger: .foreground) == .rateLimited(retryAfter: 42))
    }

    @Test("每次结算都写一条事件日志")
    func writesEventLog() async throws {
        let whoop = FakeWhoopSource(cycle: cycle("1", startHour: 6.5, endHour: 30.5))
        await whoop.setRecovery(scoredRecovery(cycle: "1", sleep: "s1", updatedAt: 100), for: CycleID("1"))
        await whoop.setSleeps([sleep("s1", startHour: 23, endHour: 30.5)])
        let (coordinator, store) = try makeCoordinator(
            whoop: whoop, now: Date(timeIntervalSince1970: 31 * 3600)
        )
        _ = await coordinator.settle(trigger: .healthKitSleepObserver)
        #expect(try await store.eventCount() == 1)
    }
}

@Suite("数据质量判定")
struct DataQualityAssessorTests {

    @Test("全部齐备为 complete")
    func complete() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartSampleCount: 900, labels: []
        ) == .complete)
    }

    @Test("旅行日为 unavailable")
    func travelIsUnavailable() {
        // 规格 6.6：TRAVEL 日整体记为"不可评估"，不计入 28 天滚动均值
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartSampleCount: 900, labels: [.travel]
        ) == .unavailable)
    }

    @Test("没有 SCORED recovery 为 partial")
    func missingRecoveryIsPartial() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: false, hasMainSleep: true,
            appleHeartSampleCount: 900, labels: []
        ) == .partial)
    }

    @Test("心率样本少于 600 条为 partial")
    func lowWearTimeIsPartial() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartSampleCount: 599, labels: []
        ) == .partial)
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: true, hasMainSleep: true,
            appleHeartSampleCount: 600, labels: []
        ) == .complete)
    }

    @Test("旅行标签优先于其他降级原因")
    func travelWins() {
        #expect(DataQualityAssessor.assess(
            hasScoredRecovery: false, hasMainSleep: false,
            appleHeartSampleCount: 0, labels: [.travel, .training]
        ) == .unavailable)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter SettlementCoordinatorTests
```

期望：编译失败，`no such module 'Ingestion'`。

- [ ] **Step 3: 写最小实现**

修改 `Package.swift`，追加 `Ingestion`：

```swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "DualVitalsKit",
    // 过渡值。Xcode 27 到位后改回 .iOS(.v27) 并去掉 Task 11 的 #available 门控。
    platforms: [.iOS(.v26), .macOS(.v15)],
    products: [
        .library(name: "VitalsCore", targets: ["VitalsCore"]),
        .library(name: "WhoopClient", targets: ["WhoopClient"]),
        .library(name: "Storage", targets: ["Storage"]),
        .library(name: "HealthKitSource", targets: ["HealthKitSource"]),
        .library(name: "Ingestion", targets: ["Ingestion"]),
    ],
    targets: [
        .target(name: "VitalsCore"),
        .testTarget(name: "VitalsCoreTests", dependencies: ["VitalsCore"]),
        .target(name: "WhoopClient", dependencies: ["VitalsCore"]),
        .testTarget(name: "WhoopClientTests", dependencies: ["WhoopClient"]),
        .target(name: "Storage", dependencies: ["VitalsCore"]),
        .testTarget(name: "StorageTests", dependencies: ["Storage"]),
        .target(name: "HealthKitSource", dependencies: ["VitalsCore"]),
        .testTarget(name: "HealthKitSourceTests", dependencies: ["HealthKitSource"]),
        .target(name: "Ingestion", dependencies: ["VitalsCore", "WhoopClient", "Storage", "HealthKitSource"]),
        .testTarget(name: "IngestionTests", dependencies: ["Ingestion", "Storage"]),
    ]
)
```

创建 `Sources/Ingestion/SettlementTrigger.swift`：

```swift
import Foundation

/// 结算的触发来源。按优先级排列，但任意一个都能完成结算 —— 幂等保证重复无副作用。
///
/// 规格 11.4：放弃"每天早上一次"的时间语义，改为"当日首个 SCORED 出现即结算"。
public enum SettlementTrigger: String, Sendable, CaseIterable {
    /// WHOOP app 把睡眠写进 Apple Health 时唤醒。发生在其云端打分之后，是最强信号。
    case healthKitSleepObserver
    /// 用户打开 app 或点组件深链。
    case foreground
    /// 设备解锁后重跑 —— 锁定时 HealthKit 存储加密可能读不到。
    case protectedDataAvailable
    /// BGAppRefreshTask 兜底。系统不保证执行时间。
    case backgroundRefresh
}
```

创建 `Sources/Ingestion/SettlementResult.swift`：

```swift
import Foundation
import VitalsCore

public enum SettlementResult: Sendable, Equatable {
    /// 本次完成了结算。
    case settled(CycleID)
    /// 该周期已结算且来源未更新。
    case alreadySettled(CycleID)
    /// WHOOP 尚未打分。
    ///
    /// 注意 `nextAttempt` 为 nil **不**等于「已过截止」—— 按本编排器的调用顺序，
    /// 已过截止会先走 `.provisional` 分支，所以这里的 nil 只会是
    /// 「尚未过截止但下一次排程会越过截止线」那种情形。见 `RetrySchedule.nextAttempt`
    /// 的注释。这段窗口内不主动安排重试，等下一次触发自然重新进入结算即可。
    case pending(nextAttempt: Date?)
    /// 过了当地 14:00 仍未打分，用昨日行为项做了临时结算。
    case provisional(CycleID)
    /// 来源事后重算（用户编辑了睡眠），已覆盖。
    case corrected(CycleID)
    /// 还没有可结算的周期。
    case noData
    case needsReauthorization
    case rateLimited(retryAfter: TimeInterval)
}
```

创建 `Sources/Ingestion/DataQualityAssessor.swift`：

```swift
import Foundation
import Storage
import VitalsCore

/// 判定当日数据质量，供组件降级显示。
///
/// 规格 10.1：绝不显示旧值冒充今日值。
public enum DataQualityAssessor {
    /// 规格 4.4：当日 Apple 心率样本少于此数约等于佩戴 <10 小时。
    public static let minimumHeartSamples = 600

    public static func assess(
        hasScoredRecovery: Bool,
        hasMainSleep: Bool,
        appleHeartSampleCount: Int,
        labels: Set<ContextLabel>
    ) -> DataQuality {
        // 旅行日整体不可评估，优先于其他原因。
        if labels.contains(.travel) { return .unavailable }
        if !hasScoredRecovery { return .partial }
        if !hasMainSleep { return .partial }
        if appleHeartSampleCount < minimumHeartSamples { return .partial }
        return .complete
    }
}
```

创建 `Sources/Ingestion/SettlementCoordinator.swift`：

```swift
import Foundation
import os
import Storage
import VitalsCore

/// WHOOP 读取的抽象，便于测试。
public protocol WhoopReading: Sendable {
    func latestCycle() async throws -> CycleRecord?
    func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord?
    func sleeps(start: Date, end: Date?) async throws -> [SleepRecord]
}

/// 从 WhoopClient 的错误里只暴露编排器关心的三类。
public enum WhoopReadError: Error, Sendable, Equatable {
    case needsReauthorization
    case rateLimited(resetAfter: TimeInterval)
    case transient
}

/// HealthKit 侧的当日摘要。
public protocol HealthSummarising: Sendable {
    func appleHeartSampleCount(on day: Date) async throws -> Int
    func steps(in window: Range<Date>) async throws -> Double
}

/// 把四级触发收敛成一次幂等的结算。
public actor SettlementCoordinator {
    private let whoop: any WhoopReading
    private let store: VitalsStore
    private let health: any HealthSummarising
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let logger = Logger(subsystem: "com.longroad.app", category: "settlement")

    public init(
        whoop: any WhoopReading, store: VitalsStore, health: any HealthSummarising,
        now: @escaping @Sendable () -> Date, calendar: Calendar
    ) {
        self.whoop = whoop
        self.store = store
        self.health = health
        self.now = now
        self.calendar = calendar
    }

    public func settle(trigger: SettlementTrigger) async -> SettlementResult {
        do {
            return try await performSettlement(trigger: trigger)
        } catch let error as WhoopReadError {
            switch error {
            case .needsReauthorization:
                return .needsReauthorization
            case .rateLimited(let resetAfter):
                return .rateLimited(retryAfter: resetAfter)
            case .transient:
                logger.notice("本次拉取失败，等待下一个触发")
                return .noData
            }
        } catch {
            logger.error("结算失败：\(String(describing: error), privacy: .public)")
            return .noData
        }
    }

    // MARK: - 私有

    private func performSettlement(trigger: SettlementTrigger) async throws -> SettlementResult {
        let timestamp = now()

        guard let cycle = try await whoop.latestCycle() else { return .noData }
        _ = try await store.ingest(cycle: cycle, fetchedAt: timestamp)

        // 拉取覆盖编辑重算与 nap 的窗口：最近已 SCORED 的周期起始往前 48 小时。
        let windowStart = cycle.start.addingTimeInterval(-48 * 3600)
        let sleeps = try await whoop.sleeps(start: windowStart, end: nil)
        for sleepRecord in sleeps {
            _ = try await store.ingest(sleep: sleepRecord, fetchedAt: timestamp)
        }

        guard let window = DayBoundary.behaviorWindow(for: cycle, sleeps: sleeps) else {
            // 该周期还没有主睡眠：用户仍醒着，或数据尚未同步。规格 4.4 不插值。
            return .noData
        }
        guard let mainSleep = sleeps
            .filter({ $0.countsTowardNightlyTotal && $0.start >= window.upperBound })
            .min(by: { $0.start < $1.start }) else {
            return .noData
        }

        let recovery = try await whoop.recovery(forCycle: cycle.cycleID)
        if let recovery {
            _ = try await store.ingest(recovery: recovery, fetchedAt: timestamp)
        }

        let existing = try await store.latestSettlement()
        let isSameCycle = existing?.cycleID == cycle.cycleID.rawValue

        // 已结算且来源未更新：幂等返回。
        if let existing, isSameCycle, !existing.isProvisional {
            let sourceStamp = recovery?.updatedAt ?? existing.sourceUpdatedAt
            if sourceStamp <= existing.sourceUpdatedAt {
                return .alreadySettled(cycle.cycleID)
            }
            // 来源事后重算：作废下游状态并重新结算。
            try await store.invalidateDerivedState(fromCycleStart: cycle.start)
            try await writeSettlement(
                cycle: cycle, mainSleep: mainSleep, recovery: recovery,
                window: window, isProvisional: false, at: timestamp
            )
            try await logEvent(cycle: cycle, trigger: trigger, outcome: "corrected", at: timestamp)
            return .corrected(cycle.cycleID)
        }

        // 尚未打分：要么等，要么转临时结算。
        guard let recovery, recovery.scoreState.hasScore else {
            if RetrySchedule.hasPassedCutoff(
                sleepEnd: mainSleep.end, now: timestamp, calendar: calendar
            ) {
                try await writeSettlement(
                    cycle: cycle, mainSleep: mainSleep, recovery: recovery,
                    window: window, isProvisional: true, at: timestamp
                )
                try await logEvent(cycle: cycle, trigger: trigger, outcome: "provisional", at: timestamp)
                return .provisional(cycle.cycleID)
            }
            return .pending(nextAttempt: RetrySchedule.nextAttempt(
                sleepEnd: mainSleep.end, now: timestamp, calendar: calendar
            ))
        }

        try await writeSettlement(
            cycle: cycle, mainSleep: mainSleep, recovery: recovery,
            window: window, isProvisional: false, at: timestamp
        )
        try await logEvent(cycle: cycle, trigger: trigger, outcome: "settled", at: timestamp)
        return .settled(cycle.cycleID)
    }

    private func writeSettlement(
        cycle: CycleRecord, mainSleep: SleepRecord, recovery: RecoveryRecord?,
        window: Range<Date>, isProvisional: Bool, at timestamp: Date
    ) async throws {
        let heartSamples = (try? await health.appleHeartSampleCount(on: cycle.start)) ?? 0
        // 阶段 1 只判定标签中与拉取相关的两项；完整标签集合在阶段 2 接入统计量后补齐。
        let labels: Set<ContextLabel> = []
        let quality = DataQualityAssessor.assess(
            hasScoredRecovery: recovery?.scoreState.hasScore ?? false,
            hasMainSleep: true,
            appleHeartSampleCount: heartSamples,
            labels: labels
        )

        // 阶段 1 不计算年龄与微生命 —— 那是阶段 3 的 AgeEngine。
        // 这里只把结算骨架与数据质量落盘，让组件能显示"校准中"。
        try await store.upsertSettlement(DailySettlementSnapshot(
            cycleID: cycle.cycleID.rawValue,
            sleepID: mainSleep.sleepID.rawValue,
            sourceUpdatedAt: recovery?.updatedAt ?? cycle.updatedAt,
            settledAt: timestamp,
            microlives: 0, microlivesLower: 0, microlivesUpper: 0,
            baselineAgeLower: 0, baselineAgeUpper: 0,
            statusTier: 0, contextLabels: labels.map(\.rawValue).sorted(),
            headline: "校准中", advice: "",
            dataQuality: isProvisional ? .partial : quality,
            isProvisional: isProvisional
        ))
    }

    private func logEvent(
        cycle: CycleRecord, trigger: SettlementTrigger, outcome: String, at timestamp: Date
    ) async throws {
        let detail = try JSONSerialization.data(withJSONObject: [
            "trigger": trigger.rawValue,
            "outcome": outcome,
        ])
        try await store.appendEvent(
            cycleID: cycle.cycleID.rawValue, kind: "settlement",
            detail: detail, at: timestamp
        )
    }
}
```

还需要一个把 `WhoopAPI` 适配到 `WhoopReading` 的薄壳。创建 `Sources/Ingestion/WhoopAPIAdapter.swift`：

```swift
import Foundation
import VitalsCore
import WhoopClient

/// 把 `WhoopAPI` 的错误收敛成编排器关心的三类。
public struct WhoopAPIAdapter: WhoopReading {
    private let api: WhoopAPI

    public init(api: WhoopAPI) { self.api = api }

    public func latestCycle() async throws -> CycleRecord? {
        try await mapping { try await api.latestCycle() }
    }

    public func recovery(forCycle cycleID: CycleID) async throws -> RecoveryRecord? {
        try await mapping { try await api.recovery(forCycle: cycleID) }
    }

    public func sleeps(start: Date, end: Date?) async throws -> [SleepRecord] {
        try await mapping { try await api.sleeps(start: start, end: end) }
    }

    private func mapping<T>(_ body: () async throws -> T) async throws -> T {
        do {
            return try await body()
        } catch WhoopError.needsReauthorization {
            throw WhoopReadError.needsReauthorization
        } catch WhoopError.rateLimited(let resetAfter) {
            throw WhoopReadError.rateLimited(resetAfter: resetAfter)
        } catch {
            throw WhoopReadError.transient
        }
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter SettlementCoordinatorTests
swift test --filter DataQualityAssessorTests
```

期望：12 + 5 = 17 个测试全部 PASS。

- [ ] **Step 5: 提交**

```bash
git add Package.swift Sources/Ingestion Tests/IngestionTests
git commit -m "feat(ingestion): 四级触发的幂等结算编排器

放弃"每天早上一次"的时间语义，改为"当日首个 SCORED 出现即结算"。
四个触发源共享同一条幂等路径；过了当地 14:00 转临时结算，
SCORED 出现后覆盖；来源 updated_at 变化触发重算并作废下游状态。

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## Task 15：加密导出与实机验证记录

> **修正说明（执行后回填）。** 本任务的 Step 3 代码已被三轮修复取代，**不要照抄下面的代码块**，
> 以 `Sources/Storage/` 下的实际实现为准。三处是计划本身写错了：
>
> 1. **密钥派生原来写的是 HKDF，这是错的。** RFC 5869 §4 要求输入密钥材料本身高熵，
>    人选的口令不是。HKDF 派生一次约等于 4 次 SHA-256 压缩，对离线爆破几乎没有成本。
>    已改为 PBKDF2-HMAC-SHA256（CommonCrypto，无新依赖），生产默认 600_000 轮，
>    **迭代数写进文件头**以便日后随硬件上调，边界校验下沉进 `derivedKey` 本身。
> 2. **文件头原来不在认证范围内。** 已把 [版本+迭代数+盐+nonce] 共 49 字节作为 AAD 传入。
> 3. **导出原来漏了整张 `JournalTag` 表**，而它是全库唯一无法从原始观测重放的数据。
>    `Settlement` 也只导出了 15 个字段里的 5 个。均已补全。
>
> 另外本任务补做了两件计划里没有任务认领的事：`VitalsStoreLocation`（目录级排除 iCloud 备份，
> 落实阶段 1 的完成判据）、口令的 Unicode NFC 规范化（否则在 Mac 上设、在 iPhone 上输的
> 同一个口令会打不开备份）。

**Files:**
- Create: `Sources/Storage/VitalsExport.swift`
- Create: `Sources/Storage/ExportEnvelope.swift`
- Test: `Tests/StorageTests/ExportTests.swift`
- Create: `docs/field-validation.md`

**Interfaces:**
- Consumes: Task 8 的 `@Model`、Task 9 的 `VitalsStore`
- Produces:
  - `struct ExportEnvelope(schemaVersion:engineVersion:exportedAt:observations:settlements:events:)`，`Sendable, Codable`
  - `enum VitalsExport`，静态方法 `encrypt(_ envelope: ExportEnvelope, passphrase: String) throws -> Data` 与 `decrypt(_ data: Data, passphrase: String) throws -> ExportEnvelope`
  - `VitalsStore.exportEnvelope() throws -> ExportEnvelope`
  - `enum ExportError: Error, Sendable, Equatable` — `.wrongPassphrase` / `.corrupted` / `.unsupportedVersion(Int)`

**为什么需要：** 存储文件设了 `isExcludedFromBackup = true`（不让个人健康信息经 iCloud Backup 上云），所以加密 JSON 导出是**唯一**的备份与换机路径。多年纵向数据丢了就没有了。

- [ ] **Step 1: 写失败的测试**

创建 `Tests/StorageTests/ExportTests.swift`：

```swift
import Foundation
import Testing
import VitalsCore
@testable import Storage

@Suite("加密导出")
struct ExportTests {

    private func sampleEnvelope() -> ExportEnvelope {
        ExportEnvelope(
            schemaVersion: 1,
            engineVersion: VitalsSchema.engineVersion,
            exportedAt: Date(timeIntervalSince1970: 1_757_000_000),
            observations: [
                ExportEnvelope.Observation(
                    kind: "recovery", externalID: "93845",
                    payload: Data(#"{"hrv":61}"#.utf8),
                    observedAt: Date(timeIntervalSince1970: 100),
                    sourceUpdatedAt: Date(timeIntervalSince1970: 100)
                ),
            ],
            settlements: [],
            events: []
        )
    }

    @Test("加密再解密回到原样")
    func roundTrip() throws {
        let envelope = sampleEnvelope()
        let encrypted = try VitalsExport.encrypt(envelope, passphrase: "correct horse")
        let decrypted = try VitalsExport.decrypt(encrypted, passphrase: "correct horse")
        #expect(decrypted == envelope)
    }

    @Test("密文里看不到明文健康数据")
    func ciphertextHidesPlaintext() throws {
        let encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw")
        let asString = String(decoding: encrypted, as: UTF8.self)
        #expect(!asString.contains("93845"))
        #expect(!asString.contains("hrv"))
    }

    @Test("密码错误时抛出，不返回垃圾数据")
    func wrongPassphraseThrows() throws {
        let encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "right")
        #expect(throws: ExportError.wrongPassphrase) {
            _ = try VitalsExport.decrypt(encrypted, passphrase: "wrong")
        }
    }

    @Test("密文被篡改时抛出")
    func tamperedCiphertextThrows() throws {
        var encrypted = try VitalsExport.encrypt(sampleEnvelope(), passphrase: "pw")
        // 翻转末尾一个字节
        let lastIndex = encrypted.index(before: encrypted.endIndex)
        encrypted[lastIndex] ^= 0xFF
        #expect(throws: ExportError.wrongPassphrase) {
            _ = try VitalsExport.decrypt(encrypted, passphrase: "pw")
        }
    }

    @Test("每次加密的盐不同，同一内容产出不同密文")
    func saltIsRandom() throws {
        let envelope = sampleEnvelope()
        let a = try VitalsExport.encrypt(envelope, passphrase: "pw")
        let b = try VitalsExport.encrypt(envelope, passphrase: "pw")
        #expect(a != b)
        // 但都能解开
        #expect(try VitalsExport.decrypt(a, passphrase: "pw") == envelope)
        #expect(try VitalsExport.decrypt(b, passphrase: "pw") == envelope)
    }

    @Test("损坏的短数据抛 corrupted 而不是崩")
    func corruptedDataThrows() throws {
        #expect(throws: ExportError.corrupted) {
            _ = try VitalsExport.decrypt(Data([0x01, 0x02]), passphrase: "pw")
        }
    }

    @Test("从 store 导出包含已落盘的观测与结算")
    func exportFromStore() async throws {
        let store = VitalsStore(modelContainer: try VitalsSchema.container(inMemory: true))
        _ = try await store.ingest(
            recovery: RecoveryRecord(
                cycleID: CycleID("1"), sleepID: SleepID("s1"),
                scoreState: .scored, userCalibrating: false,
                restingHeartRate: 52, hrvRMSSD: 61,
                spo2Percentage: 96, skinTempCelsius: 33.2,
                updatedAt: Date(timeIntervalSince1970: 100)
            ),
            fetchedAt: Date(timeIntervalSince1970: 200)
        )
        try await store.appendEvent(
            cycleID: "1", kind: "settlement", detail: Data(),
            at: Date(timeIntervalSince1970: 300)
        )

        let envelope = try await store.exportEnvelope()
        #expect(envelope.observations.count == 1)
        #expect(envelope.events.count == 1)
        #expect(envelope.schemaVersion == 1)
    }
}
```

- [ ] **Step 2: 跑测试确认失败**

```bash
swift test --filter ExportTests
```

期望：编译失败，`cannot find 'VitalsExport' in scope`。

- [ ] **Step 3: 写最小实现**

创建 `Sources/Storage/ExportEnvelope.swift`：

```swift
import Foundation

/// 导出的载荷。版本号让未来的导入器能判断兼容性。
public struct ExportEnvelope: Sendable, Codable, Equatable {
    public struct Observation: Sendable, Codable, Equatable {
        public let kind: String
        public let externalID: String
        public let payload: Data
        public let observedAt: Date
        public let sourceUpdatedAt: Date

        public init(
            kind: String, externalID: String, payload: Data,
            observedAt: Date, sourceUpdatedAt: Date
        ) {
            self.kind = kind
            self.externalID = externalID
            self.payload = payload
            self.observedAt = observedAt
            self.sourceUpdatedAt = sourceUpdatedAt
        }
    }

    public struct Settlement: Sendable, Codable, Equatable {
        public let cycleID: String
        public let settledAt: Date
        public let microlives: Double
        public let dataQuality: String
        public let isProvisional: Bool

        public init(
            cycleID: String, settledAt: Date, microlives: Double,
            dataQuality: String, isProvisional: Bool
        ) {
            self.cycleID = cycleID
            self.settledAt = settledAt
            self.microlives = microlives
            self.dataQuality = dataQuality
            self.isProvisional = isProvisional
        }
    }

    public struct Event: Sendable, Codable, Equatable {
        public let recordedAt: Date
        public let cycleID: String
        public let kind: String
        public let detail: Data

        public init(recordedAt: Date, cycleID: String, kind: String, detail: Data) {
            self.recordedAt = recordedAt
            self.cycleID = cycleID
            self.kind = kind
            self.detail = detail
        }
    }

    public let schemaVersion: Int
    public let engineVersion: String
    public let exportedAt: Date
    public let observations: [Observation]
    public let settlements: [Settlement]
    public let events: [Event]

    public init(
        schemaVersion: Int, engineVersion: String, exportedAt: Date,
        observations: [Observation], settlements: [Settlement], events: [Event]
    ) {
        self.schemaVersion = schemaVersion
        self.engineVersion = engineVersion
        self.exportedAt = exportedAt
        self.observations = observations
        self.settlements = settlements
        self.events = events
    }
}

public enum ExportError: Error, Sendable, Equatable {
    /// 密码错误，或密文被篡改 —— AES-GCM 无法区分这两者，这是设计使然。
    case wrongPassphrase
    case corrupted
    case unsupportedVersion(Int)
}
```

创建 `Sources/Storage/VitalsExport.swift`：

```swift
import CryptoKit
import Foundation
import SwiftData

/// 加密导出。
///
/// 存储文件设了 `isExcludedFromBackup`，所以这是唯一的备份与换机路径。
/// 用 AES-GCM：它同时提供机密性与完整性，密文被改会解密失败而不是静默返回垃圾。
public enum VitalsExport {
    /// 文件格式版本。
    public static let formatVersion: UInt8 = 1
    private static let saltLength = 32
    private static let nonceLength = 12
    /// 【已修正】原计划的 HKDF info 串已废弃，PBKDF2 不需要它。

    /// 【已修正】实际布局：[1 字节版本][4 字节迭代数，大端][32 字节盐][12 字节 nonce][密文 + 16 字节 tag]
    /// 头部 49 字节整体作为 AES-GCM 的 AAD 传入。
    public static func encrypt(_ envelope: ExportEnvelope, passphrase: String) throws -> Data {
        let plaintext = try JSONEncoder().encode(envelope)
        var salt = Data(count: saltLength)
        let status = salt.withUnsafeMutableBytes { buffer -> Int32 in
            guard let base = buffer.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, saltLength, base)
        }
        guard status == errSecSuccess else { throw ExportError.corrupted }

        let key = derivedKey(passphrase: passphrase, salt: salt)
        let nonce = try AES.GCM.Nonce(data: randomBytes(nonceLength))
        let sealed = try AES.GCM.seal(plaintext, using: key, nonce: nonce)

        var output = Data([formatVersion])
        output.append(salt)
        output.append(Data(nonce))
        output.append(sealed.ciphertext)
        output.append(sealed.tag)
        return output
    }

    public static func decrypt(_ data: Data, passphrase: String) throws -> ExportEnvelope {
        let headerLength = 1 + saltLength + nonceLength
        // 至少要有头部加 16 字节 tag。
        guard data.count > headerLength + 16 else { throw ExportError.corrupted }
        guard data[data.startIndex] == formatVersion else {
            throw ExportError.unsupportedVersion(Int(data[data.startIndex]))
        }

        let saltRange = data.index(data.startIndex, offsetBy: 1)..<data.index(data.startIndex, offsetBy: 1 + saltLength)
        let nonceRange = saltRange.upperBound..<data.index(saltRange.upperBound, offsetBy: nonceLength)
        let bodyRange = nonceRange.upperBound..<data.endIndex
        let tagStart = data.index(data.endIndex, offsetBy: -16)

        let salt = Data(data[saltRange])
        let key = derivedKey(passphrase: passphrase, salt: salt)

        do {
            let box = try AES.GCM.SealedBox(
                nonce: AES.GCM.Nonce(data: data[nonceRange]),
                ciphertext: data[bodyRange.lowerBound..<tagStart],
                tag: data[tagStart...]
            )
            let plaintext = try AES.GCM.open(box, using: key)
            return try JSONDecoder().decode(ExportEnvelope.self, from: plaintext)
        } catch is DecodingError {
            throw ExportError.corrupted
        } catch {
            // AES-GCM 无法区分"密码错"与"被篡改"，两者都归为 wrongPassphrase。
            throw ExportError.wrongPassphrase
        }
    }

    // 【已修正】原计划此处用 HKDF，是错的（见本任务顶部的修正说明）。
    // 实际实现为 PBKDF2-HMAC-SHA256，且边界校验在函数内部，口令先做 NFC 规范化。
    static func derivedKey(passphrase: String, salt: Data, iterations: UInt32) throws -> SymmetricKey {
        guard iterations > 0, iterations <= maxIterations else {
            throw ExportError.invalidIterations
        }
        let passwordBytes = Array(passphrase.precomposedStringWithCanonicalMapping.utf8)
        let saltBytes = Array(salt)
        var derived = [UInt8](repeating: 0, count: 32)
        let status = CCKeyDerivationPBKDF(
            CCPBKDFAlgorithm(kCCPBKDF2),
            passwordBytes, passwordBytes.count,
            saltBytes, saltBytes.count,
            CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
            iterations,
            &derived, derived.count
        )
        // 绝不能丢掉这个状态：失败时 CommonCrypto 不碰 `derived`，它保持全零，
        // 会被包成一把看起来正常、实际全零的密钥 —— 静默的弱密钥比抛错危险得多。
        guard status == kCCSuccess else { throw ExportError.keyDerivationFailed }
        return SymmetricKey(data: derived)
    }

    private static func randomBytes(_ count: Int) throws -> Data {
        var bytes = Data(count: count)
        let status = bytes.withUnsafeMutableBytes { buffer -> Int32 in
            guard let base = buffer.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, count, base)
        }
        guard status == errSecSuccess else { throw ExportError.corrupted }
        return bytes
    }
}

extension VitalsStore {
    /// 把全库导成可加密的载荷。
    public func exportEnvelope() throws -> ExportEnvelope {
        let observations = try modelContext.fetch(
            FetchDescriptor<RawObservation>(sortBy: [SortDescriptor(\.observedAt)])
        ).map {
            ExportEnvelope.Observation(
                kind: $0.kind, externalID: $0.externalID, payload: $0.payload,
                observedAt: $0.observedAt, sourceUpdatedAt: $0.sourceUpdatedAt
            )
        }
        let settlements = try modelContext.fetch(
            FetchDescriptor<DailySettlement>(sortBy: [SortDescriptor(\.settledAt)])
        ).map {
            ExportEnvelope.Settlement(
                cycleID: $0.cycleID, settledAt: $0.settledAt,
                microlives: $0.microlives, dataQuality: $0.dataQuality,
                isProvisional: $0.isProvisional
            )
        }
        let events = try modelContext.fetch(
            FetchDescriptor<EventLogEntry>(sortBy: [SortDescriptor(\.recordedAt)])
        ).map {
            ExportEnvelope.Event(
                recordedAt: $0.recordedAt, cycleID: $0.cycleID,
                kind: $0.kind, detail: $0.detail
            )
        }
        return ExportEnvelope(
            schemaVersion: 1, engineVersion: VitalsSchema.engineVersion,
            exportedAt: Date(),
            observations: observations, settlements: settlements, events: events
        )
    }
}
```

- [ ] **Step 4: 跑测试确认通过**

```bash
swift test --filter ExportTests
```

期望：7 个测试全部 PASS。

- [ ] **Step 5: 建立实机验证记录并跑完整回路**

创建 `docs/field-validation.md`：

```markdown
# 实机验证记录

规格第 18 节的清单。每项做完后把结果写在这里 —— 这些数字会回头改动规格里的
参数（重试间隔、CUSUM 的 AR(1) 系数、后台交付频率），所以必须留痕。

## 1. WHOOP 令牌端点是否接受纯 PKCE

命令：

    export WHOOP_CLIENT_ID=...
    export WHOOP_REDIRECT_URI="dualvitals://whoop/callback"
    python3 tools/whoop_probe.py pkce-test

- 日期：
- (a) 无 secret 的授权码交换：状态码 ___，响应体 ___
- (b) 无 secret 的 refresh：状态码 ___，响应体 ___
- (c) 同一 refresh_token 连用两次：第二次状态码 ___
- 结论：□ 可以去掉 secret　□ 必须保留 secret

## 2. Developer Dashboard 的公共客户端申请

- 提交日期：
- 回复日期：
- 结果：

## 3. 起床到 SCORED 的延迟分布

命令：

    python3 tools/whoop_probe.py poll 5    # 连续 ≥10 天
    python3 tools/whoop_probe.py summarize

- 观察天数：
- 中位延迟：___ 分钟
- p90 延迟：___ 分钟
- 是否观察到 PENDING_SCORE 阶段：□ 是　□ 否（直接从 404 跳到 SCORED）
- 手动编辑睡眠的那 2 到 3 天，`updated_at` 变化延迟：___
- 据此修订 `RetrySchedule` 的三档间隔：

## 4. 夜间静息心率残差的 AR(1) 系数

- 样本夜数：
- 估计的 φ：
- 用于阶段 2 的 CUSUM 阈值模拟校准。

## 5. Apple HRV 类型的采样时段与含义

真机读 `heartRateVariabilityRMSSD` 与 `heartRateVariabilitySDNN` 各 7 天。

- RMSSD 样本数/天：
- 样本时间分布（日间/夜间）：
- 与心率 app 显示值的对照：
- 结论：RMSSD 是否等于 Recovery HRV：

## 6. HealthKit 后台交付

带 background-delivery entitlement 的测试 app 跑 ≥7 天。

- WHOOP 写入 Health 睡眠的时刻（相对起床）：
- 观察者被唤醒的时刻：
- 锁定状态下能否读到：□ 能　□ 不能
- `sleepAnalysis` 的 `.immediate` 是否生效：□ 是　□ 否（实际频率 ___）

## 7. WHOOP 数据导出的 CSV 列头

- `journal_entries.csv` 实际列头：
- 与规格假设（Cycle start time / Cycle end time / Cycle timezone / Question text / Answered yes / Notes）是否一致：

## 8. 皮温的夜间个体内标准差

- 观察夜数：
- 个体内 SD：___ °C
- 对卧室温度的敏感度（若可观察）：
```

跑完整回路确认全绿：

```bash
swift test
xcodebuild test -scheme DualVitalsKit-Package -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

期望：全部 PASS。阶段 1 的测试总数为 **192** 个（计划原写 156，是估算值，以实测为准）。

- [ ] **Step 6: 提交**

```bash
git add Sources/Storage Tests/StorageTests docs/field-validation.md
git commit -m "feat(storage): AES-GCM 加密导出与实机验证记录

存储文件排除 iCloud 备份，所以加密导出是唯一的换机路径。
AES-GCM 同时保完整性：密文被改会解密失败而不是静默返回垃圾。

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
```

---

## 阶段 1 完成判据

全部勾完后，下列事实应当成立：

- [ ] `swift test` 全绿，`xcodebuild test` 在模拟器上全绿。
- [ ] 从设置页粘贴 WHOOP 凭据后能走完授权，令牌进 Keychain。
- [ ] 四个触发源任意一个都能完成当日结算，重复触发不产生第二条记录。
- [ ] 用户在 WHOOP app 里编辑睡眠后，下次触发会重算并标记已修正。
- [ ] HealthKit 的步数查询不受 WHOOP 整批写入污染。
- [ ] 存储落在 App Group 容器，CloudKit 关闭，文件排除 iCloud 备份。
- [ ] 能导出一份加密 JSON 并成功解回。
- [ ] `docs/field-validation.md` 的八项至少完成第 1 与第 3 项 —— 它们会改动阶段 2 的参数。

**不属于阶段 1：** 年龄与微生命的计算（阶段 3 的 `AgeEngine`）、状态模型与检测器（阶段 2 的 `ModelEngine`）、动作与实验（阶段 4）、任何 UI。阶段 1 的结算只写骨架与数据质量，组件此时显示"校准中"是正确行为。
