import Foundation

/// 实验的三个结局（规格 9.2）：近端主结局自评、近端次要结局段心率抬升、远端次要结局当夜 d。
public enum OutcomeKind: String, Sendable, Codable {
    /// 读段结束时的自评 1–5（主结局；三态只看它）。
    case rating
    /// 段心率抬升（bpm；只收覆盖 ≥ 60% 的单元；只报方向）。
    case heartRate
    /// 会话所在周期之后那个周期的 ln rMSSD `deviationFromLevel`（日级；只报方向）。
    case distalHRV
}
