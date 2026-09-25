#if DEBUG
import Foundation
import HealthKitSource
import ModelEngine

/// UI 测试的健康档案（裁定 R-P6-17）：男、1990 年 1 月 1 日生，没有经期记录、不用轮椅——档案齐全，引擎照常建。
struct StubHealthProfileReader: HealthProfileReading {
    func biologicalSex() throws -> Sex? { .male }

    func dateOfBirthComponents() throws -> DateComponents? {
        DateComponents(year: 1990, month: 1, day: 1)
    }

    func menstrualCycleLengthDays(lookbackDays: Int) async throws -> Double? { nil }

    func wheelchairUse() throws -> Bool? { false }
}
#endif
