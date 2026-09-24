import Foundation
import ModelEngine
import VitalsCore
@testable import Ingestion

/// 阶段 4 Task 3 的手工假日表夹具（判定逻辑不依赖内置真实表）。
///
/// 与 `EngineFixtures` 同一纪元：第 d 天 = 2026-09-(1+d)，2026-09-01 是星期二，默认第 d 天 23:00 UTC 入睡 → 夜锚点日 D = 第 d 天。
/// 仿 CN 的秋季安排（日期是夹具，不是真实通知）：
/// - 假日：09-09（周三，d = 8）；09-25…09-27（周五至周日，d = 24…26）；10-01…10-07（周四至周三，d = 30…36）；
/// - 调休上班：09-20（周日，d = 19）；10-10（周六，d = 39）。
enum HolidayFixtures {
    static let autumn = HolidayCalendar(
        region: "XX", coveredYears: [2026],
        restDays: Set(["2026-09-09", "2026-09-25", "2026-09-26", "2026-09-27"] + (1...7).map { "2026-10-0\($0)" }),
        makeUpWorkdays: ["2026-09-20", "2026-10-10"],
        sources: [HolidaySource(title: "夹具 2026", url: "https://example.invalid", retrievedOn: "2026-09-24")]
    )

    /// 第 d 天的周期号。
    static func id(_ day: Int) -> CycleID { CycleID("\(day + 1)") }

    /// 生产顺序：先按假日表建无标签行，再跑序列器（`EngineService.run` 前半段）。
    static func labelled(
        _ set: EngineFixtures.DaySet, holidays: HolidayCalendar, appleDailies: [CycleID: AppleDailyRecord] = [:]
    ) -> (rows: [FeatureRow], labels: [CycleID: Set<ContextLabel>]) {
        let rows = FeatureRowBuilder.rows(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries,
            appleDailies: appleDailies, labels: [:], holidays: holidays
        )
        let labels = ContextLabelSequencer.labels(
            cycles: set.cycles, sleeps: set.sleeps, recoveries: set.recoveries, rows: rows, holidays: holidays
        )
        return (rows, labels)
    }
}
