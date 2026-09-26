import Experiment
import Foundation
import Ingestion
import ModelEngine
import Storage
import VitalsCore

/// 周分析的输入整理（阶段 4 Task 10；收口修正 M1、M2 与相邻周期、时区两处接缝）：单元表 + 引擎输出 + 周期记录 + 快照改标
/// → `AnalysisInputs`。纯函数，同一输入逐位同一结果。
///
/// - **单元的分析行**（`unitCycleID`，收口 M1；R4-C-3 起按引擎的行对齐）：按单元的 `plannedStart` 取它所在的**引擎行**
///   （`owningRow`：`FeatureRowLocator`，与 `FeatureRowBuilder` 插占位行同一规则——同一 36 h 阈值、同一占位日期口径）。某晚没戴
///   WHOOP 时 WHOOP 的周期会拉长到下一次入睡，引擎在空洞里插占位行；按「起点 ≤ plannedStart 的最后一个周期」归属会把没戴那晚之后
///   那天的会话挂到拉长的前一周期上、套用前一晚的标签与急性判定，按行归属则落在占位行（`missing-yyyy-MM-dd`）上。锚定那一行的真实
///   周期早于 plannedStart 超过 `AppCoreConstants.ExperimentData.analysisContextLookback` 的不算。单元计划时记下的 `cycleID` 只作
///   审计：那是计划那一刻库里的行，周期还没落库时开的会话会挂到前一天。分析时定位不到（库里没有那一段）才退回它。
/// - **占位行上的单元**（R4-C-3）：标签与急性按「无信息」——占位行的引擎输出（引擎为每一行都写 `engineRun`，占位行号就是它的
///   `cycleID`）按构造没有观测来的标签（`ContextLabelSequencer` 不给占位行打标签）、急性恒不黄（R2 要当夜的正向证据，缺观测视为
///   不成立）、没有当晨偏离；输出还没写（下一个真实周期还没落库、引擎还没跑到这一行）同样按无标签、非急性。所以按规格 9.2 与
///   `UnitEligibility` 的现有口径（排除要正向证据：当日**带**排除标签、R2 **激活**）**合格**。理由：臂的分配与戴不戴 WHOOP 独立
///  （p 固定），纳入不引入偏倚；近端结局（自评、Apple Watch 段心率）与 WHOOP 无关；挂到前一周期并不更「知道」这一天，只是把
///   隔了一夜的急性判定错套过来。唯一照用的是事后改标（`relabels[dayIndex]`）：R3 撤销簇覆盖到簇内没戴的一夜时，引擎把这一行
///   改标 TRANSIENT_IMMUNE，这一天按规格 9.2 排除——这是引擎对这一行的判定，不是借前一晚的。另一个例外是 TRAVEL（R4-C-4，
///   见下面「占位行上的 TRAVEL」）：旅行不需要当夜的观测。
/// - **引擎输出**：每一行取记录时刻最新的一条 `engineRun`（同一周期会有多条：次日清晨的运行会重写前一天，
///   `EngineService` 的约定「消费方取 recordedAt 最新的一条」）。只解单元用得到的行（分析行与它的下一行），解不开的跳过。
/// - `dayLabels`（收口 M2）：分析行最新输出的**有效标签**（`effectiveLabels`）= `labels` 去掉 R1a 当夜的临时 EXOGENOUS
///   （`acute == .exogenousSingleNight`：次夜确认前只是掩码），再并上快照的事后改标 `relabels[dayIndex]`（R1b 次夜确认的
///   EXOGENOUS、R3 撤销簇的 TRANSIENT_IMMUNE；与 `EngineService.currentRelabels()` 同一来源）。只看 `labels` 时 TRANSIENT_IMMUNE
///   永不出现（改标是事后的，当天的输出不知道），未被确认的临时 EXOGENOUS 却永久排除。
/// - `acuteCandidateCycles` / `morningDeviation`：分析行最新输出的 `acuteIsYellow`、ln rMSSD 的 `deviationFromLevel`
///   （规格 9.2「急性层 R2 未激活」、远端协变量）。取不到输出的行按无标签、非急性、无当晨偏离。
/// - `nextCycleDeviation`：分析行在引擎行序列里的**下一行**的 ln rMSSD `deviationFromLevel`（规格 9.2 远端次要结局「当夜 d_t」：
///   会话所在那一天之后那一夜；`FeatureRowLocator.row(after:)`）。占位行上的单元取占位的下一行。下一行是占位行（那一夜没戴，
///   与下一个真实周期相距超过 `FeatureRowBuilder.missingCycleGapThreshold`）→ 缺键；下一行还没有、或它没有输出同样缺键
///  （该日不进远端分析）。
/// - `unitDayIndex`：会话开始时刻的当地日历日序号（自 `WeekIndex` 纪元 2020-01-06 起的日数；相邻日差 1，空日照样占号）。
///   按单元计划时记下的时区偏移归日（`calendar(for:base:)`）：之后换时区、重启，历史单元的日序号不变。本字段之前落库的单元
///   没有偏移，用 `calendar`（组合根传 app 的日历）。
/// - `alcoholAnswers`：WHOOP 数据导出导入的 journal 标签（规格 11.7，`VitalsStore.journalTags`）里 Alcohol 一问的答案，按周期
///   （`alcoholAnswers(tags:cycles:unitCycles:)`，规格 9.2「把 Alcohol = yes 作为事后分层变量」）。没有任何单元的分析行带饮酒一问的
///   答案（没导入过、或导入的时段与单元不重叠）→ nil，调节分析不出 alcohol 一项；它只是探索性的次要分析，永不驱动回写。
///   journal 按 WHOOP 的真实周期对齐，占位行没有答案（没戴那一夜 WHOOP 的周期拉长，那一问记在前一周期上）；导入时段之外的周期同样
///   没有。没有答案的单元不进 alcohol 调节项的拟合（阶段 4 收口遗留项：原先按「没喝」计，把不知道的日子并进了参照组）。
/// - 占位行上的 TRAVEL（裁定 R4-C-4）：占位行本身没有引擎标签，但旅行倒计时在这一行仍未走完、或空洞两端的时区偏移变化足以触发 TRAVEL
///  （旅行发生在没戴的那几天里）时，这一行的 `dayLabels` 并上 TRAVEL，该日单元按规格 9.2 排除（`PlaceholderTravel`，与引擎的
///   标签序列器同一个倒计时）。只在这里判，不改引擎的标签表。
public enum ExperimentAnalysisInputsBuilder {

    /// - `journalTags`：单元所在时段的 journal 标签（任意五问、任意顺序；只看饮酒一问）。缺省空 = 没导入过 journal。
    /// - `relabels`：引擎快照的事后改标（`EngineSnapshot.relabels`，键 = 绝对行下标 = `DailyEngineOutput.dayIndex`）。缺省空。
    public static func inputs(
        units: [ExperimentUnit], outputs: [String: DailyEngineOutput], cycles: [CycleRecord], calendar: Calendar,
        journalTags: [ExportEnvelope.JournalTag] = [], relabels: [Int: ContextLabel] = [:]
    ) -> AnalysisInputs {
        let locator = FeatureRowLocator(cycles: cycles)
        let rows = unitRows(units: units, locator: locator)
        let unitCycle = rows.cycles
        let analysisCycles = Set(unitCycle.values)
        let next = nextRealRows(of: rows.slots, locator: locator)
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
        // R4-C-4：旅行途中没戴 WHOOP 的占位日按 TRAVEL（类型注释）。只有单元落在占位行上时才建倒计时。
        let placeholders = rows.slots.values.filter(\.isPlaceholder)
        if !placeholders.isEmpty {
            let travel = PlaceholderTravel(cycles: cycles)
            for slot in placeholders where travel.isTravelling(slot) {
                dayLabels[slot.cycleID.rawValue, default: []].insert(.travel)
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
            alcoholAnswers: alcoholAnswers(tags: journalTags, cycles: cycles, unitCycles: analysisCycles),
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

    /// `date` 所在的引擎行（类型注释「单元的分析行」，R4-C-3）：真实周期或占位行，与 `FeatureRowBuilder` 同一规则
    ///（`FeatureRowLocator.row(containing:)`）；锚定它的真实周期早于 `date − analysisContextLookback` 或早于第一个周期时为 nil。
    /// 计划（`ExperimentUnitService`）与分析用同一条规则。
    public static func owningRow(of date: Date, in cycles: [CycleRecord]) -> FeatureRowSlot? {
        owningRow(of: date, locator: FeatureRowLocator(cycles: cycles))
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

    /// journal 标签 → 饮酒一问的答案，按周期（`AnalysisInputs.alcoholAnswers`：cycleID → 是否答「是」）。
    ///
    /// - 只看饮酒一问（`JournalQuestion.classify == .alcohol`，按关键词认，措辞改版不丢）。
    /// - 对齐（规格 11.7「按 cycle 起止时间与 API 的 cycle.id 对齐」）：每条标签配 `cycles` 里起点离它的 `cycleStart` 最近的周期，
    ///   相差超过 `AppCoreConstants.ExperimentData.journalCycleMatchTolerance` 的丢掉（库里没有那个周期）；等距取起点较早的（确定性）。
    /// - 同一周期有多条饮酒答案（问题改版前后各一条）时任一为「是」即是。
    /// - 返回 nil ⇔ 没有一个 `unitCycles` 里的周期配到了饮酒答案（是或否）：没导入过 journal、或导入的时段与单元不重叠——这时调节项
    ///   没有一个可知的单元，按不可得处理。否则返回全部配到答案的周期（导入过、单元日都没喝时全是 false）。配不到答案的周期
    ///  （占位行、导入时段之外）不在字典里：分析器把这些单元排除在 alcohol 调节项的拟合之外，不按「没喝」计。
    public static func alcoholAnswers(
        tags: [ExportEnvelope.JournalTag], cycles: [CycleRecord], unitCycles: Set<String>
    ) -> [String: Bool]? {
        let answers = journalAnswers(.alcohol, tags: tags, cycles: cycles)
        guard unitCycles.contains(where: { answers[$0] != nil }) else { return nil }
        return answers
    }

    /// 五问之一的答案，按周期（cycleID → 是否答「是」）：对齐与合并同 `alcoholAnswers`（最近起点、容差内、任一为「是」即是）；配不到答案的
    /// 周期不在字典里。准备度解释（T20）的饮酒 / 晚间咖啡因也用它。
    public static func journalAnswers(
        _ question: JournalQuestion, tags: [ExportEnvelope.JournalTag], cycles: [CycleRecord]
    ) -> [String: Bool] {
        let starts = sortedStarts(cycles)
        guard !starts.isEmpty else { return [:] }
        let tolerance = AppCoreConstants.ExperimentData.journalCycleMatchTolerance
        var answers: [String: Bool] = [:]
        for tag in tags where JournalQuestion.classify(tag.question) == question {
            guard let cycle = nearestCycle(to: tag.cycleStart, in: starts, tolerance: tolerance) else { continue }
            answers[cycle] = (answers[cycle] ?? false) || tag.answeredYes
        }
        return answers
    }

    /// 需要引擎输出的行：单元的分析行（可为占位行），及其下一行里的真实周期（远端结局；下一行是占位行时没有当夜 d，不取）。
    public static func neededCycles(units: [ExperimentUnit], cycles: [CycleRecord]) -> Set<String> {
        let locator = FeatureRowLocator(cycles: cycles)
        let rows = unitRows(units: units, locator: locator)
        let unitCycles = Set(rows.cycles.values)
        let next = nextRealRows(of: rows.slots, locator: locator)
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

    /// `date` 所在的引擎行，锚定它的真实周期不早于 `date − analysisContextLookback`（类型注释「单元的分析行」）。
    private static func owningRow(of date: Date, locator: FeatureRowLocator) -> FeatureRowSlot? {
        locator.row(containing: date, anchoredWithin: AppCoreConstants.ExperimentData.analysisContextLookback)
    }

    /// unitID → 分析行的 id（定位不到时退回单元记下的 `cycleID`，类型注释），与定位到的行（id → 行，只含定位到的）。
    private static func unitRows(
        units: [ExperimentUnit], locator: FeatureRowLocator
    ) -> (cycles: [String: String], slots: [String: FeatureRowSlot]) {
        var cycles: [String: String] = [:]
        var slots: [String: FeatureRowSlot] = [:]
        for unit in units {
            guard let slot = owningRow(of: unit.plannedStart, locator: locator) else {
                cycles[unit.unitID] = unit.cycleID
                continue
            }
            cycles[unit.unitID] = slot.cycleID.rawValue
            slots[slot.cycleID.rawValue] = slot
        }
        return (cycles, slots)
    }

    /// 分析行 id → 它在引擎行序列里的下一行的 id，只收真实周期（`FeatureRowLocator.row(after:)`）：下一行是占位行说明那一夜没戴，
    /// 没有「当夜」；还没有下一行（库里之后没有周期）同样不收。
    private static func nextRealRows(of slots: [String: FeatureRowSlot], locator: FeatureRowLocator) -> [String: String] {
        var next: [String: String] = [:]
        for (id, slot) in slots {
            if let following = locator.row(after: slot), !following.isPlaceholder {
                next[id] = following.cycleID.rawValue
            }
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
