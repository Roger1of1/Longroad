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
