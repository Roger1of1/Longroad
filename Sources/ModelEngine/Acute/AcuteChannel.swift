import Foundation

/// 急性层（规格 7.1）的四个通道。
/// `CaseIterable` 的顺序就是引擎的遍历顺序，保证同一输入两次运行结果逐位相同（`AcuteChannelTests`
/// 的「原始值与遍历顺序」用例钉住这一点，防止有人调换 case 顺序或改原始值字符串）。
public enum AcuteChannel: String, Sendable, Codable, CaseIterable {
    /// 睡眠 RHR（bpm）。恶化方向 ↑。
    case sleepRHR
    /// 夜间呼吸率（rpm）。恶化方向 ↑。健康人夜间 SD 仅 0.51 rpm，是区分饮酒与感染的关键通道。
    case respiratoryRate
    /// 皮温（°C）。恶化方向 ↑。进基线前先做 60 日去趋势。
    case skinTemp
    /// ln rMSSD（ln ms）。恶化方向 ↓。z 不翻转符号，下游 R1 用 z ≤ −2 判定。
    case lnRMSSD
}

extension AcuteChannel {
    /// 从特征行取该通道的原始观测；nil 即缺失（规格 4.4：缺失绝不插值）。
    public func value(in row: FeatureRow) -> Double? {
        switch self {
        case .sleepRHR: row.sleepRHR
        case .respiratoryRate: row.respiratoryRate
        case .skinTemp: row.skinTemp
        case .lnRMSSD: row.lnRMSSD
        }
    }
}

/// 让 `[AcuteChannel: Double]`（`BaselineAssessment.z` / `.median` / `.mad`，Task 14 的
/// `DailyEngineOutput.baselineZ`）编码为 JSON 对象（键 = `rawValue` 字符串），而不是交替键值数组。
/// `RawValue == String` 的枚举有默认实现，这里只需声明遵从（审查发现 7）。
extension AcuteChannel: CodingKeyRepresentable {}
