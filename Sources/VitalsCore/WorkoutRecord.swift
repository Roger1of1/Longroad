import Foundation

/// 锻炼记录的来源。规格 4.2：两边都有时保留 Apple 记录取心率区间，WHOOP 记录只供 strain。
public enum WorkoutSource: String, Sendable, Codable, CaseIterable {
    case whoop
    case appleWatch
}

/// 一次锻炼。区间时长按 zone 0 到 5 排列，单位秒。
///
/// 阶段 7 Task 4 加了四个可选字段（Apple 锻炼的元数据，WHOOP 的锻炼恒为 nil）：`activityKind`、`averageMETs` 进年龄引擎的步当量
///（T7，`ActivityEquivalents`），`weatherTemperatureCelsius` 剔除高温锻炼后的 VO2 max 样本（T7），`activeEnergyKilocalories` 只读出、没有消费方。
/// Apple 锻炼不落库（用时经 HealthKit 现查，`ObservationKind.workout` 的注释），所以它们也不落库；合成的 `Decodable` 对可选属性走
/// `decodeIfPresent`，没有这几个键的旧 JSON 解出 nil，编码时 nil 的键省略（旧记录的字节不变）。
public struct WorkoutRecord: Sendable, Codable, Equatable {
    public let workoutID: WorkoutID
    public let start: Date
    public let end: Date
    public let sport: String?
    public let strain: Double?
    /// 6 个元素，索引即 zone 编号。缺失时为空数组。
    public let zoneDurations: [TimeInterval]
    public let source: WorkoutSource
    /// 按 `HKWorkoutActivityType` 查表的活动类别（`WorkoutActivityKind`）；WHOOP 记录为 nil。
    public let activityKind: WorkoutActivityKind?
    /// 锻炼元数据 `HKMetadataKeyAverageMETs`，kcal/(kg·h)（= MET）；手表没写时 nil。
    public let averageMETs: Double?
    /// 锻炼元数据 `HKMetadataKeyWeatherTemperature` 换算成 °C（户外锻炼才有；°F 写入的样本按 HealthKit 的单位换算，不自己算）。
    /// T7 用它剔除高温锻炼后的 VO2 max 样本（裁定 R-P7-34）。
    public let weatherTemperatureCelsius: Double?
    /// 锻炼的活动能量总和，kcal（`HKWorkout.statistics(for: activeEnergyBurned)`）；读不到时 nil。
    public let activeEnergyKilocalories: Double?

    /// 四个元数据参数放在最后且缺省 nil：阶段 7 之前的调用点（WHOOP 转换、测试夹具）不必改。
    public init(
        workoutID: WorkoutID, start: Date, end: Date, sport: String?,
        strain: Double?, zoneDurations: [TimeInterval], source: WorkoutSource,
        activityKind: WorkoutActivityKind? = nil, averageMETs: Double? = nil,
        weatherTemperatureCelsius: Double? = nil, activeEnergyKilocalories: Double? = nil
    ) {
        self.workoutID = workoutID
        self.start = start
        self.end = end
        self.sport = sport
        self.zoneDurations = zoneDurations
        self.strain = strain
        self.source = source
        self.activityKind = activityKind
        self.averageMETs = averageMETs
        self.weatherTemperatureCelsius = weatherTemperatureCelsius
        self.activeEnergyKilocalories = activeEnergyKilocalories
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
