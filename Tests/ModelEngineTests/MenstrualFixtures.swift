import Foundation
import VitalsCore
@testable import ModelEngine

/// 阶段 7 Task 12 的合成周期夹具：`makeSyntheticRows` 的平静序列（夜锚点 = 2026-01-04 起每天一夜，+08:00），经期起点每 `length` 天一次
///（从第 `first` 夜起），真黄体 = 每个周期下次开始前 `lutealNights` 夜；黄体夜的睡眠 RHR 加 `rhrLift`、皮温加 `skinLift`。
/// LUTEAL 标签按周期模型打（与 `ContextLabelSequencer` 的 `cycle:` 同一判据），模型的周期长后备 = `length`。
enum MenstrualFixtures {

    static let female = UserProfile(sex: .female, ageYears: 32, isRegularlyTrained: false, menstrualCycleLengthDays: 28)
    static let untrackedFemale = UserProfile(sex: .female, ageYears: 32, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
    static let male = UserProfile(sex: .male, ageYears: 32, isRegularlyTrained: false, menstrualCycleLengthDays: nil)

    struct Fixture {
        let rows: [FeatureRow]
        let model: CycleModel
        /// 真黄体夜的行下标。
        let trueLuteal: Set<Int>
    }

    /// 第 `row` 行那一夜的当地日零点。
    static func night(_ rows: [FeatureRow], _ row: Int) -> Date {
        CycleModel.nightDate(of: rows[row])
    }

    static func cycles(
        days: Int, seed: UInt64 = 71, length: Int = 28, first: Int = 3, lutealNights: Int = 13,
        rhrLift: Double = 3, skinLift: Double = 0.3, status: ReproductiveStatusCoverage = .unavailable,
        labelled: Bool = true
    ) -> Fixture {
        var rows = makeSyntheticRows(days: days, seed: seed)
        let startRows = Array(stride(from: first, to: days + length, by: length))
        let model = CycleModel(
            periodStarts: startRows.filter { $0 < days }.map { night(rows, $0) },
            fallbackCycleLengthDays: Double(length), reproductiveStatus: status
        )
        var trueLuteal: Set<Int> = []
        for next in startRows.dropFirst() {
            let lower = max(0, next - lutealNights)
            let upper = min(next, days)
            guard lower < upper else { continue }
            for index in lower..<upper {
                trueLuteal.insert(index)
            }
        }
        for index in trueLuteal.sorted() {
            rows = rows.editing(index) { row in
                row.sleepRHR = row.sleepRHR.map { $0 + rhrLift }
                row.skinTemp = row.skinTemp.map { $0 + skinLift }
            }
        }
        if labelled {
            rows = rows.map { row in
                guard model.phase(atNight: row).isLuteal else { return row }
                return row.adding(labels: [.luteal])
            }
        }
        return Fixture(rows: rows, model: model, trueLuteal: trueLuteal)
    }
}
