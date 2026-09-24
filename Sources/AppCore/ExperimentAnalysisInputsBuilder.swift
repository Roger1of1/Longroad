import Experiment
import Foundation
import Ingestion
import ModelEngine
import Storage
import VitalsCore

/// 周分析的输入整理（阶段 4 Task 10）：单元表 + 引擎输出 + 周期记录 → `AnalysisInputs`。纯函数，同一输入逐位同一结果。
///
/// - **引擎输出**：每个周期取记录时刻最新的一条 `engineRun`（同一周期会有多条：次日清晨的运行会重写前一天，带次夜的改标，
///   `EngineService` 的约定「消费方取 recordedAt 最新的一条」）。只解单元用得到的周期（单元的周期与它的下一个周期），解不开的跳过。
/// - `dayLabels` / `acuteCandidateCycles` / `morningDeviation`：单元所在周期的最新输出的 `labels`、`acuteIsYellow`、
///   ln rMSSD 的 `deviationFromLevel`（规格 9.2「当日不带 EXOGENOUS / TRAVEL / TRANSIENT_IMMUNE」「急性层 R2 未激活」、远端协变量）。
///   取不到输出的周期按无标签、非急性、无当晨偏离。
/// - `nextCycleDeviation`：周期按起点排序后的**下一个周期**的 ln rMSSD `deviationFromLevel`（规格 9.2 远端次要结局「当夜 d_t」：
///   会话所在周期之后那一夜）。下一个周期还没有、或它没有输出 → 缺键（该日不进远端分析）。
/// - `unitDayIndex`：会话开始时刻在 `calendar` 里的当地日历日序号（自 `WeekIndex` 纪元 2020-01-06 起的日数；相邻日差 1，空日照样占号）。
///   组合根传 app 的日历：跨时区旅行时按手机当前时区归日。
/// - `alcoholCycles`：WHOOP 数据导出导入的 journal 标签（规格 11.7，`VitalsStore.journalTags`）里 Alcohol 一问答「是」的周期
///   （`alcoholCycles(tags:cycles:unitCycles:)`，规格 9.2「把 Alcohol = yes 作为事后分层变量」）。没有任何单元的周期带饮酒一问的
///   答案（没导入过、或导入的时段与单元不重叠）→ nil，调节分析不出 alcohol 一项；它只是探索性的次要分析，永不驱动回写。
public enum ExperimentAnalysisInputsBuilder {

    /// - `journalTags`：单元所在时段的 journal 标签（任意五问、任意顺序；只看饮酒一问）。缺省空 = 没导入过 journal。
    public static func inputs(
        units: [ExperimentUnit], outputs: [String: DailyEngineOutput], cycles: [CycleRecord], calendar: Calendar,
        journalTags: [ExportEnvelope.JournalTag] = []
    ) -> AnalysisInputs {
        let unitCycles = Set(units.map(\.cycleID))
        let next = nextCycle(cycles)
        var dayLabels: [String: Set<ContextLabel>] = [:]
        var acute: Set<String> = []
        var morning: [String: Double] = [:]
        var nextDeviation: [String: Double] = [:]
        for cycle in unitCycles {
            if let output = outputs[cycle] {
                dayLabels[cycle] = output.labels
                if output.acuteIsYellow { acute.insert(cycle) }
                if let deviation = lnRMSSDDeviation(output) { morning[cycle] = deviation }
            }
            if let following = next[cycle], let output = outputs[following], let deviation = lnRMSSDDeviation(output) {
                nextDeviation[cycle] = deviation
            }
        }
        var dayIndex: [String: Int] = [:]
        if let epoch = epochDay(calendar) {
            for unit in units {
                let day = calendar.startOfDay(for: unit.plannedStart)
                if let days = calendar.dateComponents([.day], from: epoch, to: day).day {
                    dayIndex[unit.unitID] = days
                }
            }
        }
        return AnalysisInputs(
            units: units,
            dayLabels: dayLabels,
            acuteCandidateCycles: acute,
            nextCycleDeviation: nextDeviation,
            morningDeviation: morning,
            alcoholCycles: alcoholCycles(tags: journalTags, cycles: cycles, unitCycles: unitCycles),
            unitDayIndex: dayIndex
        )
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
        let starts = cycles
            .map { (start: $0.start, id: $0.cycleID.rawValue) }
            .sorted { ($0.start, $0.id) < ($1.start, $1.id) }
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

    /// 需要引擎输出的周期：单元所在的周期，及其按起点排序的下一个周期（远端结局）。
    public static func neededCycles(units: [ExperimentUnit], cycles: [CycleRecord]) -> Set<String> {
        let unitCycles = Set(units.map(\.cycleID))
        let next = nextCycle(cycles)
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

    /// 周期 id → 按 (起点, id) 排序的下一个周期 id。
    private static func nextCycle(_ cycles: [CycleRecord]) -> [String: String] {
        let sorted = cycles.sorted { ($0.start, $0.cycleID.rawValue) < ($1.start, $1.cycleID.rawValue) }
        var next: [String: String] = [:]
        for (current, following) in zip(sorted, sorted.dropFirst()) {
            next[current.cycleID.rawValue] = following.cycleID.rawValue
        }
        return next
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
