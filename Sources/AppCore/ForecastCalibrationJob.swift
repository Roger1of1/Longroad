import Foundation
import os
import SceneEngine
import Storage
import VitalsCore

/// 精神预报的自评校准（规格 10.3「校准」；阶段 4 计划 Task 11）：`WeeklyJobRunner` 每 4 周（`everyWeeks`）在那周第一次结算成功后调它。
///
/// 一次运行（第 w 周）：
/// 1. 截止 = 第 w 周周一 00:00（与实验周分析同一个周起点，`ExperimentAnalysisJob.weekStart`）。只读 `[截止 − 26 周, 截止)` 内
///    记录的 `forecastLabel` 事件（解不开的跳过并记日志），校准的 `now` 也取截止——结果只取决于库里的数据与周序号，同一库同一周
///    重跑逐位相同，与哪一刻跑无关。截止之后才点的自评（参考时刻在截止之前）留给下一轮。
/// 2. `ForecastCalibrator.step`：距上次 < 4 周或有效标签 < 40 条 → 什么也不写（状态逐位不变，个人参数与规格初值或上次结果相同）。
/// 3. 跑了：先落一条 `forecastCalibration`（detail = 运行记录，挂在最新结算的周期上，记录时刻取注入的 `now`），再存个人参数
///    （`"forecast.calibration"`）。任何一步失败都抛出——运行器不记本周，下次结算补跑。
///
/// 幂等：状态存入后同一周重跑，`lastRunAt` 就是截止，距上次 0 天，不跑。事件落库后、状态存入前进程被杀，补跑会把同一轮
///（逐位相同的）运行再记一条，参数不会多挪一格（状态没存，补跑从同一个旧状态出发）。
public struct ForecastCalibrationJob: WeeklyJob {
    public static let jobID = "forecastCalibration"

    public var id: String { Self.jobID }
    public var everyWeeks: Int { SceneConstants.Forecast.Calibration.intervalWeeks }

    private let store: VitalsStore
    private let defaults: SharedDefaults
    private let calendar: Calendar
    private let now: @Sendable () -> Date
    private static let logger = Logger(subsystem: "com.thinkspace.dualvitals", category: "forecast")
    private static let secondsPerWeek: TimeInterval = 7 * 86_400

    /// - `calendar`：与运行器同一个日历（周一换周）；组合根传 app 的日历。
    /// - `now`：只用作事件的记录时刻。
    public init(store: VitalsStore, defaults: SharedDefaults, calendar: Calendar, now: @escaping @Sendable () -> Date) {
        self.store = store
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
    }

    public func run(weekIndex: Int) async throws {
        guard let cutoff = ExperimentAnalysisJob.weekStart(weekIndex, calendar: calendar) else {
            throw ExperimentAnalysisJob.WeekStartUnavailable(weekIndex: weekIndex)
        }
        let state = ForecastCalibrationState.load(from: defaults)
        let windowStart = cutoff.addingTimeInterval(-Double(ForecastCalibrator.labelWindowWeeks) * Self.secondsPerWeek)
        let events = try await store.events(kind: AppCoreConstants.ForecastCalibration.labelEventKind, from: windowStart, to: cutoff)
        let labels = events.compactMap(Self.decode)
        let (next, run) = ForecastCalibrator.step(state: state, labels: labels, now: cutoff)
        guard let run else {
            Self.logger.info("精神预报校准第 \(weekIndex, privacy: .public) 周不跑（距上次不足 4 周或有效标签不足 40 条；窗内 \(labels.count, privacy: .public) 条）")
            return
        }
        let cycleID = try await store.latestSettlement()?.cycleID ?? ""
        try await store.appendEvent(
            cycleID: cycleID, kind: AppCoreConstants.ForecastCalibration.runEventKind,
            detail: try CanonicalJSON.encode(run), at: now()
        )
        try next.save(to: defaults)
        if run.to != run.from {
            Self.logger.notice("精神预报个人参数移动一步（\(run.labels, privacy: .public) 条标签）")
        }
    }

    private static func decode(_ event: EventLogSnapshot) -> ForecastLabel? {
        do {
            return try CanonicalJSON.decode(ForecastLabel.self, from: event.detail)
        } catch {
            logger.error("forecastLabel 事件解不开，这一轮跳过它：\(String(describing: error), privacy: .public)")
            return nil
        }
    }
}
