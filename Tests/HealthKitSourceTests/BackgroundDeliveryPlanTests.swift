import Foundation
import Testing
@testable import HealthKitSource

@Suite("后台交付注册表")
struct BackgroundDeliveryPlanTests {

    @Test("睡眠分析用 immediate —— 它是结算的主触发源")
    func sleepIsImmediate() {
        let entry = BackgroundDeliveryPlan.entries.first { $0.identifier == "sleepAnalysis" }
        #expect(entry?.frequency == .immediate)
    }

    @Test("步数受 iOS 的 hourly 上限约束")
    func stepsAreHourly() {
        // Apple 文档：iOS 上 stepCount 的后台交付最小频率是 hourly
        let entry = BackgroundDeliveryPlan.entries.first { $0.identifier == "stepCount" }
        #expect(entry?.frequency == .hourly)
    }

    @Test("VO2 max 用 immediate —— 它稀疏且每条都重要")
    func vo2MaxIsImmediate() {
        let entry = BackgroundDeliveryPlan.entries.first { $0.identifier == "vo2Max" }
        #expect(entry?.frequency == .immediate)
    }

    @Test("步速每天一次就够，它由 iPhone 产生且变化慢")
    func walkingSpeedIsDaily() {
        let entry = BackgroundDeliveryPlan.entries.first { $0.identifier == "walkingSpeed" }
        #expect(entry?.frequency == .daily)
    }

    @Test("注册表覆盖规格要求的六个类型")
    func coversRequiredTypes() {
        let identifiers = Set(BackgroundDeliveryPlan.entries.map(\.identifier))
        #expect(identifiers == Set([
            "sleepAnalysis", "vo2Max", "stepCount",
            "restingHeartRate", "walkingSpeed", "workoutType",
        ]))
    }

    @Test("没有重复注册")
    func noDuplicates() {
        let identifiers = BackgroundDeliveryPlan.entries.map(\.identifier)
        #expect(identifiers.count == Set(identifiers).count)
    }
}
