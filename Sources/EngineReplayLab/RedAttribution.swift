import Foundation

/// 空假设下一次红色的「真实成因」：看红色当夜与前 3 夜（CUSUM 的累积窗口大致这么长）在生活计划里有什么已知扰动。
/// 各项不互斥；`unexplained` = 饮酒、出行时差、黄体期、大强度训练、热夜都不沾（纯噪声 + 季节 + 慢波动）。
/// 同一判据也用来数确认层的全部残差夜（`AttributionCounts` 的基线占比）：成因要和基线比，才知道它是否抬高了红色。
public struct RedAttribution: Sendable, Equatable {
    public let cohort: UserTraits.Cohort
    /// 红色当夜带 R0 标签（阈值已 ×1.5 仍越阈）。
    public let hasContextLabel: Bool
    /// 红色当天生效的 h。
    public let threshold: Double
    /// 红色当天的 h 出自一次 φ 估不出（残差不足 30）而取 0 的校准。
    public let calibratedWithZeroPhi: Bool
    public let drinking: Bool
    /// 窗内 ≥2 夜饮酒（规格 7.1 点名的「连续多夜饮酒」）。
    public let multiNightDrinking: Bool
    /// 在跨 ≥2 时区的出行中、或时差反应未消。
    public let travel: Bool
    /// 当夜黄体期权重 ≥ 0.5。
    public let luteal: Bool
    /// 能影响窗内某夜的白天（d−5…d−1）有大强度训练。
    public let heavyTraining: Bool
    /// 当夜或前夜是周末夜或偶发晚睡。
    public let lateOrWeekend: Bool
    public let hotNight: Bool
    public let holiday: Bool

    public var unexplained: Bool {
        !(drinking || travel || luteal || heavyTraining || hotNight)
    }

    /// 回看窗：红色当夜与前 3 夜。
    static let lookbackNights = 3
    /// 夜 d 的训练剂量来自白天 d−1 与 d−2（`PhysiologyModel.trainingLoad`；`NightPlan` 下标 i 的白天在第 i 夜之后），
    /// 所以窗内 d−3…d 各夜能受影响的白天是 d−5…d−1。红色当夜之后的白天 d 不可能是它的成因。
    static let trainingCarryoverDays = 2

    public init(day: DayTrace, user: SyntheticUser) {
        let nights = user.nights
        let end = min(max(day.night, 0), nights.count - 1)
        let window = nights[max(0, end - Self.lookbackNights)...end]
        let tonight = nights[end]
        let recent = nights[max(0, end - 1)...end]
        cohort = user.traits.cohort
        hasContextLabel = day.hasContextLabel
        threshold = day.threshold
        calibratedWithZeroPhi = day.activePhi == 0
        drinking = window.contains { $0.drinks > 0 }
        multiNightDrinking = window.filter { $0.drinks > 0 }.count >= 2
        travel = window.contains { ($0.isOnTrip && abs($0.tripDeltaHours) >= 2) || $0.jetlag > 0 }
        luteal = tonight.lutealWeight >= 0.5
        let trainingDays = end >= 1
            ? nights[max(0, end - Self.lookbackNights - Self.trainingCarryoverDays)...(end - 1)]
            : nights[0..<0]
        heavyTraining = trainingDays.contains(where: \.daytimeHeavy)
        lateOrWeekend = recent.contains { $0.nightWeekday == 4 || $0.nightWeekday == 5 || $0.randomLateMinutes > 0 }
        hotNight = window.contains(where: \.isHotNight)
        holiday = window.contains(where: \.isHoliday)
    }
}
