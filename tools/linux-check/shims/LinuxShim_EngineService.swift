import Foundation
import ModelEngine

// 云端 Linux 自查的替身（tools/linux-check，不进仓库的任何 target）：真的 `EngineService` 是 import Storage 的 actor；
// 回放实验室只用它的纯函数 `earliestAffectedDay`。函数体与 Sources/Ingestion/EngineService.swift 逐字相同，改那边时一起改。
public enum EngineService {
    public static func earliestAffectedDay(old: CycleModel?, new: CycleModel?, rows: [FeatureRow], through last: Int) -> Int? {
        guard last >= 0, !rows.isEmpty, let date = CycleModel.earliestDifference(old, new) else { return nil }
        let upper = min(last, rows.count - 1)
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
