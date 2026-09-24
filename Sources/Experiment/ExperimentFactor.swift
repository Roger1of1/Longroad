import Foundation

/// 2 × 2 的两个因子（规格 9.2「走动段的长短 × 间隔即读段长度」），各自独立随机化。
///
/// `CodingKeyRepresentable`：`[ExperimentFactor: …]` 编成以 rawValue 为键的对象（配 `.sortedKeys` 逐字节稳定）；
/// 不加它时 Foundation 把非 String 键的字典编成 `[键, 值, 键, 值…]` 数组，顺序随进程的哈希种子变，落库字节不再可重放。
public enum ExperimentFactor: String, Sendable, Codable, CaseIterable, CodingKeyRepresentable {
    /// 走动段 5 或 10 分钟（高 = 10）；作用于紧挨在它**后面**的读段 k 的结局（W_k）。
    case walkLength
    /// 读段 50 或 25 分钟（高 = 25）；作用于这个读段自己的结局（I_k）。
    case readingInterval

    /// 该因子在高 / 低水平下的分钟数（`ExperimentConstants.walkMinutes` / `.readingMinutes`）。
    public func minutes(high: Bool) -> Int {
        switch self {
        case .walkLength: high ? ExperimentConstants.walkMinutes.high : ExperimentConstants.walkMinutes.low
        case .readingInterval: high ? ExperimentConstants.readingMinutes.high : ExperimentConstants.readingMinutes.low
        }
    }

    /// 计数器里的因子位（`ArmRandomizer`）：walkLength 0、readingInterval 1。黄金值钉住，**不许**随声明顺序改。
    var counterIndex: UInt64 {
        switch self {
        case .walkLength: 0
        case .readingInterval: 1
        }
    }
}
