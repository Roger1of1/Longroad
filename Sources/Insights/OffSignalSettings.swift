import Foundation

/// 「有点不对劲」的判定设置（Y 表的一格；裁定 R-P7-E45）。
public struct OffSignalSettings: Sendable, Hashable, Comparable {
    /// 连续规则。
    public enum Consecutive: String, Sendable, Hashable, CaseIterable {
        /// 同一通道今夜与前一行都超出。
        case sameChannel
        /// 今夜与前一行各有 ≥ 1 个通道超出。
        case anyChannel
    }

    /// 「超出」的阈 θ（z 的绝对值）。
    public let threshold: Double
    public let consecutive: Consecutive
    /// false = 只给 likely（红事件期），possible 恒不出（Y 表选格之前、或不采纳时的生产）。
    public let givesPossible: Bool

    public init(threshold: Double, consecutive: Consecutive, givesPossible: Bool = true) {
        self.threshold = threshold
        self.consecutive = consecutive
        self.givesPossible = givesPossible
    }

    /// 预注册的六格（θ ∈ {2.0, 2.25, 2.5} × {同一通道, 任意通道}），按 θ 升序、同 θ 时「同一通道」在前（表的行序；严格次序见 `<`）。
    public static let grid: [OffSignalSettings] = [2.0, 2.25, 2.5].flatMap { threshold in
        Consecutive.allCases.map { OffSignalSettings(threshold: threshold, consecutive: $0) }
    }

    /// 生产：Y 表选格之前只给 likely（裁定 R-P7-E45「不采纳时」的口径）；超出通道照 θ = 2.0 列出（只作说明）。
    public static let production = OffSignalSettings(threshold: 2.0, consecutive: .sameChannel, givesPossible: false)

    public var label: String {
        guard givesPossible else { return "只给 likely" }
        return "θ " + String(format: "%.2f", threshold) + " · " + (consecutive == .sameChannel ? "同一通道" : "任意通道")
    }

    /// 严格程度的次序：θ 小的在前，同 θ 时「任意通道」（更松）在前——平局取更严的 = 取最大的。
    public static func < (lhs: OffSignalSettings, rhs: OffSignalSettings) -> Bool {
        if lhs.threshold != rhs.threshold { return lhs.threshold < rhs.threshold }
        return lhs.consecutive == .anyChannel && rhs.consecutive == .sameChannel
    }
}
