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

    @Test("VO2 max、静息心率、步速不再开后台交付（只在结算与年龄周更时现读，交付到了没事可做）；已开过的列在退役表里由注册时关掉")
    func retiredTypesAreNotDelivered() {
        let identifiers = Set(BackgroundDeliveryPlan.entries.map(\.identifier))
        #expect(BackgroundDeliveryPlan.retiredIdentifiers == ["vo2Max", "restingHeartRate", "walkingSpeed"])
        #expect(identifiers.isDisjoint(with: BackgroundDeliveryPlan.retiredIdentifiers))
    }

    @Test("注册表：结算的触发（睡眠、锻炼）与场景的输入（步数、白天心率，Task 12 裁定）")
    func coversRequiredTypes() {
        let identifiers = Set(BackgroundDeliveryPlan.entries.map(\.identifier))
        #expect(identifiers == Set(["sleepAnalysis", "stepCount", "workoutType", "heartRate"]))
    }

    @Test("没有重复注册")
    func noDuplicates() {
        let identifiers = BackgroundDeliveryPlan.entries.map(\.identifier)
        #expect(identifiers.count == Set(identifiers).count)
    }

    @Test("四个类型的频率逐一钉死，不能只靠 identifier 集合掩护")
    func allFrequenciesMatchSpec() {
        // `coversRequiredTypes` 只比对 identifier 集合，不比对频率——
        // 单独把 heartRate 或 workoutType 的频率改错，那条测试仍会绿。
        // 这里用一张期望表逐项钉死，新增类型时也不容易漏掉断言。
        let expected: [(identifier: String, frequency: DeliveryFrequency)] = [
            ("sleepAnalysis", .immediate),
            ("workoutType", .immediate),
            ("stepCount", .hourly),
            ("heartRate", .hourly),
        ]
        for (identifier, frequency) in expected {
            let entry = BackgroundDeliveryPlan.entries.first { $0.identifier == identifier }
            #expect(entry?.frequency == frequency, "\(identifier) 的频率应为 \(frequency)")
        }
    }
}
