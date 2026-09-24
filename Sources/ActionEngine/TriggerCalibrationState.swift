import Foundation

/// 派生触发的校准状态（Task 16 存 App Group `"action.triggerCalibration"`，JSON）：之后每天的 `TriggerContext.thresholds` 从这里取
///（`thresholds(forFirstScoredDayIndex:)`）。只校准一次（裁定 R-A13），首个打分日变了（重新冷启动）才重校；R-A25 之前的口径两个触发都
/// 「计数日 < 30」的那一次不作数（`isBinding`），按新口径重跑一次。
///
/// 解码对缺键宽容：缺哪个键就取 `initial` 的那一项（`{}` 解出 `initial`），以后加字段不用迁移；键在但值不认识（未知的结果码）照样失败。
public struct TriggerCalibrationState: Sendable, Equatable, Codable {
    /// 校准所依据的首个打分日；nil = 还没校准过。
    public var firstScoredDayIndex: Int?
    /// 校准得出的阈值；没校准过为规格值。
    public var thresholds: TriggerThresholds
    /// `behaviorAge`、`microlifeDip` 各自的结果；没校准过为空。编码为以 `rawValue` 为键的对象。
    public var outcomes: [TriggerSource: CalibrationOutcome]
    /// 校准时窗内没有结算的行也算了（裁定 R-A25，`TriggerCalibrationRun.countsUnsettledRows`）；nil = 之前的口径或没校准过（不编码）。
    public var countsUnsettledRows: Bool?

    public init(
        firstScoredDayIndex: Int?, thresholds: TriggerThresholds, outcomes: [TriggerSource: CalibrationOutcome],
        countsUnsettledRows: Bool? = nil
    ) {
        self.firstScoredDayIndex = firstScoredDayIndex
        self.thresholds = thresholds
        self.outcomes = outcomes
        self.countsUnsettledRows = countsUnsettledRows
    }

    /// 未校准：阈值 = 规格值。
    public static let initial = TriggerCalibrationState(firstScoredDayIndex: nil, thresholds: .spec, outcomes: [:])

    /// 当前首个打分日下该用的阈值：状态所依据的首个打分日与它相同时用校准值；否则（没校准过、重新冷启动后还没到重校）用规格值——
    /// 上一次冷启动的校准不属于新的基线。
    public func thresholds(forFirstScoredDayIndex first: Int?) -> TriggerThresholds {
        guard let first, firstScoredDayIndex == first else { return .spec }
        return thresholds
    }

    /// 这次校准作数（同一首个打分日不再校准）：R-A25 的口径（窗内每一行都算），或旧口径里至少一个触发校准出了值（`calibrated` /
    /// `cappedAtStrictest`，一个触发校准出了值就不动它——只校准一次）。旧口径两个触发都 `insufficientData`：回填窗上的空跑（新用户的
    /// 首 60 天全是回填、没有结算），不作数。没校准过（结果为空）也不作数。
    public var isBinding: Bool {
        countsUnsettledRows == true || outcomes.values.contains { $0 != .insufficientData }
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let initial = Self.initial
        firstScoredDayIndex = try container.decodeIfPresent(Int.self, forKey: .firstScoredDayIndex) ?? initial.firstScoredDayIndex
        thresholds = try container.decodeIfPresent(TriggerThresholds.self, forKey: .thresholds) ?? initial.thresholds
        outcomes = try container.decodeIfPresent([TriggerSource: CalibrationOutcome].self, forKey: .outcomes) ?? initial.outcomes
        countsUnsettledRows = try container.decodeIfPresent(Bool.self, forKey: .countsUnsettledRows) ?? initial.countsUnsettledRows
    }
}
