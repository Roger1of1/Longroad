import Foundation
import SceneEngine
import Testing
import VitalsCore

/// The SceneEngine values `FocusSessionTests.LiveActivityLimitsTests` restates (that target links FocusSession and VitalsCore only)
/// to build the largest Live Activity content: the 3-hour forecast window the content's weather changes come from, the 5-minute
/// grid that allows at most one change per point, and the longest weather word. If one of them changes, the worst case there
/// must change with it (WG-1, 1 November 2026).
@Suite("Live Activity size: the SceneEngine values the 4 KB test assumes")
struct FocusActivitySizeAssumptionsTests {

    @Test("Forecast window 3 h on a 5-minute grid (at most 36 changes ahead); the longest weather raw value is \"cloudy\"")
    func assumptionsHold() {
        #expect(SceneConstants.Forecast.forecastWindow == 3 * 3_600)
        #expect(SceneConstants.Forecast.timelineStep == HealthBuckets.length)
        #expect(Int(SceneConstants.Forecast.forecastWindow / SceneConstants.Forecast.timelineStep) == 36)
        let longest = Weather.allCases.map(\.rawValue).max { $0.utf8.count < $1.utf8.count }
        #expect(longest?.utf8.count == "cloudy".utf8.count)
    }
}
