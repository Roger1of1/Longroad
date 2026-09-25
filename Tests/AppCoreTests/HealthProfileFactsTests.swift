import AppCore
import Foundation
import ModelEngine
import Testing

/// 阶段 6 Task 1：`HealthProfileFacts` 由 app target 迁入 AppCore（`public`），字段与 `Equatable` 不变。
@Suite("HealthProfileFacts（迁入 AppCore）")
struct HealthProfileFactsTests {

    @Test("迁入 AppCore 后 Equatable 与字段不变：三项逐一参与相等")
    func equatableAndFields() {
        let birth = DateComponents(year: 1990, month: 5, day: 1)
        let facts = HealthProfileFacts(sex: .female, dateOfBirth: birth, menstrualCycleLengthDays: 28)
        #expect(facts.sex == .female && facts.dateOfBirth == birth && facts.menstrualCycleLengthDays == 28)
        #expect(facts == HealthProfileFacts(sex: .female, dateOfBirth: birth, menstrualCycleLengthDays: 28))
        #expect(facts != HealthProfileFacts(sex: .male, dateOfBirth: birth, menstrualCycleLengthDays: 28))
        #expect(facts != HealthProfileFacts(sex: .female, dateOfBirth: DateComponents(year: 1991), menstrualCycleLengthDays: 28))
        #expect(facts != HealthProfileFacts(sex: .female, dateOfBirth: birth, menstrualCycleLengthDays: nil))
        #expect(HealthProfileFacts(sex: nil, dateOfBirth: nil, menstrualCycleLengthDays: nil).sex == nil)
    }

    @Test("轮椅使用（阶段 7 Task 4）：缺省 nil（旧调用点不必改），参与相等")
    func wheelchairUseDefaultsToNilAndParticipatesInEquality() {
        let birth = DateComponents(year: 1990, month: 5, day: 1)
        let legacy = HealthProfileFacts(sex: .male, dateOfBirth: birth, menstrualCycleLengthDays: nil)
        #expect(legacy.usesWheelchair == nil)
        #expect(legacy == HealthProfileFacts(sex: .male, dateOfBirth: birth, menstrualCycleLengthDays: nil, usesWheelchair: nil))
        #expect(legacy != HealthProfileFacts(sex: .male, dateOfBirth: birth, menstrualCycleLengthDays: nil, usesWheelchair: true))
        #expect(
            HealthProfileFacts(sex: .male, dateOfBirth: birth, menstrualCycleLengthDays: nil, usesWheelchair: false)
                != HealthProfileFacts(sex: .male, dateOfBirth: birth, menstrualCycleLengthDays: nil, usesWheelchair: true)
        )
    }
}
