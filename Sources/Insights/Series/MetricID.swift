import Foundation

/// 数据产品里的指标（第 4.3 节样式契约的行，按表的顺序；rawValue 是契约，编码与测试钉住）。WHOOP 的 Recovery / Strain / 睡眠表现分
/// **不是**指标（R-P7-29；WHOOP 条款与规格 5.7「recovery_score 在任何地方都不使用」）。
/// 作字典键时编码成 JSON 对象的键（`CodingKeyRepresentable`）。
public enum MetricID: String, Sendable, Codable, CaseIterable, CodingKeyRepresentable {
    case hrv
    case sleepingHeartRate
    case respiratoryRate
    case skinTemperature
    case bloodOxygen
    case sleepDuration
    case sleepRegularity
    case bedtime
    case steps
    case activityEquivalents
    case cardioFitness
    case walkingSpeed
    case walkingHeartRate
    case heartRateRecovery
    case daytimeRestingHeartRate
    case bodyAge
}
