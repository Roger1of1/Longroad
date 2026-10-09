import Foundation
import ModelEngine

/// 周期模型变了之后从哪一行起受影响（阶段 7 Task 12，裁定 R-P7-21）。纯函数，不 import Storage：`EngineService` 与回放实验室
///（`UserReplay`，Linux 自查也编）共用这一份。
public enum CycleModelResume {
    /// 两个周期模型在 `rows[0...last]` 里最早会让引擎输入不同的那一行（计划 Task 12 的接口
    /// `earliestAffectedDay(old:new:rows:)`）：`CycleModel.earliestDifference` 给出的日子所在的第一行——夜锚点不早于它的第一行；
    /// 模型相同、或不同的输入都晚于 `rows[last]` 那一夜时 nil。
    public static func earliestAffectedDay(old: CycleModel?, new: CycleModel?, rows: [FeatureRow], through last: Int) -> Int? {
        guard last >= 0, !rows.isEmpty, let date = CycleModel.earliestDifference(old, new) else { return nil }
        let upper = min(last, rows.count - 1)
        // 夜锚点单调不减：二分找第一行「与该日相隔 ≥ 0 天」。
        var low = 0
        var high = upper + 1
        while low < high {
            let middle = (low + high) / 2
            if CycleModel.days(from: date, to: CycleModel.nightDate(of: rows[middle])) >= 0 {
                high = middle
            } else {
                low = middle + 1
            }
        }
        return low <= upper ? low : nil
    }
}
