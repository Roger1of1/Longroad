## Task 1：Xcode 工程、app 与 widget target、组合根、档案与 seed、实机清单

**目标**：用 xcodegen 生成含 app 与 widget extension 的工程，接上 `EngineService` 的组合根（`UserProfile` 从 HealthKit 读并量化到整年、seed 持久化一次），把实机验证新项写进清单。

**选型与理由**：**xcodegen（`project.yml`）**，不用 SPM 可执行 target。SPM 可执行 target 产不出 iOS app bundle，更装不下 widget extension、Live Activity、App Intents 的 extension point、HealthKit / App Group / Background Modes 的 entitlements 与 `NSSupportsLiveActivities` 等 Info.plist 键。xcodegen 把这些全部声明在 `project.yml` 里，`.xcodeproj` 是生成物（进 `.gitignore`），`pbxproj` 永远不手改。生成命令写进 `tools/generate-project.sh`。

**Files**
- `project.yml`、`tools/generate-project.sh`、`.gitignore`（加 `DualVitals.xcodeproj/`）
- `App/DualVitalsApp.swift`、`App/AppEnvironment.swift`、`App/Info.plist`、`App/DualVitals.entitlements`
- `Widget/DualVitalsWidgetBundle.swift`（占位 widget，Task 14 填）、`Widget/Info.plist`、`Widget/DualVitalsWidget.entitlements`
- `Package.swift`：新增 target `AgeEngine`（deps VitalsCore, ModelEngine）、`SceneEngine`（VitalsCore）、`FocusSession`（VitalsCore）、`SceneRendering`（SceneEngine, VitalsCore）、`AppCore`（Ingestion, AgeEngine, SceneEngine, FocusSession, Storage, HealthKitSource）及各自测试 target；`platforms` 若 `xcodebuild -version` ≥ 27 则改回 `.iOS(.v27)` 并去掉阶段 1 Task 11 的 `#available` 门控，否则保留并在 `project.yml` 用相同值
- `Sources/Ingestion/UserProfileBuilder.swift`、`Sources/Ingestion/ProfileSettings.swift`、`Sources/Ingestion/EngineSeed.swift`
- `Sources/HealthKitSource/HealthProfileReading.swift`、`Sources/HealthKitSource/HealthKitProfileReader.swift`
- `docs/field-validation.md`（第 0 项补"开放周期 updated_at"，新增第 12–15 项）

**Interfaces**

Consumes：`UserProfile.init(sex:ageYears:isRegularlyTrained:menstrualCycleLengthDays:)`、`Sex`（ModelEngine）；`EngineService.init(store:profile:seed:now:engine:)`；`SettlementCoordinator.init(whoop:store:health:engine:now:calendar:)`；`VitalsSchema.container(at:)`、`VitalsStoreLocation.appGroupContainerURL(identifier:)`、`prepareStoreDirectory(inContainer:)`、`excludeFromBackup(at:)`（Storage）。

Produces：
```swift
// HealthKitSource
public protocol HealthProfileReading: Sendable {
    func biologicalSex() throws -> Sex?                 // ModelEngine.Sex；HealthKit .notSet / .other → nil
    func dateOfBirthComponents() throws -> DateComponents?
    func menstrualCycleLengthDays(lookbackDays: Int) async throws -> Double?   // 最近 lookbackDays 内 ≥2 次经期起点的中位间隔；不足 nil
}
public struct HealthKitProfileReader: HealthProfileReading { public init(store: HKHealthStore) }

// Ingestion
public struct ProfileSettings: Sendable, Equatable, Codable {
    public var isRegularlyTrained: Bool
    public var lifeTableRegion: String                  // ISO 3166-1 alpha-2，默认 "CN"
    public var vo2MaxCalibration: Double?               // 实验室/跑步测试值（mL/kg/min），nil = 未校准
    public var sleepRHRReferenceOverride: Double?       // 规格 16 第 4 条：可调参照点
    public init(isRegularlyTrained: Bool = false, lifeTableRegion: String = "CN", vo2MaxCalibration: Double? = nil, sleepRHRReferenceOverride: Double? = nil)
    public static func load(from defaults: UserDefaults) -> ProfileSettings
    public func save(to defaults: UserDefaults)
}
public enum UserProfileBuilder {
    /// 完整岁数（floor），生日当天翻新；`date` 按 `calendar` 的时区取当地日。dob 缺年份 → nil。
    public static func ageYears(dateOfBirth: DateComponents, on date: Date, calendar: Calendar) -> Int?
    /// sex 或 dob 缺失 → nil（组合根显示"请在健康 app 设置生日与性别"）。ageYears 传 Double(整年)。
    public static func profile(sex: Sex?, dateOfBirth: DateComponents?, settings: ProfileSettings, menstrualCycleLengthDays: Double?, on date: Date, calendar: Calendar) -> UserProfile?
}
public enum EngineSeed {
    public static let defaultsKey = "engine.seed"       // 存十进制字符串，UInt64 全域
    /// 已有则原样返回；没有则用 `generator()` 生成一次并写入。
    public static func loadOrCreate(defaults: UserDefaults, generator: () -> UInt64) -> UInt64
}

// App target
@Observable @MainActor final class AppEnvironment {
    let store: VitalsStore; let health: HealthKitSource
    private(set) var profile: UserProfile?
    private(set) var engine: EngineService?             // profile 变化时重建（EngineService.profile 是 let）
    private(set) var coordinator: SettlementCoordinator?
    func bootstrap() async                              // 读档案 → 建引擎与编排器；档案缺失时保持 nil 并置 needsProfile
    var needsProfile: Bool
}
```

**核心规则**
- `ageYears` 量化到整年：`floor`，只在生日当天变化；一年最多触发一次 `snapshot.profile != profile` 的全量重放（可接受，注释写明）。
- `project.yml`：两个 target；app 的 capabilities：HealthKit（含 background delivery entitlement）、App Groups、Background Modes（fetch, processing）、`NSSupportsLiveActivities = YES`、`NSHealthShareUsageDescription`、`BGTaskSchedulerPermittedIdentifiers = [com.thinkspace.dualvitals.refresh]`；widget：App Groups、`NSExtensionPointIdentifier = com.apple.widgetkit-extension`。两 target 的 `MARKETING_VERSION` 与包版本同步由脚本注入。
- `AppEnvironment.bootstrap()`：`VitalsStoreLocation` 三步（容器 URL → 目录 → 排除备份）→ `VitalsSchema.container(at:)` → 写 schema 标记（Task 10 的 `writeSchemaMarker`，本任务先留 TODO 占位调用点）→ 读档案 → 建 `EngineService` / `SettlementCoordinator`。
- `menstrualCycleLengthDays`：≥2 次经期起点、中位间隔在 [20, 45] 天之外归 nil（承接清单第三节第 1 条一并处理）。
- 本任务 app 屏只有一个占位 `Text`；widget 只有占位视图。目的是能装机、能跑实机清单。

**测试清单**（Ingestion / HealthKitSource 测试 target；app target 本任务无测试）
- `整年量化在生日前一天与当天分别得到 N−1 与 N` — 钉 floor 与翻新日。
- `整年量化按日历时区取当地日` — UTC 与 +8 在生日前后跨日时结果不同。
- `缺年份的生日返回 nil` — dob 只有月日时不猜。
- `档案缺性别或生日时返回 nil` — 组合根不用默认值冒充。
- `档案的 ageYears 是整数值` — `ageYears == ageYears.rounded(.down)`。
- `周期长度越界归 nil` — 15 天与 60 天都归 nil，28 保留。
- `seed 首次生成后再次读取原样返回` — generator 只被调用一次。
- `seed 以十进制字符串存储且 UInt64.max 往返无损` — Int64 溢出陷阱。
- `ProfileSettings 默认值与往返` — Codable 往返 `==`。
- `HealthProfileReader 把 notSet 性别映射为 nil` — 在 HealthKit 可用平台上编译门控内测。

**变异验证**
1. 把 `ageYears` 的 `floor` 改成四舍五入 → "生日前一天"测试必须红。
2. 让 `loadOrCreate` 每次都调用 `generator()` → "只调用一次"测试必须红。

**提交信息**：`build: xcodegen 工程、app 与 widget target、组合根（档案整年量化、seed 持久化）、实机清单新增四项`

---

