import Foundation
import VitalsCore

/// 坡度四档（规格 10.1 三要素表「坡度」行）：今晨状态四档 → 屏幕视角坡角，每天结算时定一次、当日冻结。
///
/// Since 2 December 2026 (Roger: four kinds of slope, D-UI-24; SceneEngine 3.14.0) Go draws a downhill (−6°), Steady flat ground
/// (0°), Care an uphill (11°) and Recover a very steep slope (18°); a missing tier draws Steady's flat ground, dashed. Before,
/// Go was flat (0°) and Steady a gentle slope (5°).
///
/// **The cases are named after the morning tier they draw, the raw values after the slopes of September 2026.** The raw values
/// ("flat", "gentle", "uphill", "steep") are stored: every `SceneSnapshot` in the App Group store encodes the tier by them, and
/// the replay lab's tallies, the widget bake's banks and the tools' `--slope` options read them. They never change, so since
/// 2 December 2026 the raw value "flat" is Go's downhill and "gentle" Steady's flat ground. The cases carry the tier's name
/// (`go`, `steady`, `care`, `recover`), not the drawing's: what a tier draws is `degrees` and the words built on it, so the
/// drawing can change again without a rename. They were `flat`, `gentle`, `uphill` and `steep` until then; no old name was given
/// to another tier, so a use left over from before (another branch's) fails to compile instead of drawing the wrong slope.
public enum SlopeTier: String, Sendable, Codable, CaseIterable {
    /// Go: downhill. Stored as "flat".
    case go = "flat"
    /// Steady: flat ground; a missing status tier draws it too (with `SketchFlags.dashedGround`, set by `SceneComposer`).
    /// Stored as "gentle".
    case steady = "gentle"
    /// Care: uphill. Stored as "uphill".
    case care = "uphill"
    /// Recover: very steep. Stored as "steep".
    case recover = "steep"

    /// The screen angle (degrees, rising to the right; negative descends to the right), from `SceneConstants.Scene.Slope`.
    public var degrees: Double {
        switch self {
        case .go: SceneConstants.Scene.Slope.downhillDegrees
        case .steady: SceneConstants.Scene.Slope.flatDegrees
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
