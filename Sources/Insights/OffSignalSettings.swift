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

    /// 确认层门扣住（`cusumGateWithheld`）算不算 possible 的来源（第二次口径，裁定 R-P7-E46）。
    public enum GateRule: String, Sendable, Hashable, CaseIterable {
        /// 每一夜都算（第一次口径，R-P7-E45）。
        case everyNight
        /// 只算一段连着扣住的第一夜：当夜扣住、且前一行没扣住或没有前一行。
        case onsetOnly
        /// 不算。
        case ignored
    }

    /// 「超出」的阈 θ（z 的绝对值）。
    public let threshold: Double
    public let consecutive: Consecutive
    /// false = 只给 likely（红事件期），possible 恒不出（`likelyOnly`：Y 表选格之前的生产，也是回放表里的退路一行）。
    public let givesPossible: Bool
    public let gate: GateRule

    public init(threshold: Double, consecutive: Consecutive, givesPossible: Bool = true, gate: GateRule = .everyNight) {
        self.threshold = threshold
        self.consecutive = consecutive
        self.givesPossible = givesPossible
        self.gate = gate
    }

    /// 预注册的六格（θ ∈ {2.0, 2.25, 2.5} × {同一通道, 任意通道}），按 θ 升序、同 θ 时「同一通道」在前（表的行序；严格次序见 `<`）。
    public static let grid: [OffSignalSettings] = [2.0, 2.25, 2.5].flatMap { threshold in
        Consecutive.allCases.map { OffSignalSettings(threshold: threshold, consecutive: $0) }
    }

    /// 第二次口径的二十格（裁定 R-P7-E46，计划 T21「第二次口径」）：θ ∈ {2.0, 2.25, 2.5, 2.75, 3.0} × {同一通道, 任意通道} × 门 {起始夜, 不算}，
    /// 按 θ 升序、同 θ 时「同一通道」在前、再门「起始夜」在前（表的行序）。
    public static let secondGrid: [OffSignalSettings] = [2.0, 2.25, 2.5, 2.75, 3.0].flatMap { threshold in
        Consecutive.allCases.flatMap { consecutive in
            [GateRule.onsetOnly, .ignored].map { OffSignalSettings(threshold: threshold, consecutive: consecutive, gate: $0) }
        }
    }

    /// 只给 likely（裁定 R-P7-E45「不采纳时」的口径，Insights 1.0.0 的生产）；超出通道照 θ = 2.0 列出（只作说明）。回放 Y / Y3 表的第一行。
    public static let likelyOnly = OffSignalSettings(threshold: 2.0, consecutive: .sameChannel, givesPossible: false)

    /// 生产（Insights 1.1.0，裁定 R-P7-E46 第二次口径）：θ 2.75 · 任意通道 · 门不算。依据是第 30b 节的 Linux 预览（非正式，
    /// `docs/replay-previews-linux.md`）：调参种子上唯一的最优可行格（早期命中 70.0%，空跑 possible 11.2 / 激活人年），留出 12.0、新种子 10.9
    ///（≤ 13）且 likely 逐日一致。macOS 正式回放若结论不同就退回 `likelyOnly`。possible 只让画面变阴（Go 收成 Steady），不推送。
    public static let production = OffSignalSettings(threshold: 2.75, consecutive: .anyChannel, gate: .ignored)

    public var label: String {
        guard givesPossible else { return "只给 likely" }
        let base = "θ " + String(format: "%.2f", threshold) + " · " + (consecutive == .sameChannel ? "同一通道" : "任意通道")
        switch gate {
        case .everyNight: return base
        case .onsetOnly: return base + " · 门只算起始夜"
        case .ignored: return base + " · 门不算"
        }
    }

    /// 严格程度的次序：θ 小的在前，同 θ 时「任意通道」（更松）在前，再门「每夜」「起始夜」「不算」（依次更严）——平局取更严的 = 取最大的。
    public static func < (lhs: OffSignalSettings, rhs: OffSignalSettings) -> Bool {
        if lhs.threshold != rhs.threshold { return lhs.threshold < rhs.threshold }
        if lhs.consecutive != rhs.consecutive { return lhs.consecutive == .anyChannel }
        return lhs.gate.strictness < rhs.gate.strictness
    }
}

extension OffSignalSettings.GateRule {
    /// 越大越严（possible 越少）。
    var strictness: Int {
        switch self {
        case .everyNight: 0
        case .onsetOnly: 1
        case .ignored: 2
        }
    }
}
