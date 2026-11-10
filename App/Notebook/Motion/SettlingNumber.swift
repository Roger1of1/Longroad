import AppPresentation
import SwiftUI

// Measured numbers settle (docs/specs/notebook-motion.md, rule 2): a monospaced readout that is the hero of its card (6,240
// steps; 46 ms; 4 h 10 m) settles into place like an instrument the first time it is read, from 92 % of its value over about
// 0.45 s; when its value changes in place, the old number gives way to the new in a short cross-fade with a 4-pt slide in the
// direction of the change. Small numbers do not animate. A readout says where it is and what it reads (`settles(at:value:)`);
// each of its numbers is a `SettlingNumber`. Outside such a readout, with Reduce Motion and in the UI tests' still mode, a
// number is the plain text it always was.

/// What a settling readout's numbers read (`EnvironmentValues.notebookSettle`).
struct SettleState: Sendable, Equatable {
    /// A readout settles here (full motion). False: its numbers are plain text.
    var isHosted: Bool
    /// The numbers stand on their value. False: at their starting share, not yet read.
    var isSettled: Bool
    /// The readout is settling now: the numbers animate when `isSettled` turns true.
    var isRunning: Bool
    /// How long the settling waits (paper that is still arriving).
    var lead: TimeInterval
    /// The readout's value: a new one is a new number, which takes the old one's place.
    var value: Int
    /// Which way the value last changed in place: 1 up, -1 down, 0 not.
    var direction: Int

    /// A number outside any settling readout.
    static let plain = SettleState(isHosted: false, isSettled: true, isRunning: false, lead: 0, value: 0, direction: 0)

    /// The animation the numbers settle on, or none while nothing settles.
    var animation: Animation? {
        isRunning ? NotebookMotion.Number.settle.animation.delay(lead) : nil
    }
}

private struct SettleStateKey: EnvironmentKey {
    static let defaultValue: SettleState = .plain
}

extension EnvironmentValues {
    /// The settling readout the numbers here belong to (`settles(at:value:)`); plain outside one.
    var notebookSettle: SettleState {
        get { self[SettleStateKey.self] }
        set { self[SettleStateKey.self] = newValue }
    }
}

extension View {
    /// The hero readout in this view settles on its value the first time it is in view, once per run of the app
    /// (`SettlingNumber` draws its numbers), and lets a value that changes in place take the old one's place. `place` names the
    /// readout in the notebook ("home.road", "detail.slope"); `value` is what it reads, in the unit it counts (steps, whole
    /// milliseconds, minutes).
    func settles(at place: String, value: Int) -> some View {
        modifier(SettlingReadout(place: place, value: value))
    }
}

private struct SettlingReadout: ViewModifier {
    let place: String
    let value: Int

    @Environment(\.notebookMotion) private var motion
    /// The value this readout showed last (the old one, in the update that brings a new one).
    @State private var shownValue: Int?

    @ViewBuilder
    func body(content: Content) -> some View {
        if motion == .full {
            let direction: Int = shownValue.map { old in SettlingAmount.direction(from: old, to: value) } ?? 0
            content
                .modifier(MotionOnceHost(place: place, fingerprint: 0, rule: .firstOnly) { phase, lead in
                    MotionEnvironment(keyPath: \.notebookSettle, value: SettleState(
                        isHosted: true, isSettled: phase != .armed, isRunning: phase == .running, lead: lead, value: value,
                        direction: direction
                    ))
                })
                .animation(NotebookMotion.Number.change.animation, value: value)
                .onChange(of: value, initial: true) { _, new in
                    shownValue = new
                }
        } else {
            content
        }
    }
}

/// One number of a readout: its text, and its text for a share of the way to it. In a settling readout (`settles(at:value:)`)
/// it counts up to its value and gives way to a new one; anywhere else it is the plain text.
///
/// The text at rest keeps the number's place (it is laid out and read by VoiceOver from the first moment, never drawn while
/// the readout is hosted), and the number on its way is drawn over it, at its trailing edge, so a unit after it never moves
/// while the digits settle. A number on its way is never wider than the one it ends on (`SettlingAmount`).
struct SettlingNumber: View {
    let number: Text
    /// The text when `progress` (0…1) of the way from the starting share is done; nil: this number does not settle.
    let onTheWay: ((Double) -> Text)?

    @Environment(\.notebookSettle) private var settle

    var body: some View {
        if settle.isHosted, let onTheWay {
            SettlingNumberText(progress: settle.isSettled ? 1 : 0, number: number, onTheWay: onTheWay)
                .animation(settle.animation, value: settle.isSettled)
                .id(settle.value)
                .transition(.asymmetric(insertion: Self.arrival(from: settle.direction), removal: .opacity))
        } else {
            number
        }
    }

    /// A new value comes in from the side it moved from: up into place when it rose, down when it fell.
    private static func arrival(from direction: Int) -> AnyTransition {
        let travel: CGFloat = CGFloat(NotebookMotion.Number.changeTravel) * CGFloat(direction)
        return .modifier(active: NumberSlide(offset: travel, opacity: 0), identity: NumberSlide(offset: 0, opacity: 1))
    }
}

/// The number at one moment of its way. `Animatable`: SwiftUI gives it every step between 0 and 1 while the readout settles.
private struct SettlingNumberText: View, Animatable {
    var progress: Double
    let number: Text
    let onTheWay: (Double) -> Text

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        number
            .opacity(0)
            .overlay(alignment: .trailing) {
                onTheWay(progress)
                    .lineLimit(1)
                    .accessibilityHidden(true)
            }
            // VoiceOver reads the number at rest, whatever is drawn at this moment.
            .accessibilityRepresentation {
                number
            }
    }
}

/// A number's slide as it takes another's place.
private struct NumberSlide: ViewModifier {
    let offset: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .offset(y: offset)
            .opacity(opacity)
    }
}
