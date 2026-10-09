import Foundation

/// 昨夜 HRV 的信号质量（`NightCoverage.hrvQuality`）：reduced = 慢波 < 30 分或 WHOOP 校准夜（与 `FeatureRow.hrvNoiseMultiplier` 同一判据）。
public enum SignalQuality: String, Sendable, Codable, CaseIterable {
    case good
    case reduced
    case missing
}
