import Foundation

/// 动作码（规格 8.2 动作库 v1）。`rawValue` 是规格里的字母，也是事件里的稳定键（阶段 4b 计划「命名与版本」表）：
/// 改原始值等于让已落库的决定与采纳失配。`allCases` 的声明顺序即动作库的顺序。
public enum ActionID: String, Sendable, Codable, CaseIterable, Hashable {
    /// A：今天走 N 分钟。
    case walk = "A"
    /// B：今晚 X 点前躺下。
    case bedtime = "B"
    /// C：今晚多睡 M 分钟。
    case extraSleep = "C"
    /// D：今天轻松点（别上强度的一天）。
    case easyDay = "D"
    /// E：这样保持（空动作；巩固句或空行）。
    case hold = "E"
    /// W：本周补一次户外有氧（周动作，只走周报）。
    case weeklyAerobic = "W"
}
