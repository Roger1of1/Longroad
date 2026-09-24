import Foundation
import VitalsCore

/// 当地钟点分钟 [0, 1440) 上的环形统计：入睡时刻偏离（B 的来源）与睡眠中点中位（X）。
public enum CircularMinutes {

    /// 环形中位数，与 `CovariateBuilder.medianSleepOnsetSecondsOfDay` 同一算法（测试在同一组夜上对拍）：
    /// 排序后在环上找**最大空档**（入睡时刻聚在夜里，最大空档就是白天），并列取排序后最靠前的那个（严格 `>`）；从空档处剪开、
    /// 把绕回开头的样本加一天展开成线段，取线性中位数（`DeterministicStats.median`，偶数个取中间两数平均），再归一回 [0, 1440)。
    /// 偶数个样本的中位可能落在半分钟上，向下取整到分钟。输入先按模 1440 归一；空数组返回 nil。输入顺序无关。
    public static func median(_ minutes: [Int]) -> Int? {
        let day = ActionConstants.minutesPerDay
        let sorted = minutes.map { normalized($0) }.sorted()
        guard !sorted.isEmpty else { return nil }
        let count = sorted.count

        // 最大空档在 sorted[cutAfter] 与它的环形后继之间；cutAfter == count − 1 时空档跨午夜回到 sorted[0]。
        var cutAfter = count - 1
        var largestGap = -1
        for index in 0..<count {
            let successor = index == count - 1 ? sorted[0] + day : sorted[index + 1]
            let gap = successor - sorted[index]
            if gap > largestGap {
                largestGap = gap
                cutAfter = index
            }
        }

        // 从空档之后开始沿环展开；绕回到数组开头的样本加一天。
        let start = (cutAfter + 1) % count
        let unwrapped: [Double] = (0..<count).map { offset in
            let position = start + offset
            return Double(position < count ? sorted[position] : sorted[position - count] + day)
        }
        guard let median = DeterministicStats.median(unwrapped) else { return nil }
        return normalized(Int(median.rounded(.down)))
    }

    /// `a − b` 在环上的带符号差，落在 (−720, 720]：晚为正。恰差半天记 +720。
    public static func signedDifference(_ a: Int, from b: Int) -> Int {
        let day = ActionConstants.minutesPerDay
        let forward = normalized(a - b)
        return forward > day / 2 ? forward - day : forward
    }

    /// 模 1440 归一到 [0, 1440)（负数也落在区间内）。
    static func normalized(_ minute: Int) -> Int {
        let day = ActionConstants.minutesPerDay
        let remainder = minute % day
        return remainder < 0 ? remainder + day : remainder
    }
}
