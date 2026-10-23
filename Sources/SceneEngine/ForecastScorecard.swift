import Foundation

/// 精神预报的记分卡（阶段 7 Task 26，裁定 R-P7-32、R-P7-F6；用户需求 P2-11「显示过去预报的命中率」；校准清单第 73 条、实机第 32 项）。
///
/// Over the `.energy` labels of the last 26 weeks (SceneEngine 3.7.0, research handoff LP2: session ratings and feel answers are not
/// scored), 参考时刻的天气档与标签三分档（`ForecastRatingBand`）的命中率，与两个简单基线并列：
/// **恒报多云**（标签是 3 就中）与**照抄前一条标签的档**（持续性预报；since 3.7.0 the previous energy label）。三者在同一批标签上算，都带 Wilson 95% 区间；
/// 预报对每个基线再做一次配对比较（`ForecastBaselineComparison`）。可评分的标签 < 20 条 → 不出（`evaluate` 给 nil），不拿几条标签凑数。
///
/// **诚实的口径**（R-P7-F6）：
/// - 样本外：每条标签按它参考时刻**当时生效**的个人参数重算天气档（校准运行记录 `ForecastCalibrationRun` 的 `ranAt` 起用 `to`；
///   第一次运行之前是初值）。校准只用截止之前的标签，所以每条标签都是用「没见过它的参数」预报的——不拿现在的参数回头套历史。
/// - 同一批：窗内按参考时刻排序后的第一条只当「前一条」用，不评分；三种规则都在其余 n 条上评。
/// - 用当前的 SceneEngine 重算（`sceneVersion`）：引擎升版后历史按新模型重算，不是当时屏幕上的原样。
/// - 只记录与报告：命中率不高于基线时**不**自动冻结校准（校准清单第 73 条的动作交 Roger 按真实数据定）。
///
/// app 每次跑校准周任务（每 4 周）落一条 `forecastScorecard` 事件（同一截止只落一次）；`lr-inspect` 第 6 节读它。
public struct ForecastScorecard: Sendable, Equatable, Codable {
    /// 事件种类（`EventLog.kind`）。
    public static let eventKind = "forecastScorecard"

    /// 评分截止（周任务的截止 = 那周周一 00:00）：只评参考时刻在 [截止 − 26 周, 截止) 的标签。
    public let evaluatedAt: Date
    /// 重算用的 SceneEngine 版本。
    public let sceneVersion: String
    /// 评分的标签数 n（三种规则相同）。
    public let labels: Int
    /// 预报（当时生效的参数）的命中。
    public let forecast: ForecastHitRate
    /// 恒报多云的命中。
    public let alwaysCloudy: ForecastHitRate
    /// 照抄前一条标签的档的命中。
    public let persistence: ForecastHitRate
    /// 预报对恒报多云。
    public let versusAlwaysCloudy: ForecastBaselineComparison
    /// 预报对照抄前一条。
    public let versusPersistence: ForecastBaselineComparison
    /// 截止时刻生效的个人参数（`lr-inspect`「当前参数」）。
    public let parameters: ForecastParameters

    public init(
        evaluatedAt: Date, sceneVersion: String, labels: Int,
        forecast: ForecastHitRate, alwaysCloudy: ForecastHitRate, persistence: ForecastHitRate,
        versusAlwaysCloudy: ForecastBaselineComparison, versusPersistence: ForecastBaselineComparison,
        parameters: ForecastParameters
    ) {
        self.evaluatedAt = evaluatedAt
        self.sceneVersion = sceneVersion
        self.labels = labels
        self.forecast = forecast
        self.alwaysCloudy = alwaysCloudy
        self.persistence = persistence
        self.versusAlwaysCloudy = versusAlwaysCloudy
        self.versusPersistence = versusPersistence
        self.parameters = parameters
    }
}

extension ForecastScorecard {
    /// First SceneEngine version whose scorecard scores only `.energy` labels (research handoff LP2). Cards from earlier versions
    /// mixed session ratings and `energy ?? feel` values; the app does not show them and lr-inspect marks them. LP2 shipped as
    /// SceneEngine 3.7.0 (integrated before LP1, which is 3.8.0); this value is fixed and must not follow later bumps.
    public static let energyOnlySinceVersion = "3.7.0"

    /// Whether this card was scored on energy answers only. The comparison is numeric, so "3.10.0" is not older than "3.7.0".
    public var scoresEnergyOnly: Bool {
        sceneVersion.compare(Self.energyOnlySinceVersion, options: .numeric) != .orderedAscending
    }
}
