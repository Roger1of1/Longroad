import Foundation

/// ALTITUDE 的判定设置（阶段 7 Task 15，裁定 R-P7-24；W2 表的一格，执行口径见计划 T15、裁定 R-P7-H8）。
/// 合格夜 = 可判且 SpO₂ 降幅 ≥ `spo2Drop` 点且睡眠 RHR z ≥ `rhrZ`；连续 `consecutiveNights` 个可判行合格才起段。
public struct AltitudeSettings: Sendable, Hashable, Comparable {
    public let spo2Drop: Double
    public let consecutiveNights: Int
    public let rhrZ: Double

    public init(spo2Drop: Double, consecutiveNights: Int, rhrZ: Double) {
        self.spo2Drop = spo2Drop
        self.consecutiveNights = consecutiveNights
        self.rhrZ = rhrZ
    }

    /// 续段的门：降幅 ≥ 1.5 点就接着打；第一次低于它的那一夜仍打（「回落后再 1 夜」），其后结束。
    public static let continueDrop = 1.5

    /// 预注册的八格（D ∈ {3, 4} × K ∈ {2, 3} × R ∈ {1, 0.5}），按严格次序升序（表的行序）。
    public static let grid: [AltitudeSettings] = [3.0, 4.0].flatMap { drop in
        [2, 3].flatMap { nights in
            [0.5, 1.0].map { AltitudeSettings(spo2Drop: drop, consecutiveNights: nights, rhrZ: $0) }
        }
    }

    /// 严格程度：D 大的更严，再 K 大，再 R 大（平局取更严 = 取最大）。
    public static func < (lhs: AltitudeSettings, rhs: AltitudeSettings) -> Bool {
        (lhs.spo2Drop, lhs.consecutiveNights, lhs.rhrZ) < (rhs.spo2Drop, rhs.consecutiveNights, rhs.rhrZ)
    }

    public var label: String {
        "D " + String(Int(spo2Drop)) + " · K " + String(consecutiveNights) + " · R " + (rhrZ == 1 ? "1" : "0.5")
    }
}
