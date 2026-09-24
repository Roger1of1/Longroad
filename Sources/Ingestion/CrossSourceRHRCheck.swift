import Foundation
import ModelEngine
import VitalsCore

/// 跨源静息心率一致性：WHOOP 与 Apple Watch 是否还在量同一个人（规格 4.4「每周跨源一致性检查」、规格 12「跨源不一致 →
/// 抑制 RHR 相关通知」；阶段 4 Task 6）。
///
/// 两源的 RHR 不是同一个生理量（规格 4.1：Apple 是清醒静止读数，WHOOP 是睡眠期读数，同一人坐位 − 睡眠 ≈ +10 bpm），
/// 但两者的**差**应当稳定。差长期越出期望带，说明某一源的佩戴或传感出了系统问题（戴松、换了人、固件改算法），
/// 这时基于睡眠 RHR 的通知不可信。
///
/// # 取数（`days(rows:appleDailies:)`）
///
/// - Apple：每行 `AppleDailyRecord.restingHeartRate`（窗起点所在当地日的日间 RHR 终值，`HealthKitSource` 取）。
///   只进这里，不进 `FeatureRow`、不进引擎（规格 4.2「删除的来源」；急性层「只确认不触发」的旁证不做，见阶段 4 计划承接判断表）。
/// - WHOOP：该行 `sleepRHR`，仅 `isDetectorEligible`（打分且非校准，规格 5.7：校准夜不进任何检测器）。
/// - 一行落在它的夜锚点日（`FeatureRow.nightAnchorDate`，周期自己的时区——规格 12「时区变化 → 用 cycle 的 timezone_offset」），
///   从第一行的日到最后一行的日按日历日连续展开：没有行的日（跨时区跳过的日）两边都 nil，占位行（`FeatureRowBuilder`
///   为没记录的夜插的）两边都 nil。同一日有多行时每源取较晚一行的非空值。非有限值按缺失。
/// - **换设备重起（裁定 R4-C-2）**：行里有 `hardwareChanged`（用户登记的 WHOOP 更换之后的第一行，`FeatureRowBuilder` 标）时，
///   只取最后一个这样的行及之后的行——28 日窗与「连续 14 天」都从换设备那一夜重新攒。新旧两台 WHOOP 的读数之间常有几 bpm 的
///   系统差（引擎靠规格 5.7 的 ×10 过程噪声重估水平），两段混在一个窗里，窗均值要 28 天才完全换成新设备的：旧设备判了
///   「设备不一致」（多半正是换设备的原因）、新设备其实一致时，混窗会让抑制在换设备后再拖一到两周；新设备真不一致时也要等
///   混窗慢慢越界。重起的代价是换设备后约 27 天（两源各攒 14 个值、再连续 14 天）内判不出新的不一致——与冷启动同一口径，
///   证据不全时不抑制。
///
/// # 判定（`evaluate(days:)`，无状态）
///
/// D_d = mean{Apple over [d − 27, d]} − mean{WHOOP over [d − 27, d]}（日历日），两源各需 ≥ `minimumPerSource` 个值，否则 nil。
/// 最近 `runDays` 个日历日的 D_d **全部存在且全部越出** `expectedDifference` → 不一致；否则一致。
/// - 任一天 D_d 缺失即打断：对「抑制通知」保守——证据不全时不抑制。
/// - 回到带内一天即解除：28 日均值已经把日间抖动平滑掉，单日回到带内不是噪声能轻易做到的。
/// - 无状态：同样的行永远给同样的判定，重放、导入、换机都不需要额外的状态行。
///
/// 规格说「每周」检查；`EngineService` 每次运行都算（几十到上千天的数据，微秒级），判定与每周算相同，只是更早看到翻转；
/// 事件按周留痕（见 `EngineService` 类型注释「跨源静息心率一致性」）。纯函数，不读时钟、不读系统日历。
public enum CrossSourceRHRCheck {
    /// 规格 4.4：「28 日窗内」两源均值之差。（2026-09-24）
    public static let windowDays = 28
    /// 裁定值，规格未给：窗内每源至少 14 个值（窗长的一半）才算 D_d。少于一半的日子有值时，均值更多反映「哪些日子有数据」
    /// （周末不戴手表、出差不戴 WHOOP）而不是两源的系统差；与「连续 14 天」同一时间尺度。进校准清单第 2 条
    /// （两源日缺失率 > 30% 时降到 10）。（2026-09-24）
    public static let minimumPerSource = 14
    /// 规格 4.4：「连续 14 天越界则标记设备不一致」。（2026-09-24）
    public static let runDays = 14
    /// 规格 4.4：Apple 日间减 WHOOP 睡眠应落在 [0, +10] bpm。Fenland 研究（规格 4.1）同一人坐位 − 睡眠 ≈ 67.6 − 56.9 = +10.7，
    /// 区间是人群猜测，端点算带内；进校准清单第 1 条（稳定期中位数落在区间外 → 改为「中位数 ± 5 bpm」）。（2026-09-24）
    public static let expectedDifference: ClosedRange<Double> = 0...10
    /// 事件种类（阶段 4 计划「命名与版本」表）；`detail` = `CrossSourceRHRStatus` 的 JSON。
    public static let eventKind = "crossSourceRHR"

    /// 日期串与连续展开用的 GMT 公历：夜锚点日的年月日在这里换成连续的日序号、再换回 `yyyy-MM-dd`。
    private static let civilCalendar = Calendar.deterministic(offset: 0)
    private static let secondsPerDay: TimeInterval = 86_400

    /// 按日历日连续展开（没有行的日两边都 nil；占位行两边都 nil），从最后一个换设备行起（R4-C-2）。规则见类型注释「取数」。
    /// `rows` 为空时空数组。
    public static func days(rows: [FeatureRow], appleDailies: [CycleID: AppleDailyRecord]) -> [CrossSourceRHRDay] {
        var calendars = DeterministicCalendarCache()
        var apple: [Int: Double] = [:]
        var whoop: [Int: Double] = [:]
        var bounds: ClosedRange<Int>?
        let segmentStart = rows.lastIndex(where: \.hardwareChanged) ?? rows.startIndex
        for row in rows[segmentStart...] {
            guard let day = dayNumber(of: row, calendar: calendars.calendar(offset: row.timezoneOffset)) else { continue }
            bounds = bounds.map { min($0.lowerBound, day)...max($0.upperBound, day) } ?? day...day
            guard !row.cycleID.rawValue.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix) else { continue }
            if let value = appleDailies[row.cycleID]?.restingHeartRate, value.isFinite {
                apple[day] = value
            }
            if row.isDetectorEligible, let value = row.sleepRHR, value.isFinite {
                whoop[day] = value
            }
        }
        guard let bounds else { return [] }
        return bounds.map { day in
            CrossSourceRHRDay(date: dateKey(dayNumber: day), apple: apple[day], whoop: whoop[day])
        }
    }

    /// 无状态判定，规则见类型注释「判定」。`days` 须按日历日连续、时间顺序（`days(rows:appleDailies:)` 的输出）：
    /// 窗口与「最近 N 天」都按下标数。
    public static func evaluate(days: [CrossSourceRHRDay]) -> CrossSourceRHRStatus {
        guard let latest = days.last else {
            return CrossSourceRHRStatus(latestDate: nil, recentDifferences: [], isInconsistent: false)
        }
        let lastIndex = days.count - 1
        let recent: [Double?] = ((lastIndex - runDays + 1)...lastIndex).map { index in
            index >= 0 ? difference(in: days, at: index) : nil
        }
        let inconsistent = recent.allSatisfy { difference in
            difference.map { !expectedDifference.contains($0) } ?? false
        }
        return CrossSourceRHRStatus(latestDate: latest.date, recentDifferences: recent, isInconsistent: inconsistent)
    }

    /// D_d：下标 `index` 那天往前 `windowDays` 个日历日（含当天）里两源均值之差；任一源值不足 `minimumPerSource` 个时 nil。
    /// 均值走 `DeterministicStats.mean`（按时间顺序累加）。
    static func difference(in days: [CrossSourceRHRDay], at index: Int) -> Double? {
        let window = days[max(0, index - windowDays + 1)...index]
        let apple = window.compactMap(\.apple)
        let whoop = window.compactMap(\.whoop)
        guard apple.count >= minimumPerSource, whoop.count >= minimumPerSource,
              let appleMean = DeterministicStats.mean(apple),
              let whoopMean = DeterministicStats.mean(whoop) else { return nil }
        return appleMean - whoopMean
    }

    /// 行的夜锚点日（`calendar` = 该行时区的 `Calendar.deterministic`）→ 自 1970-01-01 起的连续日序号。
    private static func dayNumber(of row: FeatureRow, calendar: Calendar) -> Int? {
        let components = calendar.dateComponents([.year, .month, .day], from: row.nightAnchorDate(calendar: calendar))
        guard let civil = civilCalendar.date(from: DateComponents(
            year: components.year, month: components.month, day: components.day
        )) else { return nil }
        return Int((civil.timeIntervalSince1970 / secondsPerDay).rounded(.down))
    }

    /// 日序号 → `yyyy-MM-dd`（与 `WhoopRequestBudget.dayKey` 同一种格式化，不经 `DateFormatter`）。
    private static func dateKey(dayNumber: Int) -> String {
        WhoopRequestBudget.dayKey(
            for: Date(timeIntervalSince1970: TimeInterval(dayNumber) * secondsPerDay), calendar: civilCalendar
        )
    }
}
