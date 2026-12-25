import Foundation
import Testing
import VitalsCore
@testable import SceneEngine

/// Who walks by day (`SceneParameters.walkingByDay(focusActive:)`; D-UI-25, docs/plans/2026-12-24-clear-first-minute.md, section
/// 3.8.3): the one rule Home's picture and the drawn widget share, checked over every posture, energy, recovery and session, with
/// the quiet states listed by name.
@Suite("He keeps walking by day, and sits only for a reason")
struct WalkingByDayTests {

    /// One of every state the rule tells apart.
    struct State: Hashable, CustomStringConvertible {
        let posture: Posture
        let band: SpiritBand
        let recovering: Bool
        let focusActive: Bool

        var description: String {
            "\(posture.rawValue) \(band.rawValue)\(recovering ? " recovering" : "")\(focusActive ? " in focus" : "")"
        }

        static let all: [State] = {
            var states: [State] = []
            for posture in Posture.allCases {
                for band in SpiritBand.allCases {
                    for recovering in [false, true] {
                        for focusActive in [false, true] {
                            states.append(State(posture: posture, band: band, recovering: recovering, focusActive: focusActive))
                        }
                    }
                }
            }
            return states
        }()
    }

    static func parameters(
        posture: Posture, band: SpiritBand?, recovering: Bool = false, reading: Bool = true, sketch: SketchFlags = []
    ) -> SceneParameters {
        let spirit: Spirit = (band ?? .steady).spirit
        let read: SpiritReading = SpiritReading(source: band == nil ? .unknown : .predicted, band: band)
        return SceneParameters(
            slopeTier: .care, position: 0.4, projectedPosition: 0.55, weather: .cloudy,
            body: .level, spirit: spirit, posture: posture, keyframePhase: 0, sketch: sketch, figureOpacity: 1,
            subtitle: "Walk 25 min today", ageLine: "38", sceneVersion: SceneEngine.version, spiritReading: reading ? read : nil,
            figureAge: .old, recovering: recovering
        )
    }

    @Test("He walks when he stands or reads, no session runs, he is not recovering and his energy is high or steady; else nothing changes")
    func everyState() {
        for state in State.all {
            let before: SceneParameters = Self.parameters(posture: state.posture, band: state.band, recovering: state.recovering)
            let after: SceneParameters = before.walkingByDay(focusActive: state.focusActive)
            let fine: Bool = state.band == .high || state.band == .steady
            let idle: Bool = state.posture == .standing || state.posture == .reading
            let walks: Bool = idle && fine && !state.recovering && !state.focusActive
            #expect(after.posture == (walks ? .walking : state.posture), "\(state)")
            if !walks { #expect(after == before, "\(state)") }
        }
    }

    @Test("The quiet states, by name: what still keeps him from walking")
    func quietStates() {
        // A focus session's reading stretch; the same outside a session walks.
        #expect(Self.parameters(posture: .reading, band: .high).walkingByDay(focusActive: true).posture == .reading)
        // Low energy, seated and standing.
        for band in [SpiritBand.low, .drained] {
            #expect(Self.parameters(posture: .reading, band: band).walkingByDay(focusActive: false).posture == .reading)
            #expect(Self.parameters(posture: .standing, band: band).walkingByDay(focusActive: false).posture == .standing)
        }
        // Resting: a Very low morning, after a workout and near bedtime (`PostureMapper`), whatever the energy.
        for band in SpiritBand.allCases {
            #expect(Self.parameters(posture: .resting, band: band).walkingByDay(focusActive: false).posture == .resting)
        }
        // On his feet after a workout.
        #expect(Self.parameters(posture: .standing, band: .steady, recovering: true).walkingByDay(focusActive: false).posture == .standing)
        // The reasons `PostureMapper` gives resting for, from the seated state it reads them on.
        let now: Date = SceneFixtures.now
        func seated(tier: StatusTier? = .steady, recovery: Double = 0, bedtime: Date? = SceneFixtures.bedtime) -> Posture {
            let posture: Posture = PostureMapper.posture(
                activity: .sedentary, stateDuration: 3_600, exerciseRecovery: recovery, statusTier: tier, now: now,
                habitualBedtime: bedtime, session: nil
            )
            return Self.parameters(posture: posture, band: .high).walkingByDay(focusActive: false).posture
        }
        #expect(seated() == .walking, "an ordinary hour at a desk")
        #expect(seated(tier: .recover) == .resting, "a Very low morning")
        #expect(seated(recovery: 0.2) == .resting, "after a workout")
        #expect(seated(bedtime: now.addingTimeInterval(20 * 60)) == .resting, "near bedtime")
    }

    @Test("Only the posture changes: the day's age, the reading, the sentence, the place and the sky stay")
    func onlyThePosture() {
        let before: SceneParameters = Self.parameters(posture: .standing, band: .high, sketch: [.lockedBody])
        let after: SceneParameters = before.walkingByDay(focusActive: false)
        #expect(after.posture == .walking)
        #expect(after == before.replacing(
            weather: before.weather, posture: .walking, position: before.position, projectedPosition: before.projectedPosition,
            subtitle: before.subtitle, advice: before.advice, spirit: before.spirit, spiritReading: before.spiritReading,
            recovering: before.recovering
        ))
        #expect(after.figureAge == .old && after.spiritReading == before.spiritReading && after.subtitle == before.subtitle)
        #expect(after.walkingByDay(focusActive: false) == after, "applied twice it changes nothing more")
    }

    @Test("The band: the reading's, steady when unknown; without a reading the spirit's own band, else the nearest by eye brightness")
    func band() {
        for band in SpiritBand.allCases {
            #expect(Self.parameters(posture: .standing, band: band).figureEnergyBand == band)
            #expect(Self.parameters(posture: .standing, band: band, reading: false).figureEnergyBand == band)
        }
        #expect(Self.parameters(posture: .standing, band: nil).figureEnergyBand == .steady)
        let base: SceneParameters = Self.parameters(posture: .standing, band: .steady, reading: false)
        func dimmed(to brightness: Double) -> SceneParameters {
            let spirit = Spirit(eyeBrightness: brightness, headPitchDegrees: 1, footLift: 1, cadenceScale: 1)
            return base.replacing(
                weather: base.weather, posture: base.posture, position: base.position, projectedPosition: base.projectedPosition,
                subtitle: base.subtitle, advice: base.advice, spirit: spirit, spiritReading: nil, recovering: false
            )
        }
        #expect(dimmed(to: 0.97).figureEnergyBand == .high)
        #expect(dimmed(to: 0.62).figureEnergyBand == .low)
        #expect(dimmed(to: 0.1).figureEnergyBand == .drained)
        // An unknown energy is drawn steady, so by day he walks (no reading is no reason to sit).
        #expect(Self.parameters(posture: .reading, band: nil).walkingByDay(focusActive: false).posture == .walking)
    }
}
