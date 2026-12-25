import AppPresentation
import SwiftUI

/// Puts the scene Home's answer away when its time is up (D-UI-25, 25 December 2026; `NotebookMotion.Answer.hold`), and when the
/// app is left, so that whoever comes back finds the day's sentence.
///
/// - The time runs only while the answer is in sight (`inSight`: Home's readings are in and no sheet lies over it) and the app is
///   active; a sheet or another app takes it off, and it starts afresh when Home is back. Another answer starts it afresh too.
/// - No limit under VoiceOver, under Switch Control and at the accessibility text sizes (`SceneTouch.hold`): the answer stands until
///   another part is touched, or the sky beside them. Nor in the UI tests' still mode (`NotebookMotionMode.still`), so that no
///   screenshot and no audit meets a page that changes by itself.
struct SceneAnswerClock: ViewModifier {
    @Binding var touch: SceneTouch
    let inSight: Bool

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.notebookMotion) private var motion

    /// What the running time belongs to: a change of any of it ends that time.
    private struct Wait: Equatable {
        let asked: SceneTouch.Asked?
        let inSight: Bool
        let hold: TimeInterval?
    }

    func body(content: Content) -> some View {
        let hold: TimeInterval? = motion == .still ? nil : SceneTouch.hold(
            voiceOver: voiceOver, switchControl: switchControl, accessibilitySize: dynamicTypeSize.isAccessibilitySize
        )
        let wait = Wait(asked: touch.asked, inSight: inSight && scenePhase == .active, hold: hold)
        content
            .task(id: wait) { await run(wait) }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { touch.putAway() }
            }
    }

    private func run(_ wait: Wait) async {
        guard wait.asked != nil, wait.inSight, let hold = wait.hold else { return }
        do {
            try await Task.sleep(for: .seconds(hold))
        } catch {
            return
        }
        touch.putAway()
    }
}
