import Foundation

/// 整数滞后的持久化状态（规格 6.4「整数滞后」；Storage 快照行 `EngineStateRecord.featureKey == "_ageLag"` 存它的 JSON）。
///
/// 由 `IntegerLag.update` 推进，`WeeklyAgeUpdater` 在非校准中的周更时调用；校准中不推进。
///
/// The numbers here are the formula's own; the floor at 18 (`BodyAgeFloor`) is applied to what is shown, after the lag, and never stored
/// here, so a birthday moves the floor and not the lag.
///
/// The row is kept across engine versions (display continuity), so decoding skips the levels of retired metrics
/// (`AgeMetric.retiredRawValues`): a state stored by AgeEngine 3.6.0 or earlier may hold a systolic blood pressure level, and
/// still decodes with the other levels. Any other unknown metric still fails. Encoding is synthesized.
public struct DisplayLagState: Sendable, Equatable, Codable {
    /// 当前显示的整数 Δ；nil = 还没显示过（首次显示不需要等待）。
    public var displayedDelta: Int?
    /// 上一次周更的 round(Δ)（half away from zero）；与本次候选都出了带且在显示整数同一侧即「连续两次同侧」。
    public var lastRounded: Int?
    /// 上次改显示时各指标的水平；与当前水平之差超过该指标 MDC95 即立即改显示。
    public var levelsAtLastChange: [AgeMetric: Double]
    /// 上次周更的 ISO 周序号（由 Task 11 决定节拍，本包只记录）。
    public var weekIndex: Int?

    public init() {
        displayedDelta = nil
        lastRounded = nil
        levelsAtLastChange = [:]
        weekIndex = nil
    }

    private enum CodingKeys: String, CodingKey {
        case displayedDelta, lastRounded, levelsAtLastChange, weekIndex
    }

    /// The synthesized decoder's behaviour, except that levels of retired metrics are left out (type doc).
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        displayedDelta = try container.decodeIfPresent(Int.self, forKey: .displayedDelta)
        lastRounded = try container.decodeIfPresent(Int.self, forKey: .lastRounded)
        weekIndex = try container.decodeIfPresent(Int.self, forKey: .weekIndex)
        // `[AgeMetric: Double]` is stored as a JSON object keyed by the raw values (`CodingKeyRepresentable`).
        let stored = try container.decode([String: Double].self, forKey: .levelsAtLastChange)
        var levels: [AgeMetric: Double] = [:]
        for (key, level) in stored where !AgeMetric.retiredRawValues.contains(key) {
            guard let metric = AgeMetric(rawValue: key) else {
                throw DecodingError.dataCorruptedError(
                    forKey: .levelsAtLastChange, in: container, debugDescription: "Unknown age metric \(key)"
                )
            }
            levels[metric] = level
        }
        levelsAtLastChange = levels
    }
}
