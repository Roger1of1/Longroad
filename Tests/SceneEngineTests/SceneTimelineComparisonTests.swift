import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// The widget reloads for a posture or position refresh only when the picture differs from the last reload's
/// (`docs/research/2026-10-30-update-latency.md`): same entries, same parameters, position and projection within a tolerance.
@Suite("SceneTimelineComparison")
struct SceneTimelineComparisonTests {

    private static let tolerance = 0.02

    private static func at(_ hour: Double) -> Date { GoldenDay.at(day: 0, hour: hour) }

    private static func parameters(
        position: Double = 0.5, projected: Double? = 0.7, posture: Posture = .reading, subtitle: String = ""
    ) -> SceneParameters {
        SceneParameters(
            slopeTier: .steady, position: position, projectedPosition: projected, weather: .clear,
            body: .level, spirit: SceneConstants.Scene.SpiritByTier.steady, posture: posture,
            keyframePhase: 0, sketch: [], figureOpacity: 1, subtitle: subtitle, ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    private static func snapshot(
        _ base: SceneParameters, generatedAt: Double = 10, weather: [WeatherTransition] = Self.weather,
        postures: [PostureInterval] = [], ageLineUntil: Date? = nil
    ) -> SceneSnapshot {
        SceneSnapshot(
            base: base, generatedAt: at(generatedAt), weatherTimeline: weather, postureTimeline: postures,
            eveningEntryAt: at(20), ageLineUntil: ageLineUntil, eveningSubtitle: nil
        )
    }

    private static let weather = [
        WeatherTransition(at: at(7), weather: .clear),
        WeatherTransition(at: at(11.5), weather: .cloudy),
    ]

    private static func same(_ previous: SceneSnapshot, _ next: SceneSnapshot, from: Double = 10.5) -> Bool {
        SceneTimelineComparison.drawsSame(previous, next, from: at(from), until: at(28), positionTolerance: tolerance)
    }

    @Test("A later refresh of the same picture (another generation time, the same parameters) draws the same")
    func identicalPicturesDrawTheSame() {
        let first = Self.snapshot(Self.parameters())
        let later = Self.snapshot(Self.parameters(), generatedAt: 10.4)
        #expect(Self.same(first, later))
    }

    @Test("Position and projection moves below the tolerance are not visible; at the tolerance they are")
    func smallMovesAreNotVisible() {
        let first = Self.snapshot(Self.parameters(position: 0.5, projected: 0.7))
        #expect(Self.same(first, Self.snapshot(Self.parameters(position: 0.519, projected: 0.7))))
        #expect(Self.same(first, Self.snapshot(Self.parameters(position: 0.5, projected: 0.681))))
        #expect(!Self.same(first, Self.snapshot(Self.parameters(position: 0.52, projected: 0.7))))
        #expect(!Self.same(first, Self.snapshot(Self.parameters(position: 0.5, projected: 0.72))))
        // The dashed path appearing or going away is visible whatever the distance.
        #expect(!Self.same(first, Self.snapshot(Self.parameters(position: 0.5, projected: nil))))
    }

    @Test("A pose, a line or a sky change is visible")
    func poseLineAndSkyChangesAreVisible() {
        let first = Self.snapshot(Self.parameters())
        #expect(!Self.same(first, Self.snapshot(Self.parameters(posture: .walking))))
        #expect(!Self.same(first, Self.snapshot(Self.parameters(subtitle: "Walk 25 min"))))
        // The sky turns cloudy half an hour later: the entry dates differ.
        let shifted = [WeatherTransition(at: Self.at(7), weather: .clear), WeatherTransition(at: Self.at(12), weather: .cloudy)]
        #expect(!Self.same(first, Self.snapshot(Self.parameters(), weather: shifted)))
        // A transition already past in both pictures does not count.
        let past = [WeatherTransition(at: Self.at(6.5), weather: .clear), WeatherTransition(at: Self.at(11.5), weather: .cloudy)]
        #expect(Self.same(first, Self.snapshot(Self.parameters(), weather: past)))
    }

    @Test("Session segments and the age line count as entries")
    func sessionAndAgeLineEntriesCount() {
        let first = Self.snapshot(Self.parameters())
        let session = [PostureInterval(start: Self.at(10.5), end: Self.at(11), posture: .reading, positionDelta: 0)]
        #expect(!Self.same(first, Self.snapshot(Self.parameters(), postures: session)))
        #expect(!Self.same(first, Self.snapshot(Self.parameters(), ageLineUntil: Self.at(10.6))))
    }
}
