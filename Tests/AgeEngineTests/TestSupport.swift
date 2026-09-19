import Foundation
import ModelEngine
@testable import AgeEngine

/// 浮点近似比较，容差显式写出（阶段 3 计划 Global Constraints「浮点断言」）。
func isApproximatelyEqual(_ a: Double, _ b: Double, tolerance: Double) -> Bool {
    abs(a - b) <= tolerance
}

/// 测试画像：默认 40 岁男（s = 1.0、步速 w = 0、SBP 不乘 0.75），其余由各测试显式传。
func makeProfile(sex: Sex = .male, ageYears: Double = 40) -> UserProfile {
    UserProfile(sex: sex, ageYears: ageYears, isRegularlyTrained: false, menstrualCycleLengthDays: nil)
}

/// 简写观测：后验 SD 1、样本 30、不过期。
func observation(_ value: Double, isStale: Bool = false) -> MetricObservation {
    MetricObservation(value: value, posteriorSD: 1, sampleCount: 30, isStale: isStale)
}
