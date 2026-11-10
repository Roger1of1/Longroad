import AppPresentation
import SwiftUI

// The notebook's motion in the app (docs/specs/notebook-motion.md; the numbers are `NotebookMotion` in AppPresentation): how
// much may move, the memory of what already has, and when the paper a view lies on has arrived. Everything the motion language
// adds reads `notebookMotion` and stands still in the UI tests' deterministic mode.

/// How much the notebook's UI may move.
enum NotebookMotionMode: Sendable, Equatable {
    /// The motion language as written.
    case full
    /// Reduce Motion: every movement is replaced by a plain 0.15 s fade or by nothing; ink is there complete, numbers show
    /// their value.
    case reduced
    /// The UI tests' deterministic mode (`-DVMotion off`, `DebugLaunchScreen.pinsMotion`): nothing the motion language adds
    /// animates, and every view is in its end state from its first frame, drawn by the same views as before there was motion.
    case still

    /// The animation a change that stays a change under Reduce Motion runs on (a section unfolding, a card arriving): itself,
    /// the plain fade's timing with Reduce Motion, none in the still mode.
    func movement(_ animation: Animation) -> Animation? {
        switch self {
        case .full: animation
        case .reduced: NotebookMotion.Reduced.fade.animation
        case .still: nil
        }
    }
}

private struct NotebookMotionPinKey: EnvironmentKey {
    /// Read once from the launch arguments, so every view has it without anyone handing it down: sheets, covers and previews
    /// included.
    static let defaultValue: Bool = DebugLaunchScreen.pinsMotion
}

private struct NotebookMotionMemoryKey: EnvironmentKey {
    static let defaultValue: NotebookMotionMemory = NotebookMotionMemory.shared
}

private struct NotebookArrivalKey: EnvironmentKey {
    static let defaultValue: NotebookArrival? = nil
}

private struct NotebookMotionPlaceKey: EnvironmentKey {
    static let defaultValue: String = ""
}

extension EnvironmentValues {
    /// The notebook's motion stands still (`NotebookMotionMode.still`). The default is the UI tests' launch argument; a preview
    /// may set it.
    var notebookMotionPinned: Bool {
        get { self[NotebookMotionPinKey.self] }
        set { self[NotebookMotionPinKey.self] = newValue }
    }

    /// How much the notebook's UI may move here: still under the UI tests' pin, reduced with Reduce Motion, else full.
    var notebookMotion: NotebookMotionMode {
        if notebookMotionPinned { return .still }
        return accessibilityReduceMotion ? .reduced : .full
    }

    /// The memory of what was already written or laid down (the app's one, unless a preview brings its own).
    var notebookMotionMemory: NotebookMotionMemory {
        get { self[NotebookMotionMemoryKey.self] }
        set { self[NotebookMotionMemoryKey.self] = newValue }
    }

    /// When the paper the views here lie on has arrived (a sheet still rising, a row still unfolding); nil: it is there.
    var notebookArrival: NotebookArrival? {
        get { self[NotebookArrivalKey.self] }
        set { self[NotebookArrivalKey.self] = newValue }
    }

    /// Put before the places the views here name in the memory ("example." on the example's Home, whose pages are not the
    /// person's own).
    var notebookMotionPlace: String {
        get { self[NotebookMotionPlaceKey.self] }
        set { self[NotebookMotionPlaceKey.self] = newValue }
    }
}

/// The app's motion memory (`MotionLedger`): what was already written or laid down, for the life of the process. Views are
/// rebuilt often (Home's text with every change of its schedule, a sheet each time it opens), so they ask here before they
/// animate. Not observed: a view looks once, when it is made, and records when its motion runs.
@MainActor
final class NotebookMotionMemory {
    /// The app's one memory.
    nonisolated static let shared = NotebookMotionMemory()

    private var ledger = MotionLedger()

    nonisolated init() {}

    /// What recording `fingerprint` at `place` would find there (`MotionLedger.entry`).
    func entry(_ place: String, _ fingerprint: Int) -> MotionLedger.Entry {
        ledger.entry(place, fingerprint)
    }

    @discardableResult
    func record(_ place: String, _ fingerprint: Int) -> MotionLedger.Entry {
        ledger.record(place, fingerprint)
    }
}

/// When the paper a view lies on has arrived: what is written on it waits until then.
struct NotebookArrival: Sendable, Equatable {
    let settlesAt: Date
}

extension View {
    /// What is written on this view waits `lead` seconds from the moment the view is made: its paper is still arriving (a
    /// sheet rising, a row unfolding in its turn). Later it is simply there, and ink that comes into view starts at once.
    func notebookArrives(after lead: TimeInterval) -> some View {
        modifier(NotebookArrivalStamp(lead: lead))
    }
}

private struct NotebookArrivalStamp: ViewModifier {
    let lead: TimeInterval

    /// The moment this view was made (the first value is the one kept).
    @State private var madeAt = Date()

    func body(content: Content) -> some View {
        content
            .environment(\.notebookArrival, NotebookArrival(settlesAt: madeAt.addingTimeInterval(lead)))
    }
}

extension MotionCurve {
    /// The SwiftUI animation that runs this curve.
    var animation: Animation {
        .timingCurve(x1, y1, x2, y2, duration: duration)
    }
}

extension MotionSpring {
    /// The SwiftUI animation that runs this spring.
    var animation: Animation {
        .spring(response: response, dampingFraction: dampingFraction)
    }
}

extension MotionBeat {
    /// The beat's animation, `lead` seconds later than the beat itself says.
    func animation(after lead: TimeInterval = 0) -> Animation {
        curve.animation.delay(delay + lead)
    }
}
