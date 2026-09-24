import Foundation
import ModelEngine
import VitalsCore

/// 行为层的反事实变体：按引擎第 9 步的节拍离线重评（`BehaviorTrendTest` 的公开入口），改周统计量或判定门，不改引擎。
///
/// 节拍与引擎逐条对应：层已激活、第 t 行起床日所在 ISO 周（第 t 行自己时区的日历）与上次评估周不同 → 记为新评估周；
/// 距最近一次红色 ≤ 14 行则屏蔽（屏蔽周也推进周序号）；否则用 `rows[0..<t]` 的最近 8 个合格周评估步数与睡眠中点 SD。
/// `current` 与引擎逐位一致（测试钉住），其它变体的差别只来自被改的那一项。
public struct BehaviorVariant: Sendable, Hashable {
    public let name: String
    /// 把窗内各周的月份统一，`evaluate` 就不加月份哑变量（规格 7.3「模型含星期与月份效应」的反事实）。
    public let dropsMonthDummies: Bool
    /// P(朝坏方向) 的门（规格 0.95）。只能收紧：`evaluate` 内部固定 0.95，这里在它之后再筛。
    public let probabilityThreshold: Double
    /// 相邻两个评估周同通道都报才算。
    public let requiresConsecutiveWeeks: Bool
    /// 带 TRAVEL 标签的夜不进周统计量（时区跳变让当地钟面的睡眠中点整体平移）。
    public let excludesTravelNights: Bool

    public init(
        name: String, dropsMonthDummies: Bool = false,
        probabilityThreshold: Double = EngineParameters.Behavior.probabilityThreshold,
        requiresConsecutiveWeeks: Bool = false, excludesTravelNights: Bool = false
    ) {
        self.name = name
        self.dropsMonthDummies = dropsMonthDummies
        self.probabilityThreshold = probabilityThreshold
        self.requiresConsecutiveWeeks = requiresConsecutiveWeeks
        self.excludesTravelNights = excludesTravelNights
    }

    public static let current = BehaviorVariant(name: "现行")

    public static let catalog: [BehaviorVariant] = [
        .current,
        BehaviorVariant(name: "P > 0.99", probabilityThreshold: 0.99),
        BehaviorVariant(name: "去掉月份项", dropsMonthDummies: true),
        BehaviorVariant(name: "去掉月份项 + P > 0.99", dropsMonthDummies: true, probabilityThreshold: 0.99),
        BehaviorVariant(name: "去掉月份项 + 连续两周", dropsMonthDummies: true, requiresConsecutiveWeeks: true),
        BehaviorVariant(name: "去掉月份项 + 剔除旅行夜", dropsMonthDummies: true, excludesTravelNights: true),
    ]

    /// 周聚合回看的行数：最近 8 个合格周一定落在里面（本实验的缺口 ≤ 25 夜）；凑不满 8 周时退回全量，结果与全量逐位相同。
    static let lookbackRows = 200

    /// `redRows`：「红色后 14 天屏蔽」用的红色行；nil = 轨迹里引擎的红色（`DayTrace.cusumIsRed`）。
    /// 候选组合要传它自己确认层变体的红色：屏蔽跟的是实际报出的红色，确认层少报了，行为层被屏蔽的周也跟着少。
    public func events(rows: [FeatureRow], days: [DayTrace], redRows: Set<Int>? = nil) -> [DetectionEvent] {
        let aggregated = excludesTravelNights
            ? rows.map { row in
                row.labels.contains(.travel)
                    ? FeatureRow.missing(cycleID: row.cycleID, cycleStart: row.cycleStart, timezoneOffset: row.timezoneOffset)
                    : row
            }
            : rows
        var events: [DetectionEvent] = []
        var lastWeek: Int?
        var lastRedRow: Int?
        var previousEvaluationKeys: Set<FeatureKey> = []
        for day in days {
            if redRows.map({ $0.contains(day.row) }) ?? day.cusumIsRed { lastRedRow = day.row }
            guard day.layers.behavior else { continue }
            let t = day.row
            let row = rows[t]
            let calendar = Calendar.deterministic(offset: row.timezoneOffset)
            guard let week = Self.isoWeekIndex(of: row.sleepEnd ?? row.cycleStart, calendar: calendar), week != lastWeek else {
                continue
            }
            lastWeek = week
            if let red = lastRedRow, t - red <= EngineParameters.Behavior.suppressionAfterRedDays { continue }

            var reported: Set<FeatureKey> = []
            for key in [FeatureKey.steps, .sleepOnsetShift] {
                let weekly = latestWeeks(key: key, rows: aggregated, before: t, calendar: calendar)
                let threshold = key == .steps
                    ? EngineParameters.Behavior.stepsPracticalThreshold
                    : EngineParameters.Behavior.sleepMidpointSDPracticalThreshold
                guard let finding = BehaviorTrendTest.evaluate(key: key, weekly: weekly, practicalThreshold: threshold),
                      finding.probabilityDeclining > probabilityThreshold else { continue }
                reported.insert(key)
                if requiresConsecutiveWeeks, !previousEvaluationKeys.contains(key) { continue }
                events.append(DetectionEvent(row: t, night: day.night, key: key, isImprovement: false))
            }
            previousEvaluationKeys = reported
        }
        return events
    }

    /// `rows[0..<t]` 的最近 8 个合格周（与引擎 `latestWeeklyStatistics` 相同），月份按变体统一。
    func latestWeeks(key: FeatureKey, rows: [FeatureRow], before t: Int, calendar: Calendar) -> [WeeklyMean] {
        let window = EngineParameters.Behavior.windowWeeks
        func aggregate(from start: Int) -> [WeeklyMean] {
            let slice = Array(rows[start..<t])
            var weekly = key == .steps
                ? BehaviorTrendTest.weeklyMeans(rows: slice, key: .steps, calendar: calendar)
                : BehaviorTrendTest.sleepMidpointSDByWeek(rows: slice, calendar: calendar)
            // 截断处的第一周可能不完整（它更早的几天在 start 之前），丢掉它；剩下的周与全量聚合里的同一周逐位相同。
            if start > 0, !weekly.isEmpty {
                weekly.removeFirst()
            }
            return Array(weekly.suffix(window))
        }
        let start = max(0, t - Self.lookbackRows)
        var weeks = aggregate(from: start)
        if weeks.count < window, start > 0 {
            weeks = aggregate(from: 0)
        }
        guard dropsMonthDummies else { return weeks }
        return weeks.map {
            WeeklyMean(weekIndex: $0.weekIndex, value: $0.value, sampleCount: $0.sampleCount, month: 1, standardError: $0.standardError)
        }
    }

    /// 与 `BehaviorTrendTest.isoWeekIndex` 同一公式：yearForWeekOfYear × 100 + weekOfYear。
    static func isoWeekIndex(of date: Date, calendar: Calendar) -> Int? {
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        guard let year = components.yearForWeekOfYear, let week = components.weekOfYear else { return nil }
        return year * 100 + week
    }
}
