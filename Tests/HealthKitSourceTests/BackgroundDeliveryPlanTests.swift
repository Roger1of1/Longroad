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

    @Test("注册表覆盖规格 11.5 的六个类型 + 10.4 姿态输入的白天心率（Task 12 裁定）")
    func coversRequiredTypes() {
        let identifiers = Set(BackgroundDeliveryPlan.entries.map(\.identifier))
        #expect(identifiers == Set([
            "sleepAnalysis", "vo2Max", "stepCount",
            "restingHeartRate", "walkingSpeed", "workoutType", "heartRate",
        ]))
    }

    @Test("没有重复注册")
    func noDuplicates() {
        let identifiers = BackgroundDeliveryPlan.entries.map(\.identifier)
        #expect(identifiers.count == Set(identifiers).count)
    }

    @Test("七个类型的频率逐一钉死，不能只靠 identifier 集合掩护")
    func allFrequenciesMatchSpec() {
        // `coversRequiredTypes` 只比对 identifier 集合，不比对频率——
        // 单独把 restingHeartRate 或 workoutType 的频率改错，那条测试仍会绿。
        // 这里用一张期望表逐项钉死，新增类型时也不容易漏掉断言。
        let expected: [(identifier: String, frequency: DeliveryFrequency)] = [
            ("sleepAnalysis", .immediate),
            ("vo2Max", .immediate),
            ("workoutType", .immediate),
            ("stepCount", .hourly),
            ("restingHeartRate", .hourly),
            ("walkingSpeed", .daily),
            ("heartRate", .hourly),
        ]
        for (identifier, frequency) in expected {
            let entry = BackgroundDeliveryPlan.entries.first { $0.identifier == identifier }
            #expect(entry?.frequency == frequency, "\(identifier) 的频率应为 \(frequency)")
        }
    }
}
