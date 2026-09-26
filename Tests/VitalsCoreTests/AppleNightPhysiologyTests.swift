import Foundation
import Testing
@testable import VitalsCore

/// 主睡眠区间内的样本 → 一夜的生理汇总（阶段 7 车道 I，裁定 R-P7-I12、R-P7-I13）。
@Suite("Apple 夜间生理汇总")
struct AppleNightPhysiologyTests {

    @Test("睡眠 RHR：不足 12 个桶为 nil；20 个桶取最低 2 个的均值、保留一位小数")
    func sleepRestingHeartRate() {
        #expect(AppleNightPhysiology.sleepRestingHeartRate(bucketMeans: Array(repeating: 55, count: 11)) == nil)
        let buckets = (0..<20).map { 50.0 + Double($0) }                  // 50…69
        #expect(AppleNightPhysiology.sleepRestingHeartRate(bucketMeans: buckets) == 50.5)
        let fractional = [52.33, 52.37] + Array(repeating: 70.0, count: 10) // 12 个桶 → 最低 2 个
        #expect(AppleNightPhysiology.sleepRestingHeartRate(bucketMeans: fractional) == 52.4)
    }

    @Test("睡眠 RHR：非有限、非正的桶不计入门槛与均值")
    func sleepRestingHeartRateIgnoresJunk() {
        let buckets = Array(repeating: 60.0, count: 11) + [.nan, 0, -3, .infinity]
        #expect(AppleNightPhysiology.sleepRestingHeartRate(bucketMeans: buckets) == nil)
        // 12 个有效桶 → 最低 2 个（48、60）的均值。
        #expect(AppleNightPhysiology.sleepRestingHeartRate(bucketMeans: buckets + [48]) == 54)
    }

    @Test("HRV：中位（偶数个取中间两数的平均）；没有样本为 nil")
    func hrvMedian() {
        #expect(AppleNightPhysiology.hrvMilliseconds(samples: [40, 60, 50]) == 50)
        #expect(AppleNightPhysiology.hrvMilliseconds(samples: [40, 60]) == 50)
        #expect(AppleNightPhysiology.hrvMilliseconds(samples: []) == nil)
        #expect(AppleNightPhysiology.hrvMilliseconds(samples: [0, -5, .nan]) == nil)
    }

    @Test("SpO2：比例换成百分数，超出 (0, 1] 的样本不计")
    func spo2() {
        #expect(AppleNightPhysiology.spo2Percentage(fractions: [0.95, 0.97, 0.96]) == 96)
        #expect(AppleNightPhysiology.spo2Percentage(fractions: [96, 0]) == nil)
    }

    @Test("呼吸率与腕温：中位")
    func respiratoryAndTemperature() {
        #expect(AppleNightPhysiology.respiratoryRate(samples: [14, 15, 16]) == 15)
        #expect(AppleNightPhysiology.wristTemperature(samples: [34.1]) == 34.1)
        #expect(AppleNightPhysiology.wristTemperature(samples: []) == nil)
    }
}
