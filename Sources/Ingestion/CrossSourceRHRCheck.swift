import Foundation
import ModelEngine
import VitalsCore

/// 跨源静息心率：WHOOP 与 Apple Watch 是否还在量同一个人（规格 4.4「每周跨源一致性检查」、规格 12「跨源不一致 →
/// 抑制 RHR 相关通知」；阶段 4 Task 6，阶段 7 Task 5 改为个人偏移，裁定 R-P7-22）。
///
/// 两源的 RHR 不是同一个生理量（规格 4.1：Apple 是清醒静止读数，WHOOP 是睡眠期读数，同一人坐位 − 睡眠 ≈ +10 bpm），
/// 但两者的**差**应当稳定。差**变了**，说明某一源的佩戴或传感出了系统问题（戴松、换了人、固件改算法），这时基于睡眠 RHR 的
/// 推送不可信。阶段 4 用固定带 [0, 10] 判「差在不在人群范围里」：审计第 5 项（缺陷 3）——Fenland 坐位 − 睡眠的人群均值 +10.7 就在
/// 上界，手表每天戴的人会被悄悄抑制；回放 X 表里空跑 7% 的天被判「不一致」（第 16 节）。现在学每个人自己的差，只在差**变了**时抑制，
/// 并且状态可见（`CrossSourceRHRStatus.state`）。
///
/// # 取数（`days(rows:appleDailies:)`、`restartDays(rows:)`）
///
/// - Apple：每行 `AppleDailyRecord.restingHeartRate`（窗起点所在当地日的日间 RHR 终值，`HealthKitSource` 取）。
///   只进这里，不进 `FeatureRow`、不进引擎（规格 4.2「删除的来源」）。
/// - WHOOP：该行 `sleepRHR`，仅 `isDetectorEligible`（打分且非校准，规格 5.7：校准夜不进任何检测器）。
/// - 一行落在它的夜锚点日（`FeatureRow.nightAnchorDate`，周期自己的时区——规格 12「时区变化 → 用 cycle 的 timezone_offset」），
///   从第一行的日到最后一行的日按日历日连续展开：没有行的日（跨时区跳过的日）两边都 nil，占位行（`FeatureRowBuilder`
///   为没记录的夜插的）两边都 nil。同一日有多行时每源取较晚一行的非空值。非有限值按缺失。全部历史都展开（阶段 7 起不再在这里截断）。
/// - **重起点**：`restartDays` = 标了 `hardwareChanged` 的行（用户登记的 WHOOP 更换之后的第一行，`FeatureRowBuilder` 按
///   `ProfileSettings.whoopHardwareChanges` 标，含占位行）的夜锚点日。
///
/// # D_d
///
/// D_d = mean{Apple over [s, d]} − mean{WHOOP over [s, d]}，s = max(d − 27, d 当日或之前最近的重起点)（日历日），两源各需
/// ≥ `minimumPerSource` 个值，否则 nil。窗不跨重起点（裁定 R4-C-2：新旧两台 WHOOP 常有几 bpm 的系统差，混在一个窗里窗均值要 28 天
/// 才换成新设备的）。D_d 的算法与阶段 4 相同（计划 Task 5「D_d 的算法不变」）。
///
/// # 判定（`status(days:restarts:)`，无状态纯函数，从全部 D_d 算；裁定 R-P7-22）
///
/// 按日历日顺序走一遍状态机（只看当天及以前，所以任一天的状态与「只给到那天为止的日子」算出的相同——逐日推进 = 全量）：
///
/// 1. **学习**（从第一天、每个重起点起）：学习窗 = 学习起点起、最近 `learningDays` 个日历日；学习起点起满 56 个日历日、且学习窗里
///    有 D_d 的天 ≥ `minimumLearningDifferences` → 学完：偏移 = 窗内 D_d 的中位，带 = 偏移 ± max(`bandFloor`, `bandMADMultiplier` ×
///    1.4826 × MAD)（`CrossSourceRHRTuning.production`）。D_d 不够的人一直留在学习（窗随日子往前滑），**学完前不抑制**。
/// 2. **学完**：最近 `runDays` 个日历日的 D_d **全部存在且全部落在带外**（端点算带内）→ `shifted`（抑制）；否则 `consistent`。
///    任一天 D_d 缺失即打断（对抑制保守——证据不全时不抑制，沿用阶段 4）；回到带内一天即回 `consistent`（28 日均值已把日间抖动
///    平滑掉）。
/// 3. **重学**：`shifted` 连续满 `relearnAfterShiftedDays` 天（第 `since` … `since` + 27 天），第 28 天起 `relearning`：按「学习」的规则
///    从这一天重学（D_d 不截断——同一台设备，差已经在新水平上），期间不抑制；学完回 `consistent`（新偏移）。
/// 4. **异常偏移**：学到的偏移在 `usualOffsetRange` 之外 → `unusualOffset`，只提示、**不因此抑制**（`shifted` 仍按第 2 条）。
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
    /// 规格 4.4：「连续 14 天越界则标记设备不一致」；阶段 7 沿用为「连续 14 天在个人带外 → shifted」（R-P7-22）。（2026-09-24）
    public static let runDays = 14
    /// 裁定 R-P7-22（审计第 5 项「第 1–8 周学出个人偏移」）：学习窗 56 个日历日。进校准清单第 58 条。（2026-09-25）
    public static let learningDays = 56
    /// 裁定 R-P7-22（计划 Task 5「56 个日历日内 ≥ 28 个 D_d」）：学习窗的一半有 D_d 才学完；D_d 本身要两源各 14 个值，
    /// 从头学时第一个 D_d 最早在第 14 天，满 56 天时最多 43 个。进校准清单第 58 条。（2026-09-25）
    public static let minimumLearningDifferences = 28
    /// 裁定 R-P7-22：`shifted` 持续 28 天后按新偏移重学（持续的变化是新的常态，不能无限期抑制）。进校准清单第 58 条。（2026-09-25）
    public static let relearnAfterShiftedDays = 28
    /// 裁定 R-P7-22：学到的偏移落在 [−5, +25] bpm 之外 → `unusualOffset` 提示（Fenland 人群 +10.7，回放合成人群个人偏移
    /// N(+9, 3) 减 Apple 差 1–3 bpm；两端各留约 4 个 SD）。端点算正常。进校准清单第 58 条。（2026-09-25）
    public static let usualOffsetRange: ClosedRange<Double> = -5...25
    /// 事件种类（阶段 4 计划「命名与版本」表）；`detail` = `CrossSourceRHRStatus` 的 JSON。
    public static let eventKind = "crossSourceRHR"

    /// 日期串与连续展开用的 GMT 公历：夜锚点日的年月日在这里换成连续的日序号、再换回 `yyyy-MM-dd`。
    private static let civilCalendar = Calendar.deterministic(offset: 0)
    private static let secondsPerDay: TimeInterval = 86_400

    // MARK: - 取数

    /// 按日历日连续展开全部行（没有行的日两边都 nil；占位行两边都 nil）。规则见类型注释「取数」。`rows` 为空时空数组。
    public static func days(rows: [FeatureRow], appleDailies: [CycleID: AppleDailyRecord]) -> [CrossSourceRHRDay] {
        var calendars = DeterministicCalendarCache()
        var apple: [Int: Double] = [:]
        var whoop: [Int: Double] = [:]
        var bounds: ClosedRange<Int>?
        for row in rows {
            guard let day = dayNumber(of: row, calendar: calendars.calendar(offset: row.timezoneOffset)) else { continue }
            bounds = bounds.map { min($0.lowerBound, day)...max($0.upperBound, day) } ?? day...day
            guard !row.cycleID.rawValue.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix) else { continue }
            if let value = appleDailies[row.cycleID]?.restingHeartRate, value.isFinite {
                apple[day] = value
            }
            // Apple 单持（阶段 7 车道 I Task 32）：Apple 夜的睡眠 RHR 不是 WHOOP 读数，两边同一只表，跨源比较没有意义——不算 D_d，
            // 学习期学不完，也就永远不抑制推送。
            if row.isDetectorEligible, !AppleNightRecord.isAppleNight(row.cycleID), let value = row.sleepRHR, value.isFinite {
                whoop[day] = value
            }
        }
        guard let bounds else { return [] }
        return bounds.map { day in
            CrossSourceRHRDay(date: dateKey(dayNumber: day), apple: apple[day], whoop: whoop[day])
        }
    }

    /// 重起点：标了 `hardwareChanged` 的行（含占位行）的夜锚点日，`yyyy-MM-dd`，按时间顺序、去重。
    public static func restartDays(rows: [FeatureRow]) -> [String] {
        var calendars = DeterministicCalendarCache()
        var keys: [String] = []
        for row in rows where row.hardwareChanged {
            guard let day = dayNumber(of: row, calendar: calendars.calendar(offset: row.timezoneOffset)) else { continue }
            let key = dateKey(dayNumber: day)
            if keys.last != key { keys.append(key) }
        }
        return keys
    }

    // MARK: - 判定

    /// 全部历史上的判定（生产设定），规则见类型注释「判定」。`days` 须按日历日连续、时间顺序（`days(rows:appleDailies:)` 的输出）：
    /// 窗口与「最近 N 天」都按下标数。`restarts` 是 `restartDays(rows:)` 的日期串；落在两天之间的按其后第一天，晚于最后一天的忽略。
    public static func status(days: [CrossSourceRHRDay], restarts: [String]) -> CrossSourceRHRStatus {
        status(days: days, restarts: restarts, tuning: .production)
    }

    /// 同上，带宽可换（回放实验室评估预注册备选用；生产只走 `.production`）。
    public static func status(
        days: [CrossSourceRHRDay], restarts: [String], tuning: CrossSourceRHRTuning
    ) -> CrossSourceRHRStatus {
        var last: CrossSourceRHRStatus?
        run(days: days, restarts: restarts, tuning: tuning) { last = $0 }
        return last ?? CrossSourceRHRStatus(latestDate: nil, recentDifferences: [], state: .learning(daysWithDifference: 0), unusualOffset: false)
    }

    /// 逐日的判定：第 i 个元素 = 只给 `days[0...i]` 时 `status` 的结果（状态机只看当天及以前）。回放实验室与 `lr-inspect` 用，
    /// 一遍走完，不必对每个前缀各算一次。`days` 为空时空数组。
    public static func timeline(
        days: [CrossSourceRHRDay], restarts: [String], tuning: CrossSourceRHRTuning = .production
    ) -> [CrossSourceRHRStatus] {
        var statuses: [CrossSourceRHRStatus] = []
        statuses.reserveCapacity(days.count)
        run(days: days, restarts: restarts, tuning: tuning) { statuses.append($0) }
        return statuses
    }

    /// 逐日的 D_d（下标同 `days`）；规则见类型注释「D_d」。
    public static func differences(days: [CrossSourceRHRDay], restarts: [String]) -> [Double?] {
        let starts = segmentStarts(days: days, restarts: restarts)
        return days.indices.map { difference(in: days, at: $0, segmentStart: starts[$0]) }
    }

    // MARK: - 私有

    /// 状态机（类型注释「判定」），每天回调一次。
    private static func run(
        days: [CrossSourceRHRDay], restarts: [String], tuning: CrossSourceRHRTuning, emit: (CrossSourceRHRStatus) -> Void
    ) {
        guard !days.isEmpty else { return }
        let restartIndices = self.restartIndices(days: days, restarts: restarts)
        let values = differences(days: days, restarts: restarts)
        var learningStart = 0
        var relearningSince: Int?
        var learned: (offset: Double, band: ClosedRange<Double>)?
        var shiftedSince: Int?
        for index in days.indices {
            if restartIndices.contains(index) {
                learningStart = index
                relearningSince = nil
                learned = nil
                shiftedSince = nil
            }
            let recent: [Double?] = ((index - runDays + 1)...index).map { $0 >= 0 ? values[$0] : nil }
            func emitState(_ state: CrossSourceRHRState, unusual: Bool = false) {
                emit(CrossSourceRHRStatus(latestDate: days[index].date, recentDifferences: recent, state: state, unusualOffset: unusual))
            }

            // 1. 学习 / 重学。
            if learned == nil {
                let window = values[max(learningStart, index - learningDays + 1)...index].compactMap { $0 }
                guard index - learningStart + 1 >= learningDays, window.count >= minimumLearningDifferences,
                      let offset = DeterministicStats.median(window),
                      let mad = DeterministicStats.mad(window, center: offset) else {
                    emitState(relearningSince.map { .relearning(since: days[$0].date) } ?? .learning(daysWithDifference: window.count))
                    continue
                }
                let half = max(tuning.bandFloor, tuning.bandMADMultiplier * EngineParameters.Baseline.madToSigma * mad)
                learned = (offset, (offset - half)...(offset + half))
                relearningSince = nil
            }
            guard let current = learned else { continue }
            let offset = current.offset
            let band = current.band
            let unusual = !usualOffsetRange.contains(offset)

            // 2. 最近 14 天全在且全在带外 → shifted；否则 consistent。
            let outside = recent.allSatisfy { value in value.map { !band.contains($0) } ?? false }
            guard outside else {
                shiftedSince = nil
                emitState(.consistent(offset: offset, band: band), unusual: unusual)
                continue
            }
            let since = shiftedSince ?? index
            shiftedSince = since

            // 3. shifted 满 28 天 → 今天起重学。
            if index - since >= relearnAfterShiftedDays {
                learningStart = index
                relearningSince = index
                learned = nil
                shiftedSince = nil
                emitState(.relearning(since: days[index].date))
                continue
            }
            let recentMedian = DeterministicStats.median(recent.compactMap { $0 }) ?? offset
            emitState(
                .shifted(since: days[since].date, offset: offset, band: band, recentMedian: recentMedian), unusual: unusual
            )
        }
    }

    /// `restarts` 在 `days` 里的下标：每个日期串落到日期 ≥ 它的第一天；晚于最后一天的忽略。
    private static func restartIndices(days: [CrossSourceRHRDay], restarts: [String]) -> Set<Int> {
        Set(restarts.compactMap { key in days.firstIndex { $0.date >= key } })
    }

    /// 每天所在段的起点下标：当天或之前最近的重起点，没有为 0。
    private static func segmentStarts(days: [CrossSourceRHRDay], restarts: [String]) -> [Int] {
        let restartIndices = self.restartIndices(days: days, restarts: restarts)
        var start = 0
        return days.indices.map { index in
            if restartIndices.contains(index) { start = index }
            return start
        }
    }

    /// D_d：下标 `index` 那天往前 `windowDays` 个日历日（含当天、不早于 `segmentStart`）里两源均值之差；任一源值不足
    /// `minimumPerSource` 个时 nil。均值走 `DeterministicStats.mean`（按时间顺序累加）。
    static func difference(in days: [CrossSourceRHRDay], at index: Int, segmentStart: Int = 0) -> Double? {
        let window = days[max(segmentStart, index - windowDays + 1)...index]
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
