import AppPresentation
import SceneRendering
import SwiftUI

/// The Notebook's handle on the scene Home (21 November 2026; `SceneNotebookHandle` places it, the design source is
/// `docs/specs/ui-mocks/product-v3`, `comp=b`): a 36 x 5 pt grabber in the ground's own ink. A drag up that starts
/// on it lifts the Notebook's paper under the finger and opens it past `NotebookMotion.Pull.openDistance` (`NotebookPull`); a tap
/// opens it, as the header's mark does. The line over it is `SceneTouchCaption`, which takes no touch of its own.
///
/// - One gesture takes the press, the tap and the pull (26 November 2026): it was a button, and a pull that ended near it could
///   fire the button too, or, with the notes as a list, the button was all there was and a swipe did nothing. A finger that lifts
///   before it has moved `NotebookMotion.Pull.startDistance` taps; one that moves further pulls (upwards) or does nothing.
/// - A visual affordance, not a second control: hidden from VoiceOver (the header's Notebook button is the one way in), still a
///   44 pt target for touch, with a faint wash under a press as the header's buttons have.
/// - The ink is the ground zone's (`SceneInk.words(in: .ground)`): on the coast's grass chalk at every hour, on a road that is not known the
///   day's ink by day and chalk at night. At 0.8 of it (`strength`), a little quieter than the quick note's mark beside it, which is a button
///   of its own and whole; whole too under Increase Contrast. Until 26 December 2026 it had 0.34 to 0.6 of the ink and stood at 2:1 on the
///   grass by day (`tools/coast/ink.py` measures both marks).
/// - It arrives with the strip in the opening (`HomeScenePage`) and does nothing else: no nudge, nothing that loops
///   (docs/specs/notebook-motion.md).
struct SceneNotebookHandleView: View {
    let placed: SceneNotebookHandle.Grabber
    /// The ground's ink.
    let ink: Color
    let pull: NotebookPull
    /// Opens the Notebook (a tap, or a pull let go past its distance).
    let open: () -> Void

    @Environment(\.notebookMotion) private var motion
    @Environment(\.colorSchemeContrast) private var contrast
    /// A finger rests on the handle and has not moved: the wash under a press.
    @GestureState private var pressed = false
    /// A finger is on the handle; it resets when the touch ends or is taken away.
    @GestureState private var touching = false

    /// The grabber's share of the ground's ink.
    private static let strength: Double = 0.8

    var body: some View {
        Capsule()
            .fill(ink.opacity(contrast == .increased ? 1 : Self.strength))
            .frame(width: SceneNotebookHandle.gripSize.width, height: SceneNotebookHandle.gripSize.height)
            .frame(width: placed.target.width, height: placed.target.height)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(pressed ? ink.opacity(0.08) : Color.clear)
            }
            .contentShape(.rect)
            .gesture(handle)
            .onChange(of: touching) { _, now in
                guard !now else { return }
                NotebookPull.afterEnd(pull, motion: motion)
            }
            .accessibilityHidden(true)
            .accessibilityIdentifier(AccessibilityID.Scene.notebookHandle)
            .position(x: placed.target.midX, y: placed.target.midY)
    }

    /// How far a finger has gone from where it touched down (points).
    private static func travel(_ translation: CGSize) -> Double {
        Double(hypot(translation.width, translation.height))
    }

    /// From the touch: a press while the finger stays, the pull once it has moved `startDistance`, a tap if it lifts before.
    private var handle: some Gesture {
        let start: Double = NotebookMotion.Pull.startDistance
        return DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .updating($touching) { _, state, _ in
                state = true
            }
            .updating($pressed) { (value: DragGesture.Value, state: inout Bool, _: inout Transaction) in
                state = Self.travel(value.translation) < start
            }
            .onChanged { (value: DragGesture.Value) in
                if pull.phase != .rest || Self.travel(value.translation) >= start {
                    pull.moved(value.translation)
                }
            }
            .onEnded { (value: DragGesture.Value) in
                if pull.phase == .rest, Self.travel(value.translation) < start {
                    open()
                } else {
                    pull.released(value.translation, predicted: value.predictedEndTranslation, motion: motion, open: open)
                }
            }
    }
}

/// The line that says the picture can be touched: "Tap the road, the sky or the person" (D-UI-29, 25 December 2026; when it stands is
/// `SceneTouchHint`'s to say, where and whether it fits `SceneNotebookHandle`'s). It took the place of "Swipe up for the Notebook", which
/// explained a gesture and not the picture, and nobody knew what the Notebook was.
///
/// - Over the grabber (since 26 December 2026: it speaks of the picture, and stood under the grabber until then) it is as quiet as the line
///   there always was (14 pt). Over a card it stands alone: on the first screen it is the one thing to do besides the two buttons, and two
///   of three first-time readers nearly missed it at that size, so there it has a lead's (16.5 pt).
/// - One line that follows the text size. In the ground zone's first ink: its second falls under 4.5:1 there once the ground has turned to
///   chalk at nightfall (`tools/watercolor-art/check_scene_ink.py`; `tools/coast/ink.py` for the coast's grass). The page lays the zone's
///   veil behind it (`sceneVeil`), which follows Increase Contrast and Reduce Transparency as the headline's does.
struct SceneTouchCaption: View {
    /// In the app's language.
    let words: String
    /// No grabber stands with it.
    let standsAlone: Bool
    let ink: SceneInk.Words

    var body: some View {
        Text(verbatim: words)
            .notebookText(standsAlone ? .lead : .secondary, ink: ink.primary)
            .lineLimit(1)
            .fixedSize()
    }
}
