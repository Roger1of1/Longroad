import AppPresentation
import SceneRendering
import SwiftUI

/// The Notebook's handle on the scene Home (21 November 2026; `SceneNotebookHandle` places it, the design source is
/// `docs/specs/ui-mocks/product-v3`, `comp=b`): a 36 x 5 pt grabber in the ground's own ink, low in opacity, and until the Notebook
/// has been opened three times one quiet line under it, "Swipe up for the Notebook". A drag up that starts on it lifts the
/// Notebook's paper under the finger and opens it past `NotebookMotion.Pull.openDistance` (`NotebookPull`); a tap opens it, as the
/// header's button does.
///
/// - One gesture takes the press, the tap and the pull (26 November 2026): it was a button, and a pull that ended near it could
///   fire the button too, or, with the notes as a list, the button was all there was and a swipe did nothing. A finger that lifts
///   before it has moved `NotebookMotion.Pull.startDistance` taps; one that moves further pulls (upwards) or does nothing.
/// - A visual affordance, not a second control: hidden from VoiceOver (the header's Notebook button is the one way in), still a
///   44 pt target for touch, with a faint wash under a press as the header's buttons have.
/// - The ink is the ground zone's (`SceneInk.words(in: .ground)`): the day's ink by day and at dusk, chalk at night; the grabber at
///   0.34 of it (0.46 in chalk), and plainer under Increase Contrast (0.6); the caption in the zone's first ink (its second falls
///   under 4.5:1 there once the ground has turned to chalk at nightfall: `tools/watercolor-art/check_scene_ink.py`) on the zone's
///   veil, which follows Increase Contrast and Reduce Transparency as the verdict's does.
/// - It arrives with the strip in the opening (`HomeScenePage`) and does nothing else: no nudge, nothing that loops
///   (docs/specs/notebook-motion.md).
struct SceneNotebookHandleView: View {
    let placed: SceneNotebookHandle.Placed
    let words: SceneInk.Words
    /// The ground's words are in chalk (night).
    let chalk: Bool
    let increasedContrast: Bool
    let pull: NotebookPull
    /// Opens the Notebook (a tap, or a pull let go past its distance).
    let open: () -> Void

    @Environment(\.notebookMotion) private var motion
    /// A finger rests on the handle and has not moved: the wash under a press.
    @GestureState private var pressed = false
    /// A finger is on the handle; it resets when the touch ends or is taken away.
    @GestureState private var touching = false

    /// The grabber's opacity over the zone's ink.
    static func gripOpacity(chalk: Bool, increasedContrast: Bool) -> Double {
        if increasedContrast { return 0.6 }
        return chalk ? 0.46 : 0.34
    }

    var body: some View {
        if placed.mode != .none {
            VStack(spacing: SceneNotebookHandle.gripToCaption) {
                Capsule()
                    .fill(words.primary.opacity(Self.gripOpacity(chalk: chalk, increasedContrast: increasedContrast)))
                    .frame(width: SceneNotebookHandle.gripSize.width, height: SceneNotebookHandle.gripSize.height)
                if placed.mode == .full {
                    SceneNotebookHandleCaption(ink: words.primary)
                        .sceneVeil(words)
                }
            }
            .frame(width: placed.target.width, height: placed.target.height)
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(pressed ? words.primary.opacity(0.08) : Color.clear)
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

/// The handle's one line, in the quiet text face at 14 pt (`NotebookFont.sceneHandleCaption`), following Dynamic Type (the host
/// shows it only off the accessibility sizes, and only where it fits one line); in Chinese with 0.04 em of tracking, as the
/// prototype sets it.
struct SceneNotebookHandleCaption: View {
    let ink: Color

    @Environment(\.locale) private var locale
    /// 0.04 em of the caption's 14 pt, scaled with it.
    @ScaledMetric(relativeTo: .footnote) private var chineseKerning: CGFloat = 0.56

    var body: some View {
        let kerning: CGFloat = NotebookFont.isChinese(locale) ? chineseKerning : 0
        Text("scene.notebook.handle")
            .kerning(kerning)
            .notebookFont(NotebookFont.sceneHandleCaption)
            .foregroundStyle(ink)
            .lineLimit(1)
            .fixedSize()
    }
}
