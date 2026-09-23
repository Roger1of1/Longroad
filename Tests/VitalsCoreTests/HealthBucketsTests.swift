import Foundation
import Testing
@testable import VitalsCore

@Suite("日间桶粒度")
struct HealthBucketsTests {
    @Test("桶长 5 分钟（规格 4.2 / 4.5），整分钟——HealthKit 统计查询的间隔按整分钟给")
    func fiveMinutes() {
        #expect(HealthBuckets.length == 300)
        #expect(HealthBuckets.length.truncatingRemainder(dividingBy: 60) == 0)
    }
}
