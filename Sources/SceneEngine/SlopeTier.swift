import Foundation
import VitalsCore

/// 坡度四档（规格 10.1 三要素表「坡度」行）：今晨状态四档 → 屏幕视角坡角，每天结算时定一次、当日冻结。
///
/// **The cases are named after the morning tier they draw, the raw values after the slopes of September 2026.** The raw values
/// ("flat", "gentle", "uphill", "steep") are stored: every `SceneSnapshot` in the App Group store encodes the tier by them, and
/// the replay lab's tallies, the widget bake's banks and the tools' `--slope` options read them. They never change. The cases
/// carry the tier's name (`go`, `steady`, `care`, `recover`), not the drawing's: what a tier draws is `degrees` and the words
/// built on it, so the drawing can change without a rename. They were `flat`, `gentle`, `uphill` and `steep` until 2 December
/// 2026; no old name was given to another tier, so a use left over from before (another branch's) fails to compile instead of
/// drawing the wrong slope.
public enum SlopeTier: String, Sendable, Codable, CaseIterable {
    /// Go: flat 0°. Stored as "flat".
    case go = "flat"
    /// Steady: a gentle slope, 5°; a missing status tier draws it too (with `SketchFlags.dashedGround`, set by `SceneComposer`).
    /// Stored as "gentle".
    case steady = "gentle"
    /// Care: uphill, 11°. Stored as "uphill".
    case care = "uphill"
    /// Recover: steep, 18°. Stored as "steep".
    case recover = "steep"

    public var degrees: Double {
        switch self {
        case .go: SceneConstants.Scene.Slope.flatDegrees
        case .steady: SceneConstants.Scene.Slope.gentleDegrees
        case .care: SceneConstants.Scene.Slope.uphillDegrees
        case .recover: SceneConstants.Scene.Slope.steepDegrees
        }
    }

    /// nil（状态档缺失，见 `SceneComposer` 的线稿态表）→ Steady 的坡；虚线由 `SceneComposer` 另置。
    public init(tier: StatusTier?) {
        switch tier {
        case .go: self = .go
        case .steady, nil: self = .steady
        case .care: self = .care
        case .recover: self = .recover
        }
    }
}
