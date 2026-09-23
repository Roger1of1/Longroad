import Foundation
import Testing
@testable import VitalsCore

@Suite("确定性统计：描述统计")
struct DeterministicStatsTests {

    /// 全局约束：浮点断言用 abs(a−b) <= tol，容差在每条断言处说明。
    private func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
        abs(a - b) <= tolerance
    }

    // MARK: - 描述统计

    @Test("中位数：奇数取中、偶数取中间两数平均、乱序输入、空数组 nil")
    func medianHandlesParityOrderAndEmpty() {
        #expect(DeterministicStats.median([5, 1, 3]) == 3)
        #expect(DeterministicStats.median([4, 1, 3, 2]) == 2.5)
        #expect(DeterministicStats.median([7]) == 7)
        #expect(DeterministicStats.median([]) == nil)
    }

    @Test("MAD 是绝对偏差的中位数，不乘 1.4826，空数组 nil")
    func madIsUnscaled() {
        // 偏差 [2,1,0,1,97] 的中位数是 1；若乘了 1.4826 会得到 1.4826。
        #expect(DeterministicStats.mad([1, 2, 3, 4, 100], center: 3) == 1)
        #expect(DeterministicStats.mad([2, 2, 2], center: 2) == 0)
        #expect(DeterministicStats.mad([], center: 0) == nil)
    }

    @Test("均值：普通数组与空数组")
    func meanHandlesEmpty() {
        #expect(DeterministicStats.mean([1, 2, 3, 4]) == 2.5)
        #expect(DeterministicStats.mean([]) == nil)
    }

    @Test("样本标准差用 n−1 分母，n<2 返回 nil")
    func sampleSDUsesBesselCorrection() throws {
        // [2,4,4,4,5,5,7,9]：总体 SD 恰为 2，样本 SD = √(32/7) = 2.138089935299395。
        // 若误用 n 分母会得到 2.0，差 0.138，远大于容差 1e-12（√ 与除法的舍入量级）。
        let sd = try #require(DeterministicStats.sampleSD([2, 4, 4, 4, 5, 5, 7, 9]))
        #expect(isApproximatelyEqual(sd, 2.138089935299395, tolerance: 1e-12))
        #expect(DeterministicStats.sampleSD([3, 3, 3]) == 0)
        #expect(DeterministicStats.sampleSD([1]) == nil)
        #expect(DeterministicStats.sampleSD([]) == nil)
    }

    @Test("分位数按 p·(n−1) 秩线性插值，p 取 [0,1]，端点与越界")
    func percentileInterpolatesLinearly() {
        let xs: [Double] = [30, 10, 40, 20]
        #expect(DeterministicStats.percentile(xs, 0) == 10)
        #expect(DeterministicStats.percentile(xs, 1) == 40)
        #expect(DeterministicStats.percentile(xs, 0.5) == 25)
        // 秩 0.25·3 = 0.75 → 10 + 0.75·(20−10) = 17.5。最近邻法会给 20，可区分。
        #expect(DeterministicStats.percentile(xs, 0.25) == 17.5)
        // 秩 0.9·3 = 2.7 → 30 + 0.7·10 = 37：若 p 被当成 0–100 解释，0.9 会落在最小值附近。
        #expect(DeterministicStats.percentile(xs, 0.9) == 37)
        #expect(DeterministicStats.percentile([9], 0.3) == 9)
        #expect(DeterministicStats.percentile([], 0.5) == nil)
        #expect(DeterministicStats.percentile([1, 2], 1.1) == nil)
        #expect(DeterministicStats.percentile([1, 2], -0.1) == nil)
        #expect(DeterministicStats.percentile([1, 2], .nan) == nil)
    }
}
