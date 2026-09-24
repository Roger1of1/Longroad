import Foundation

/// 次要结局（心率、远端 d）只报方向，不作判断（阶段 4 计划 Task 9）：置信序列定号，与三态同两道门槛
///（n < 60 或回归里有单元的日 < 56 一律 `unclear`）。
public enum EffectDirection: String, Sendable, Codable {
    /// 置信序列下界 > 0：高水平（多动）时结局更高。
    case higher
    /// 置信序列上界 < 0：高水平时结局更低。
    case lower
    /// 置信序列含 0、n 或日数未到门槛、或无估计。
    case unclear
}
