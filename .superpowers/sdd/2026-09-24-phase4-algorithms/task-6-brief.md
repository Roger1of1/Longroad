## Task 6：跨源静息心率一致性与「设备不一致」

**目标**：规格 4.4「每周跨源一致性检查：28 日窗内 Apple 日间 RHR 均值减 WHOOP 睡眠 RHR 均值应落在 [0, +10] bpm；连续 14 天越界则标记设备不一致，抑制 RHR 相关通知」、规格 12「跨源不一致 → 抑制 RHR 相关通知」。

**裁定**
- **日间 RHR 取法**：`AppleDailyRecord` 所属白天窗起点（主睡眠 `end`）所在当地日 D 的 Apple Watch 来源 `restingHeartRate` 终值，走现有 `RestingHeartRateReader.finalValue`（次日 04:00 前 nil）。**不用锚定查询**：规格 4.2 要 `HKAnchoredObjectQuery` 是为增量同步处理删除；这里是定稿后的一次性样本查询，HealthKit 已把被替换的估计删掉，`deleted` 传空集即可。
- **无状态判定**：取最近 14 个日历日，全部有 D_d 且全部越出 [0, 10] → 不一致；否则一致。任一天 D_d 缺失即打断（对「抑制通知」保守）；回到带内一天即解除（28 日均值平滑，抖动有限）。
- **频率**：每次引擎运行都算（41 天数据，微秒级），比规格的「每周」更勤，判定不变；事件只在状态翻转或每个 ISO 周第一次运行时落（规格要的每周审计痕迹）。
- 日间 RHR **不进 `FeatureRow`、不进引擎**；「只确认不触发」的急性旁证不做（见承接判断表）。
- 设置页提示属 UI，不做；状态通过事件与 `EngineService.latestCrossSourceStatus()` 可读。

**Files**
- `Sources/VitalsCore/AppleDailyRecord.swift`（字段）
- `Sources/HealthKitSource/HealthKitSource.swift`（`appleDaily` 多取一项；私有 `finalRestingHeartRate(on:now:)`）
- `Sources/Ingestion/CrossSourceRHRCheck.swift`（新）、`EngineService.swift`（运行后算状态、落事件）

**Interfaces**

Consumes：`RestingHeartRateReader.finalValue(for:samples:deleted:now:calendar:)`、`HealthQuerying.samples(quantity:from:to:allowedSources:)`、`HealthQuantity.restingHeartRate`、`FeatureRow.{sleepRHR, isDetectorEligible, nightAnchorDate(calendar:)}`、`WeekIndex.index(of:calendar:)`。

Produces：
```swift
// VitalsCore
extension AppleDailyRecord { public let restingHeartRate: Double? }   // init 末尾缺省 nil；合成 Codable 缺键 nil；hasSameMeasurements 纳入
// Ingestion
public struct CrossSourceRHRDay: Sendable, Equatable, Codable {
    public let date: String          // "yyyy-MM-dd"，夜锚点日
    public let apple: Double?        // 该日白天的 Apple 日间 RHR 终值
    public let whoop: Double?        // 该夜睡眠 RHR，仅 isDetectorEligible
}
public struct CrossSourceRHRStatus: Sendable, Equatable, Codable {
    public let latestDate: String?
    public let recentDifferences: [Double?]   // 最近 14 个日历日的 D_d，时间顺序
    public let isInconsistent: Bool
}
public enum CrossSourceRHRCheck {
    public static let windowDays = 28
    public static let minimumPerSource = 14
    public static let runDays = 14
    public static let expectedDifference: ClosedRange<Double> = 0...10   // 规格 4.4；Fenland 坐位 − 睡眠 ≈ +10.7，区间是人群猜测，进校准清单
    public static let eventKind = "crossSourceRHR"
    /// 按日历日连续展开（没有行的日两边都 nil；占位行两边都 nil）。
    public static func days(rows: [FeatureRow], appleDailies: [CycleID: AppleDailyRecord]) -> [CrossSourceRHRDay]
    public static func evaluate(days: [CrossSourceRHRDay]) -> CrossSourceRHRStatus
}
extension EngineService { public func latestCrossSourceStatus() -> CrossSourceRHRStatus? }
```

**公式**：D_d = mean{apple over [d−27, d]} − mean{whoop over [d−27, d]}，两源各需 ≥ 14 个值，否则 nil。

**测试清单**
- `终值：次日 04:00 前为 nil，之后取当日最晚样本`
- `只取 Apple Watch 来源，com.whoop.iphone 写入的 RHR 被排除`
- `appleDaily 带上 restingHeartRate；旧 JSON 解码为 nil`
- `hasSameMeasurements 把 RHR 变化算作变化`
- `days：校准夜与未打分夜的 WHOOP 值为 nil；占位行两边 nil；日历日连续`
- `D_d 需要两源各 ≥ 14 个值`
- `14 天全部越界 → 不一致`
- `13 天越界 + 1 天带内 → 一致`
- `中间一天 D 缺失打断连续 → 一致`
- `回到带内一天立即解除`
- `0 与 10 本身算带内`
- `EngineService：每次运行给状态；只在翻转与每周第一次落事件`
- `跨时区周期按夜锚点日落位`

**变异验证**：1. 每源最少 14 改 13 → 「需要各 ≥ 14」红。2. 缺失不打断 → 「中间一天缺失」红。

**提交信息**：`feat(ingestion): 跨源静息心率一致性——28 日窗 Apple 日间减 WHOOP 睡眠均值连续 14 天越出 [0, 10] 判设备不一致`

---

