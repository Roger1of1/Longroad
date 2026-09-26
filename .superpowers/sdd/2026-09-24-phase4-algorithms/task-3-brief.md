## Task 3：公共假日——静态表、休息日判定、WEEKEND 与工作日二值项（ModelEngine 2.4.0）

**目标**：规格 5.2「WEEKEND = 周五、周六夜及公共假日」与 5.1「工作日 / 非工作日二值项」同源于一张按地区的静态休息日表（不联网）；`ContextLabel.weekend` 注释声称的公共假日从此成真。

**Files**
- `Sources/VitalsCore/HolidayCalendar.swift`（新）、`Sources/VitalsCore/Resources/Holidays.json`（新）、`Package.swift`（VitalsCore 加 `resources: [.process("Resources")]`）
- `Sources/VitalsCore/ContextLabeler.swift`（`LabelInputs.nextDayIsRestDay`；`isWeekend` 改判）、`ContextLabel.swift`（注释）
- `Sources/ModelEngine/FeatureRow.swift`（`isWorkday`）、`CovariateBuilder.swift`（`workdayIndicator` 读它）、`ModelEngine.swift`（2.4.0）
- `Sources/Ingestion/HolidayRegion.swift`（新）、`FeatureRowBuilder.swift`、`ContextLabelSequencer.swift`、`FeatureRowDigest.swift`（域 v2）、`EngineService.swift`（取日历、落 degraded）

**Interfaces**

Consumes：`FeatureRow.nightAnchorDate(calendar:)`、`Calendar.deterministic(offset:)`、`LifeTableRegion.resolve(settings:locale:available:)`、`ProfileSettings.lifeTableRegion`、`VitalsStore.latestDegradationReason(key:)`。

Produces：
```swift
// VitalsCore
public enum DayKind: String, Sendable, Codable { case workday, restDay }
public struct HolidaySource: Sendable, Equatable, Codable {
    public let title: String        // 如「国务院办公厅关于 2026 年部分节假日安排的通知」
    public let url: String
    public let retrievedOn: String  // "yyyy-MM-dd"
}
public struct HolidayCalendar: Sendable, Equatable, Codable {
    public let region: String
    public let coveredYears: [Int]                 // 升序；表只对这些年份负责
    public let restDays: Set<String>              // "yyyy-MM-dd"，当地日历日（法定假日，含落在工作日的补休）
    public let makeUpWorkdays: Set<String>        // 调休上班的周末日
    public let sources: [HolidaySource]
    public init(region: String, coveredYears: [Int], restDays: Set<String>, makeUpWorkdays: Set<String>, sources: [HolidaySource])
    /// weekday：Gregorian，1 = 周日 … 7 = 周六。
    public func dayKind(year: Int, month: Int, day: Int, weekday: Int) -> (kind: DayKind, covered: Bool)
    public func dayKind(of date: Date, calendar: Calendar) -> (kind: DayKind, covered: Bool)
    public static let weekdayOnly: HolidayCalendar       // region "WORLD"，空表：周六日休息
    public static let bundledRegions: [String]            // ["CN", "GB", "JP", "US"]
    public static func bundled(region: String) throws -> HolidayCalendar   // Bundle.module 的 Holidays.json
}
extension LabelInputs { public let nextDayIsRestDay: Bool? }   // init 末尾参数，缺省 nil = 旧规则

// ModelEngine
extension FeatureRow { public let isWorkday: Bool? }   // memberwise init 末尾参数缺省 nil = 旧规则（夜锚点日为周一至周五）

// Ingestion
public enum HolidayRegion {
    /// 与 LifeTableRegion 同一解析链（设置页 > Locale.region > WORLD），可用集合 = HolidayCalendar.bundledRegions。
    public static func resolve(settings: ProfileSettings, locale: Locale) -> String
    public static func calendar(settings: ProfileSettings, locale: Locale) -> HolidayCalendar   // 解不出或资源坏 → .weekdayOnly
}
extension FeatureRowBuilder { /* rows(...) 两个重载末尾加 */ holidays: HolidayCalendar = .weekdayOnly }
extension ContextLabelSequencer { /* labels(...) 两个重载末尾加 */ holidays: HolidayCalendar = .weekdayOnly }
extension EngineService { /* init 末尾加 */ holidays: @escaping @Sendable () -> HolidayCalendar = { .weekdayOnly } }
```

**规则**
- 夜锚点日 D = `nightAnchorDate`（`cycleStart − 12 h` 的当地日，周期自己的偏移）。
- `dayKind` 优先级：`makeUpWorkdays` → 工作日；`restDays` → 休息日；周六日 → 休息日；否则工作日。年份不在 `coveredYears` → 只判星期，`covered == false`。
- **WEEKEND(夜 D) ⇔ D + 1 是休息日**；**工作日二值项(行 t) = D 是工作日 ? 1 : 0**。在 `.weekdayOnly` 下：D + 1 ∈ {六, 日} ⇔ D ∈ {五, 六}，D 为工作日 ⇔ 周一至周五——与 2.3.0 逐日相同（测试钉住）。
- 这条规则的推论（写进 `ContextLabel.weekend` 注释）：假期前夜打标签；假期最后一夜（次日上班）不打，与周日夜一致；调休上班的周六之前的周五夜不打。
- 区域是**居住地**：旅行不换表（旅行已有 TRAVEL）。
- 表内容：实现者**逐条抄录官方原文，不凭记忆**，每个区域每年一条 `HolidaySource`：CN 国务院办公厅年度节假日安排通知（假期日 + 调休上班日）；JP 内閣府「国民の祝日」（含振替休日、国民の休日）；GB gov.uk bank holidays（England and Wales）；US OPM federal holidays（按 observed 日）。覆盖 2024–2026；2027 年的已发布则一并收。表更新是发布任务：当年 12 月 1 日后仍不覆盖次年即落 degraded。
- degraded：某行的 D 年份不在表内且区域 ≠ WORLD → `holiday.yearNotCovered`，reason `"CN:2027"`，每个 (区域, 年) 一条（先查 `latestDegradationReason`）。
- 2.4.0；摘要域 v2（`isWorkday` 入摘要）。

**测试清单**（判定逻辑用手工构造的 `HolidayCalendar` 夹具，不依赖真实日期；只有最后两条读内置表）
- `调休上班的周六是工作日`
- `落在周三的法定假日是休息日`
- `表外年份退回只判星期且 covered == false`
- `weekdayOnly 与旧规则逐日一致`（连续两年的每一天：WEEKEND 与二值项）
- `假期前夜打 WEEKEND`
- `假期最后一夜不打 WEEKEND`
- `调休上班日前夜不打 WEEKEND`
- `凌晨 00:30 入睡归前一夜判定`
- `工作日二值项：假日为 0、调休周六为 1`
- `FeatureRow.isWorkday == nil 时二值项与 2.3.0 相同`
- `区域解析与 LifeTableRegion 同链；不在表内的区域回退 weekdayOnly`
- `表外年份每个 (区域, 年) 只落一条 degraded`
- `引擎 2.4.0 在 weekdayOnly 行上与 isWorkday == nil 行逐位相同`（整段 replay 对拍）
- `摘要覆盖 isWorkday`（`Mirror` 覆盖测试随字段更新；域前缀为 v2）
- `内置表：四个区域都有来源与覆盖年份，可解码`
- `内置表自洽：同一日期不同时在两个集合；日期都在覆盖年份内；CN 每年休息日（含周末）落在 [110, 125]`

**变异验证**
1. `isWeekend` 判 D 而不是 D + 1 → 「假期前夜」「最后一夜」红。
2. 忽略 `makeUpWorkdays` → 两条调休测试红。

**提交信息**：`feat(calendar): 公共假日静态表——按地区的休息日与调休，WEEKEND 改为「次日休息」、工作日二值项同源（ModelEngine 2.4.0）`

---

