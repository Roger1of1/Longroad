import Foundation

/// What Home's picture showed when the person opened the check-in (LP6 protocol section 3 "Exposure", section 11 LP2 item 3;
/// 31 October 2026). People may lean their energy answer toward the sky they see, so the trial's exposure analysis needs the sky
/// (and the figure's spirit) as drawn, not as recomputed later.
///
/// Taken from the picture Home draws at `shownAt`, the moment the check-in opens: the same scene snapshot and the same per-instant
/// parameters the screen draws (AppPresentation, `SceneScreenModel.checkInExposure(at:)`). The check-in sheet is full height and
/// covers the picture while the person answers, so the picture at opening is the last one seen before the questions. In neutral
/// terms: Insights does not depend on SceneEngine; AppPresentation maps the scene's values.
public struct CheckInExposure: Sendable, Equatable, Codable, Hashable {

    /// The sky categories (SceneEngine `Weather`, same raw values).
    public enum Sky: String, Sendable, Codable, CaseIterable, Hashable {
        case clear
        case cloudy
        case rain
    }

    /// The four render vectors the figure's spirit can wear, named by the band that draws them (SceneEngine `SpiritBand`, same raw
    /// values: high = the Go vector, steady = Steady, low = Care, drained = Recover). Under today's morning-tier policy the vector
    /// follows this morning's status tier; under LP4 Step C it would follow the current-energy reading. `sceneVersion` tells which.
    public enum Spirit: String, Sendable, Codable, CaseIterable, Hashable {
        case high
        case steady
        case low
        case drained
    }

    /// The instant whose picture this is (the check-in's opening).
    public let shownAt: Date
    /// The sky drawn; nil = a blank sky (no forecast, no sleep record, line art, or the locked picture).
    public let sky: Sky?
    /// The vector the figure wore; nil = none of the four (no current picture produces that).
    public let spirit: Spirit?
    /// `generatedAt` of the scene snapshot drawn; nil = none was drawn (the line-art picture: no snapshot yet, or locked).
    public let snapshotGeneratedAt: Date?
    /// The SceneEngine version of the picture drawn (`SceneParameters.sceneVersion`).
    public let sceneVersion: String

    public init(shownAt: Date, sky: Sky?, spirit: Spirit?, snapshotGeneratedAt: Date?, sceneVersion: String) {
        self.shownAt = shownAt
        self.sky = sky
        self.spirit = spirit
        self.snapshotGeneratedAt = snapshotGeneratedAt
        self.sceneVersion = sceneVersion
    }
}
