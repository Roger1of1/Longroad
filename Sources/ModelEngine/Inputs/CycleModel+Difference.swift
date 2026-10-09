import Foundation
import VitalsCore

extension CycleModel {
    /// 两个周期模型从哪一天起可能给出不同的相位、角度或相位偏移（阶段 7 Task 12，裁定 R-P7-21、R-P7-M6）：
    /// - 经期起点不同：最早一个只在一边出现的起点（as-of，R-P7-M1：第 n 夜的相位只看不晚于 n 的起点与区间，相位偏移只看不晚于 n − 7 的起点，
    ///   所以更早的夜两边完全相同）；
    /// - 生殖区间不同：最早一个只在一边出现的区间的开始（门控只作用在区间之内与其后，改了结束日同样从这个区间的开始算，偏早是安全的方向）；
    /// - 档案周期长或「读没读到区间」不同：从头（`.distantPast`）——它们作用在所有夜上。
    /// 两边相同返回 nil。`nil` 模型当作没有起点、没有区间（锚定规则下两者给出的每夜输入相同：相位未知、偏移为先验）。
    public static func earliestDifference(_ old: CycleModel?, _ new: CycleModel?) -> Date? {
        guard old != new else { return nil }
        let lhs = old ?? CycleModel(periodStarts: [], fallbackCycleLengthDays: new?.fallbackCycleLengthDays, reproductiveStatus: .unavailable)
        let rhs = new ?? CycleModel(periodStarts: [], fallbackCycleLengthDays: old?.fallbackCycleLengthDays, reproductiveStatus: .unavailable)
        if old != nil, new != nil {
            guard lhs.fallbackCycleLengthDays == rhs.fallbackCycleLengthDays,
                  lhs.reproductiveStatus.isAvailable == rhs.reproductiveStatus.isAvailable else { return .distantPast }
        }
        var candidates: [Date] = []
        let leftStarts = Set(lhs.periodStarts)
        let rightStarts = Set(rhs.periodStarts)
        if let start = leftStarts.symmetricDifference(rightStarts).min() {
            candidates.append(start)
        }
        let leftGates = Set(lhs.gates)
        let rightGates = Set(rhs.gates)
        if let gate = leftGates.symmetricDifference(rightGates).map(\.start).min() {
            candidates.append(gate)
        }
        // 输入相同而对象不等只剩「一边 nil、另一边为空」：每夜输入相同。
        return candidates.min()
    }
}
