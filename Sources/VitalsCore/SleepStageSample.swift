import Foundation

/// Apple Watch 写进 HealthKit 的一条睡眠分析样本（`HKCategoryTypeIdentifier.sleepAnalysis`），读取方（`HealthKitSource`）
/// 已按来源过滤（只收 Apple Watch 自己记录的，排除 WHOOP 与第三方写入，阶段 7 车道 I 全局约束「不混源」）。
///
/// 事实（2026-09-26 外部调研）：分期自 watchOS 9；awake 只出现在两段睡眠样本之间；watchOS 11 起手表不再写 inBed。
public struct SleepStageSample: Sendable, Equatable, Codable {

    /// `HKCategoryValueSleepAnalysis` 的六个值。rawValue 是存储契约。
    public enum Stage: String, Sendable, Codable, CaseIterable {
        case inBed
        case asleepUnspecified
        case asleepCore
        case asleepDeep
        case asleepREM
        case awake

        /// 算作睡着（四种 asleep*）。
        public var isAsleep: Bool {
            switch self {
            case .asleepUnspecified, .asleepCore, .asleepDeep, .asleepREM: true
            case .inBed, .awake: false
            }
        }

        /// 带分期（Core / Deep / REM）；只有 `asleepUnspecified` 的段没有分期信息。
        public var isStaged: Bool {
            switch self {
            case .asleepCore, .asleepDeep, .asleepREM: true
            case .asleepUnspecified, .inBed, .awake: false
            }
        }
    }

    public let stage: Stage
    public let start: Date
    public let end: Date
    /// 样本开始时刻所在时区相对 UTC 的偏移（秒）。读取方按样本的 `HKMetadataKeyTimeZone` 在开始时刻解析，
    /// 没有这个元数据就用设备时区在该时刻的偏移（规格 4.3「跨时区用该夜的时区」）。
    public let timezoneOffset: TimeInterval
    /// 写这条样本的手表型号（`HKSourceRevision.productType`，如 `Watch7,1`）；换表检测用（裁定 R-P7-I16）。分段不看它。
    public let sourceProductType: String?
    /// The operating-system version of the device that wrote the sample, "major.minor.patch" (`AppleNightQuality.versionText`,
    /// from `HKSourceRevision.operatingSystemVersion`; HK-4, 1 November 2026). Recorded per night
    /// (`AppleNightQuality.watchOSVersion`); segmentation does not read it.
    public let sourceOSVersion: String?

    public init(
        stage: Stage, start: Date, end: Date, timezoneOffset: TimeInterval, sourceProductType: String? = nil,
        sourceOSVersion: String? = nil
    ) {
        self.stage = stage
        self.start = start
        self.end = end
        self.timezoneOffset = timezoneOffset
        self.sourceProductType = sourceProductType
        self.sourceOSVersion = sourceOSVersion
    }

    /// 时长为正（`end > start`）；零长或倒置的样本在分段时丢弃，不崩溃。
    public var hasPositiveDuration: Bool { end > start }
}
