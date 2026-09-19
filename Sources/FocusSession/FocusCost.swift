import Foundation

/// 专注成本四量（规格 10.5「这段花了身体多少」，不打专注分）。
///
/// 三个心率量都是可选：nil 表示**样本不足、算不出**，不是 0（顶层硬约束）——
/// `elevationBPM` / `slopePer10Min` 在会话内无心率桶（或斜率桶数不足）时为 nil；`recoveryMinutes` 在无走动段或
/// 走动后没观察到回落时为 nil。`seatedMinutes` 与 `hrCoverage` 总能算。
public struct FocusCost: Sendable, Equatable, Codable, Hashable {
    /// 高多少：会话内心率桶均值 − HR_base（bpm）。
    public let elevationBPM: Double?
    /// 是否一路往上：会话内心率桶对时间的最小二乘斜率（bpm / 10 min）。
    public let slopePer10Min: Double?
    /// 走动后回落快不快：走动段结束后心率首次回到 HR_base + 5 以内所需分钟，多段取均值。
    public let recoveryMinutes: Double?
    /// 坐了多久：读段累计分钟（截断到会话结束 / 查询时刻）。
    public let seatedMinutes: Int
    /// 心率样本覆盖：有心率的桶 / 会话桶，[0, 1]；无桶为 0。
    public let hrCoverage: Double

    public init(elevationBPM: Double?, slopePer10Min: Double?, recoveryMinutes: Double?, seatedMinutes: Int, hrCoverage: Double) {
        self.elevationBPM = elevationBPM
        self.slopePer10Min = slopePer10Min
        self.recoveryMinutes = recoveryMinutes
        self.seatedMinutes = seatedMinutes
        self.hrCoverage = hrCoverage
    }

    /// 心率覆盖是否够说心率（规格 10.5：覆盖 < 60% 只说坐了多久）。
    public var hasSufficientHRCoverage: Bool {
        hrCoverage >= FocusConstants.Cost.minimumHRCoverage
    }
}
