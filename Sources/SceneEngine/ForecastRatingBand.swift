import Foundation

/// 记分卡的三分档（阶段 7 Task 26，裁定 R-P7-32）：标签 1–2 低、3 中、4–5 高；天气 雨 ↔ 低、多云 ↔ 中、晴 ↔ 高。
/// 命中 = 参考时刻的天气档与标签落在同一档。
public enum ForecastRatingBand: Int, Sendable, Codable, CaseIterable {
    case low = 0
    case mid = 1
    case high = 2

    /// 标签（1–5）的档；1…5 之外 → nil（记分卡不收）。
    public init?(rating: Int) {
        typealias Card = SceneConstants.Forecast.Scorecard
        if Card.lowRatings.contains(rating) {
            self = .low
        } else if rating == Card.midRating {
            self = .mid
        } else if Card.highRatings.contains(rating) {
            self = .high
        } else {
            return nil
        }
    }

    /// 天气档对应的档：雨 → 低、多云 → 中、晴 → 高。
    public init(weather: Weather) {
        switch weather {
        case .rain: self = .low
        case .cloudy: self = .mid
        case .clear: self = .high
        }
    }
}
