import Foundation

/// 五种姿态骨架（规格 10.4「识别状态 → 姿态」表、10.2 骨架清单）。
public enum Posture: String, Sendable, Codable, CaseIterable {
    /// 站着看路：未知，或刚进入静坐 < 10 分钟。
    case standing
    /// 走路。
    case walking
    /// 坐着读书：静坐默认。
    case reading
    /// 戴头巾跑：运动。
    case running
    /// 歇着：静坐 + （运动后回落窗内 E(t) > 0.1，或今晨 Recover 档，或已过习惯入睡时刻 − 30 分钟）。
    case resting
}
