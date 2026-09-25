import Foundation
import Testing
@testable import HealthKitSource

/// 阶段 7 Task 4：白天零步心率的日聚合（`ZeroStepHeartRate.aggregate`，纯函数）。
@Suite("零步心率日聚合")
struct ZeroStepHeartRateTests {

    /// 07:00–23:00 的白天窗（192 个 5 分钟桶）。
    private let window = Date(timeIntervalSince1970: 7 * 3600)..<Date(timeIntervalSince1970: 23 * 3600)

    private func bucket(_ index: Int) -> Date {
        window.lowerBound.addingTimeInterval(Double(index) * HealthKitSource.heartRateBucketLength)
    }

    /// 第 `indices` 个桶的心率均值（第 k 个取 `value(k)`）。
    private func heart(_ indices: Range<Int>, value: (Int) -> Double = { 60 + Double($0 % 7) }) -> [Date: Double] {
        Dictionary(uniqueKeysWithValues: indices.map { (bucket($0), value($0)) })
    }

    @Test("零步心率：步数 > 0 的桶不计；只取有心率的零步桶的中位")
    func onlyZeroStepBucketsWithHeartRateCount() {
        // 前 30 个桶静坐（心率 60…66 循环，步数和 0），后 30 个桶在走路（心率 110、步数 400）。
        let heartRate = heart(0..<30).merging(heart(30..<60) { _ in 110 }) { first, _ in first }
        var steps = Dictionary(uniqueKeysWithValues: (0..<30).map { (bucket($0), 0.0) })
        steps.merge(Dictionary(uniqueKeysWithValues: (30..<60).map { (bucket($0), 400.0) })) { first, _ in first }
        // 另有 10 个桶只有步数、没有心率（手表没记到心率）：不是零步心率桶。
        steps.merge(Dictionary(uniqueKeysWithValues: (60..<70).map { (bucket($0), 0.0) })) { first, _ in first }

        let result = ZeroStepHeartRate.aggregate(heartRate: heartRate, steps: steps, window: window)

        #expect(result.bucketCount == 30)
        let resting = (0..<30).map { 60 + Double($0 % 7) }.sorted()
        #expect(result.heartRate == (resting[14] + resting[15]) / 2)
    }

    @Test("零步心率：23 个桶 → nil（桶数照记），24 个 → 有值")
    func minimumBucketGate() {
        let below = ZeroStepHeartRate.aggregate(heartRate: heart(0..<23) { _ in 62 }, steps: [:], window: window)
        #expect(below.heartRate == nil)
        #expect(below.bucketCount == 23)

        let enough = ZeroStepHeartRate.aggregate(heartRate: heart(0..<24) { _ in 62 }, steps: [:], window: window)
        #expect(enough.heartRate == 62)
        #expect(enough.bucketCount == 24)
        #expect(ZeroStepHeartRate.minimumBuckets == 24)
    }

    @Test("零步心率只在白天窗内：窗外的夜间桶（窗前、窗后）不计")
    func onlyBucketsInsideTheDaytimeWindow() {
        // 窗内 24 个静坐桶心率 62；窗前一夜与窗后的桶心率 50，也没有步数。
        var heartRate = heart(0..<24) { _ in 62 }
        for offset in 1...40 {
            heartRate[window.lowerBound.addingTimeInterval(-Double(offset) * HealthKitSource.heartRateBucketLength)] = 50
            heartRate[window.upperBound.addingTimeInterval(Double(offset - 1) * HealthKitSource.heartRateBucketLength)] = 50
        }
        let result = ZeroStepHeartRate.aggregate(heartRate: heartRate, steps: [:], window: window)
        #expect(result.bucketCount == 24)
        #expect(result.heartRate == 62)
    }

    @Test("没有步数样本的桶按零步计（手表在戴、一步没走时 HealthKit 不写 0 步样本，裁定 R-P7-G2）；有步数样本且和为 0 同样算")
    func missingStepSamplesCountAsZeroSteps() {
        let heartRate = heart(0..<24) { _ in 64 }
        // 一半的桶有 0 步样本，一半根本没有步数样本。
        let steps = Dictionary(uniqueKeysWithValues: (0..<12).map { (bucket($0), 0.0) })
        let result = ZeroStepHeartRate.aggregate(heartRate: heartRate, steps: steps, window: window)
        #expect(result.bucketCount == 24)
        #expect(result.heartRate == 64)
    }

    @Test("桶起点的亚秒抖动按同一栅格归位：步数桶起点晚 0.3 秒仍与心率桶对上")
    func jitteredStepBucketsAlign() {
        let heartRate = heart(0..<24) { _ in 70 }
        let steps = Dictionary(uniqueKeysWithValues: (0..<24).map { (bucket($0).addingTimeInterval(0.3), 250.0) })
        let result = ZeroStepHeartRate.aggregate(heartRate: heartRate, steps: steps, window: window)
        #expect(result.bucketCount == 0, "每个桶都走了 250 步：没有零步桶")
        #expect(result.heartRate == nil)
    }
}
