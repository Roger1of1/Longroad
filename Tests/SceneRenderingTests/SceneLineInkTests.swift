import Foundation
import SceneEngine
import Testing
@testable import SceneRendering

/// The ink of the Home Screen widgets' words (25 December 2026, D-UI-25): it turns to chalk where the picture under it turns to the
/// night, never a step apart from it, and in the coast's dark grass it is chalk all day, so the words are never dark on dark.
@Suite("The ink of the line in the widget's sky")
struct SceneLineInkTests {

    private static func parameters(weather: Weather?, sketch: SketchFlags = []) -> SceneParameters {
        SceneParameters(
            slopeTier: .steady, position: 0.4, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: .walking, keyframePhase: 0, sketch: sketch, figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version
        )
    }

    private static func ink(
        _ parameters: SceneParameters, minute: Double, dark: Bool = false, onCoast: Bool = false, inTheGround: Bool = false
    ) -> SceneLineInk {
        SceneLineInk(
            parameters: parameters, daylight: SceneDaylight(minuteOfDay: minute), darkAppearance: dark, onCoast: onCoast,
            inTheGround: inTheGround
        )
    }

    @Test("Over a painted sky the words turn with the art, at every minute of the day, whatever the appearance")
    func turnsWithTheArt() {
        for weather in Weather.allCases {
            let picture: SceneParameters = Self.parameters(weather: weather)
            for minute in stride(from: 0.0, to: 1_440, by: 1) {
                let night: Bool = SceneDaylight(minuteOfDay: minute).paintsNight
                #expect(Self.ink(picture, minute: minute) == (night ? .chalk : .ink))
                #expect(Self.ink(picture, minute: minute, dark: true) == (night ? .chalk : .ink))
            }
        }
        #expect(Self.ink(Self.parameters(weather: .clear), minute: 720) == .ink)
        #expect(Self.ink(Self.parameters(weather: .rain), minute: 1_320) == .chalk)
    }

    @Test("Over a sky with no weather they turn as its paper does; in a full sketch with the appearance")
    func withoutAWeather() {
        let blank: SceneParameters = Self.parameters(weather: nil, sketch: .emptySky)
        for minute in stride(from: 0.0, to: 1_440, by: 1) {
            let dark: Bool = SceneDaylight(minuteOfDay: minute).inkShare >= 0.5
            #expect(Self.ink(blank, minute: minute) == (dark ? .chalk : .ink))
        }
        // A forecast the sketch hides is not in the sky.
        let hidden: SceneParameters = Self.parameters(weather: .clear, sketch: .emptySky)
        #expect(Self.ink(hidden, minute: 1_122) == Self.ink(blank, minute: 1_122))
        let sketch: SceneParameters = Self.parameters(weather: nil, sketch: [.emptySky, .dashedGround])
        for minute in [60.0, 720, 1_320] {
            #expect(Self.ink(sketch, minute: minute) == .ink)
            #expect(Self.ink(sketch, minute: minute, dark: true) == .chalk)
        }
    }

    @Test("On the coast they turn with the art over every sky, the pale one too; in its grass they are chalk all day, but for the pale grass of a road not known")
    func onTheCoast() {
        for minute in stride(from: 0.0, to: 1_440, by: 1) {
            let art: SceneLineInk = SceneDaylight(minuteOfDay: minute).paintsNight ? .chalk : .ink
            for weather in Weather.allCases + [nil] {
                let known: SceneParameters = Self.parameters(weather: weather, sketch: weather == nil ? .emptySky : [])
                #expect(Self.ink(known, minute: minute, onCoast: true) == art)
                #expect(Self.ink(known, minute: minute, onCoast: true, inTheGround: true) == .chalk)
            }
            let noRoad: SceneParameters = Self.parameters(weather: .cloudy, sketch: .dashedGround)
            #expect(Self.ink(noRoad, minute: minute, onCoast: true) == art)
            #expect(Self.ink(noRoad, minute: minute, onCoast: true, inTheGround: true) == art)
        }
        // A full sketch is pencil on the page, without the coast; and on the painted hill every word has the sky's ink.
        let sketch: SceneParameters = Self.parameters(weather: nil, sketch: [.emptySky, .dashedGround])
        for minute in [60.0, 720, 1_320] {
            for inTheGround in [false, true] {
                #expect(Self.ink(sketch, minute: minute, onCoast: true, inTheGround: inTheGround) == .ink)
                #expect(Self.ink(sketch, minute: minute, dark: true, onCoast: true, inTheGround: inTheGround) == .chalk)
                let hill: SceneParameters = Self.parameters(weather: .clear)
                #expect(Self.ink(hill, minute: minute, inTheGround: inTheGround) == Self.ink(hill, minute: minute))
            }
        }
    }

    @Test("Two inks far apart, further still under Increase Contrast")
    func theInks() {
        func brightness(_ ink: SceneLineInk, _ increased: Bool) -> UInt32 {
            let hex: UInt32 = ink.hex(increasedContrast: increased)
            return (hex >> 16) & 0xFF + (hex >> 8) & 0xFF + hex & 0xFF
        }
        #expect(SceneLineInk.ink.hex(increasedContrast: false) == 0x262C38)
        #expect(SceneLineInk.chalk.hex(increasedContrast: false) == 0xF0EADF)
        #expect(brightness(.ink, true) < brightness(.ink, false))
        #expect(brightness(.chalk, true) > brightness(.chalk, false))
    }
}
