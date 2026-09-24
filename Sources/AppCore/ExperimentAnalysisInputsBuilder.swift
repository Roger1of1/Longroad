import Experiment
import Foundation
import Ingestion
import ModelEngine
import Storage
import VitalsCore

/// 周分析的输入整理（阶段 4 Task 10；收口修正 M1、M2 与相邻周期、时区两处接缝）：单元表 + 引擎输出 + 周期记录 + 快照改标
/// → `AnalysisInputs`。纯函数，同一输入逐位同一结果。
///
/// - **单元的分析周期**（`unitCycleID`，收口 M1）：按单元的 `plannedStart` 在周期表里取「起点 ≤ plannedStart」的最后一个周期
///   （`owningCycle`；起点早于 plannedStart 超过 `AppCoreConstants.ExperimentData.analysisContextLookback` 的不算）。单元计划时
///   记下的 `cycleID` 只作审计：那是计划那一刻库里的周期，周期还没落库时开的会话会挂到前一天。分析时周期表里取不到
///   （库里没有那一段）才退回它。
/// - **引擎输出**：每个周期取记录时刻最新的一条 `engineRun`（同一周期会有多条：次日清晨的运行会重写前一天，
///   `EngineService` 的约定「消费方取 recordedAt 最新的一条」）。只解单元用得到的周期（分析周期与它的下一个周期），解不开的跳过。
/// - `dayLabels`（收口 M2）：分析周期最新输出的**有效标签**（`effectiveLabels`）= `labels` 去掉 R1a 当夜的临时 EXOGENOUS
///   （`acute == .exogenousSingleNight`：次夜确认前只是掩码），再并上快照的事后改标 `relabels[dayIndex]`（R1b 次夜确认的
///   EXOGENOUS、R3 撤销簇的 TRANSIENT_IMMUNE；与 `EngineService.currentRelabels()` 同一来源）。只看 `labels` 时 TRANSIENT_IMMUNE
///   永不出现（改标是事后的，当天的输出不知道），未被确认的临时 EXOGENOUS 却永久排除。
/// - `acuteCandidateCycles` / `morningDeviation`：分析周期最新输出的 `acuteIsYellow`、ln rMSSD 的 `deviationFromLevel`
///   （规格 9.2「急性层 R2 未激活」、远端协变量）。取不到输出的周期按无标签、非急性、无当晨偏离。
/// - `nextCycleDeviation`：分析周期按起点排序后的**下一个周期**的 ln rMSSD `deviationFromLevel`（规格 9.2 远端次要结局「当夜 d_t」：
///   会话所在周期之后那一夜）。两者起点相距超过 `FeatureRowBuilder.missingCycleGapThreshold`（36 h，与引擎插占位行同一阈值）
///   说明中间至少缺了一整夜，下一个周期不是「当夜」→ 缺键；下一个周期还没有、或它没有输出同样缺键（该日不进远端分析）。
/// - `unitDayIndex`：会话开始时刻的当地日历日序号（自 `WeekIndex` 纪元 2020-01-06 起的日数；相邻日差 1，空日照样占号）。
///   按单元计划时记下的时区偏移归日（`calendar(for:base:)`）：之后换时区、重启，历史单元的日序号不变。本字段之前落库的单元
///   没有偏移，用 `calendar`（组合根传 app 的日历）。
/// - `alcoholCycles`：WHOOP 数据导出导入的 journal 标签（规格 11.7，`VitalsStore.journalTags`）里 Alcohol 一问答「是」的周期
///   （`alcoholCycles(tags:cycles:unitCycles:)`，规格 9.2「把 Alcohol = yes 作为事后分层变量」）。没有任何单元的分析周期带饮酒一问的
///   答案（没导入过、或导入的时段与单元不重叠）→ nil，调节分析不出 alcohol 一项；它只是探索性的次要分析，永不驱动回写。
public enum ExperimentAnalysisInputsBuilder {

    /// - `journalTags`：单元所在时段的 journal 标签（任意五问、任意顺序；只看饮酒一问）。缺省空 = 没导入过 journal。
    /// - `relabels`：引擎快照的事后改标（`EngineSnapshot.relabels`，键 = 绝对行下标 = `DailyEngineOutput.dayIndex`）。缺省空。
    public static func inputs(
        units: [ExperimentUnit], outputs: [String: DailyEngineOutput], cycles: [CycleRecord], calendar: Calendar,
        journalTags: [ExportEnvelope.JournalTag] = [], relabels: [Int: ContextLabel] = [:]
    ) -> AnalysisInputs {
        let sorted = sortedStarts(cycles)
        let unitCycle = unitCycles(units: units, sortedStarts: sorted)
        let analysisCycles = Set(unitCycle.values)
        let next = nextCycle(sorted)
        var dayLabels: [String: Set<ContextLabel>] = [:]
        var acute: Set<String> = []
        var morning: [String: Double] = [:]
        var nextDeviation: [String: Double] = [:]
        for cycle in analysisCycles {
            if let output = outputs[cycle] {
                dayLabels[cycle] = effectiveLabels(output, relabels: relabels)
                if output.acuteIsYellow { acute.insert(cycle) }
                if let deviation = lnRMSSDDeviation(output) { morning[cycle] = deviation }
            }
            if let following = next[cycle], let output = outputs[following], let deviation = lnRMSSDDeviation(output) {
                nextDeviation[cycle] = deviation
            }
        }
        var dayIndex: [String: Int] = [:]
        for unit in units {
            if let days = localDayIndex(unit, calendar: calendar) {
                dayIndex[unit.unitID] = days
            }
        }
        return AnalysisInputs(
            units: units,
            unitCycleID: unitCycle,
            dayLabels: dayLabels,
            acuteCandidateCycles: acute,
            nextCycleDeviation: nextDeviation,
            morningDeviation: morning,
            alcoholCycles: alcoholCycles(tags: journalTags, cycles: cycles, unitCycles: analysisCycles),
            unitDayIndex: dayIndex
        )
    }

    /// 一夜输出在分析时的有效标签（类型注释 `dayLabels`）：`labels` 去掉 R1a 当夜的临时 EXOGENOUS，并上 `relabels[dayIndex]`。
    /// EXOGENOUS 只由急性层产生（R1a 的临时掩码与 R1b 的改标），所以去掉它不会误删行本身的标签。
    public static func effectiveLabels(_ output: DailyEngineOutput, relabels: [Int: ContextLabel]) -> Set<ContextLabel> {
        var labels = output.labels
        if output.acute == .exogenousSingleNight {
            labels.remove(.exogenous)
        }
        if let relabel = relabels[output.dayIndex] {
            labels.insert(relabel)
        }
        return labels
    }

    /// `date` 所属的周期：`cycles` 里起点 ≤ `date` 的最后一个（起点相同按 id 取较大的，确定性），且起点不早于
    /// `date − analysisContextLookback`；没有为 nil。计划（`ExperimentUnitService`）与分析用同一条规则。
    public static func owningCycle(of date: Date, in cycles: [CycleRecord]) -> CycleRecord? {
        let sorted = cycles.sorted { ($0.start, $0.cycleID.rawValue) < ($1.start, $1.cycleID.rawValue) }
        return owningIndex(of: date, in: sorted.map { (start: $0.start, id: $0.cycleID.rawValue) }).map { sorted[$0] }
    }

    /// 单元归日与归周用的日历：`base` 的日历体系，时区换成单元记下的偏移（`ExperimentUnit.timezoneOffset`）；
    /// 没有偏移（旧单元）或偏移不合法（超出 ±18 h）时就是 `base`。周任务的周序号（`ExperimentAnalysisJob`）与这里同一套。
    public static func calendar(for unit: ExperimentUnit, base: Calendar) -> Calendar {
        guard let offset = unit.timezoneOffset, offset.isFinite, abs(offset) <= maximumOffset,
              let zone = TimeZone(secondsFromGMT: Int(offset.rounded())) else { return base }
        var calendar = base
        calendar.timeZone = zone
        return calendar
    }

    /// journal 标签 → Alcohol = yes 的周期号（`AnalysisInputs.alcoholCycles`）。
    ///
    /// - 只看饮酒一问（`JournalQuestion.classify == .alcohol`，按关键词认，措辞改版不丢）。
    /// - 对齐（规格 11.7「按 cycle 起止时间与 API 的 cycle.id 对齐」）：每条标签配 `cycles` 里起点离它的 `cycleStart` 最近的周期，
    ///   相差超过 `AppCoreConstants.ExperimentData.journalCycleMatchTolerance` 的丢掉（库里没有那个周期）；等距取起点较早的（确定性）。
    /// - 同一周期有多条饮酒答案（问题改版前后各一条）时任一为「是」即是。
    /// - 返回 nil ⇔ 没有一个 `unitCycles` 里的周期配到了饮酒答案（是或否）：没导入过 journal、或导入的时段与单元不重叠——这时调节列
    ///   全是 0，与「导入过、都没喝」分不开，按不可得处理。否则返回配到「是」的全部周期（可为空集：导入过、单元日都没喝）。
    ///   有单元配到了答案、别的单元没配到时，没配到的按「没喝」计（分析器只问「在不在集合里」）——导入的时段只覆盖一部分单元时
    ///   会低估调节效应，这是探索性一项的已知局限。
    public static func alcoholCycles(
        tags: [ExportEnvelope.JournalTag], cycles: [CycleRecord], unitCycles: Set<String>
    ) -> Set<String>? {
        let starts = sortedStarts(cycles)
        guard !starts.isEmpty else { return nil }
        let tolerance = AppCoreConstants.ExperimentData.journalCycleMatchTolerance
        var answered: Set<String> = []
        var yes: Set<String> = []
        for tag in tags where JournalQuestion.classify(tag.question) == .alcohol {
            guard let cycle = nearestCycle(to: tag.cycleStart, in: starts, tolerance: tolerance) else { continue }
            answered.insert(cycle)
            if tag.answeredYes { yes.insert(cycle) }
        }
        guard !answered.isDisjoint(with: unitCycles) else { return nil }
        return yes
    }

    /// 需要引擎输出的周期：单元的分析周期（`unitCycles`），及其按起点排序的下一个周期（远端结局，相距 ≤ 36 h 的才算）。
    public static func neededCycles(units: [ExperimentUnit], cycles: [CycleRecord]) -> Set<String> {
        let sorted = sortedStarts(cycles)
        let unitCycles = Set(unitCycles(units: units, sortedStarts: sorted).values)
        let next = nextCycle(sorted)
        return unitCycles.union(unitCycles.compactMap { next[$0] })
    }

    /// `engineRun` 事件 → 每个周期记录时刻最新的一份输出（只解 `cycles` 里的；解不开的跳过）。事件顺序无关：先按记录时刻、
    /// 再按原下标取最后一条。
    public static func latestOutputs(_ events: [EventLogSnapshot], cycles: Set<String>) -> [String: DailyEngineOutput] {
        var latest: [String: (at: Date, index: Int)] = [:]
        for (index, event) in events.enumerated() where cycles.contains(event.cycleID) {
            if let current = latest[event.cycleID], (current.at, current.index) > (event.recordedAt, index) { continue }
            latest[event.cycleID] = (event.recordedAt, index)
        }
        let decoder = JSONDecoder()
        var outputs: [String: DailyEngineOutput] = [:]
        for (cycle, entry) in latest {
            if let output = try? decoder.decode(DailyEngineOutput.self, from: events[entry.index].detail) {
                outputs[cycle] = output
            }
        }
        return outputs
    }

    // MARK: - 私有

    /// `TimeZone(secondsFromGMT:)` 接受的最大绝对偏移（Foundation 的限制，与 `Calendar.deterministic` 同一个数）。
    private static let maximumOffset: TimeInterval = 18 * 3_600

    /// `starts`（按 (起点, id) 升序）里起点离 `date` 最近、且相差不超过 `tolerance` 的周期 id；等距取较早的。二分找插入点，
    /// 只比它两边的两个。
    private static func nearestCycle(
        to date: Date, in starts: [(start: Date, id: String)], tolerance: TimeInterval
    ) -> String? {
        var low = 0
        var high = starts.count
        while low < high {
            let middle = (low + high) / 2
            if starts[middle].start < date {
                low = middle + 1
            } else {
                high = middle
            }
        }
        // low = 第一个起点 ≥ date 的下标；候选是它与它前一个。
        var best: (distance: TimeInterval, id: String)?
        for index in [low - 1, low] where index >= 0 && index < starts.count {
            let distance = abs(starts[index].start.timeIntervalSince(date))
            guard distance <= tolerance else { continue }
            if let current = best, current.distance <= distance { continue }
            best = (distance, starts[index].id)
        }
        return best?.id
    }

    /// 周期按 (起点, id) 升序的 (起点, id) 表。
    private static func sortedStarts(_ cycles: [CycleRecord]) -> [(start: Date, id: String)] {
        cycles
            .map { (start: $0.start, id: $0.cycleID.rawValue) }
            .sorted { ($0.start, $0.id) < ($1.start, $1.id) }
    }

    /// `starts`（升序）里起点 ≤ `date` 的最后一个的下标，且起点不早于 `date − analysisContextLookback`；没有为 nil。二分找插入点。
    private static func owningIndex(of date: Date, in starts: [(start: Date, id: String)]) -> Int? {
        var low = 0
        var high = starts.count
        while low < high {
            let middle = (low + high) / 2
            if starts[middle].start <= date {
                low = middle + 1
            } else {
                high = middle
            }
        }
        // low = 第一个起点 > date 的下标；所属周期是它前一个。
        guard low > 0 else { return nil }
        let index = low - 1
        guard date.timeIntervalSince(starts[index].start) <= AppCoreConstants.ExperimentData.analysisContextLookback else { return nil }
        return index
    }

    /// unitID → 分析周期：`plannedStart` 所属的周期（`owningIndex`）；周期表里取不到时退回单元记下的 `cycleID`（类型注释）。
    private static func unitCycles(units: [ExperimentUnit], sortedStarts starts: [(start: Date, id: String)]) -> [String: String] {
        var result: [String: String] = [:]
        for unit in units {
            result[unit.unitID] = owningIndex(of: unit.plannedStart, in: starts).map { starts[$0].id } ?? unit.cycleID
        }
        return result
    }

    /// 周期 id → 按 (起点, id) 排序的下一个周期 id；两者起点相距超过 `FeatureRowBuilder.missingCycleGapThreshold` 时没有
    /// （中间缺了至少一夜，下一个周期不是「当夜」）。
    private static func nextCycle(_ starts: [(start: Date, id: String)]) -> [String: String] {
        var next: [String: String] = [:]
        for (current, following) in zip(starts, starts.dropFirst())
        where following.start.timeIntervalSince(current.start) <= FeatureRowBuilder.missingCycleGapThreshold {
            next[current.id] = following.id
        }
        return next
    }

    /// 单元的当地日历日序号（`calendar(for:base:)` 的日历；类型注释 `unitDayIndex`）；纪元构造不出（不可能的公历配置）为 nil。
    private static func localDayIndex(_ unit: ExperimentUnit, calendar base: Calendar) -> Int? {
        let calendar = calendar(for: unit, base: base)
        guard let epoch = epochDay(calendar) else { return nil }
        return calendar.dateComponents([.day], from: epoch, to: calendar.startOfDay(for: unit.plannedStart)).day
    }

    private static func lnRMSSDDeviation(_ output: DailyEngineOutput) -> Double? {
        guard let deviation = output.features[.lnRMSSD]?.deviationFromLevel, deviation.isFinite else { return nil }
        return deviation
    }

    /// `WeekIndex` 纪元（2020-01-06）在 `calendar` 里的当地零点；构造不出（不可能的公历配置）为 nil。
    private static func epochDay(_ calendar: Calendar) -> Date? {
        calendar.date(from: WeekIndex.epochComponents).map { calendar.startOfDay(for: $0) }
    }
}
