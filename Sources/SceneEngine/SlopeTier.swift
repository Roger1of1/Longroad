import Foundation
import VitalsCore

/// 坡度四档（规格 10.1 三要素表「坡度」行）：今晨状态四档 → 屏幕视角坡角，每天结算时定一次、当日冻结。
public enum SlopeTier: String, Sendable, Codable, CaseIterable {
    /// Go → 平地 0°。
    case flat
    /// Steady → 缓坡 5°；状态档缺失也取缓坡（配 `SketchFlags.dashedGround`）。
    case gentle
    /// Care → 上坡 11°。
    case uphill
    /// Recover → 陡坡 18°。
    case steep

    public var degrees: Double {
        switch self {
        case .flat: SceneConstants.Scene.Slope.flatDegrees
        case .gentle: SceneConstants.Scene.Slope.gentleDegrees
        case .uphill: SceneConstants.Scene.Slope.uphillDegrees
        case .steep: SceneConstants.Scene.Slope.steepDegrees
        }
    }

    /// nil（PENDING / UNSCORABLE / 临时结算 / TRAVEL 未评估）→ 缓坡；虚线由 `SceneComposer` 另置。
    public init(tier: StatusTier?) {
        switch tier {
        case .go: self = .flat
        case .steady, nil: self = .gentle
        case .care: self = .uphill
        case .recover: self = .steep
        }
    }
}
