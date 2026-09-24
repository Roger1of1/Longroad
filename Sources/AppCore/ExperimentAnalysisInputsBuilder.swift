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
/// - `alcoholCycles`：nil（本版不读 journal：Storage 还没有按周期查 `JournalTag` 的入口，调节分析里的 alcohol 一项因此不出；
///   它只是探索性的次要分析，永不驱动回写）。
public enum ExperimentAnalysisInputsBuilder {

    public static func inputs(
        units: [ExperimentUnit], outputs: [String: DailyEngineOutput], cycles: [CycleRecord], calendar: Calendar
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
            alcoholCycles: nil,
            unitDayIndex: dayIndex
        )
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
