import SceneRendering
import SwiftUI

/// The Notebook's handle on the scene Home (21 November 2026; `SceneNotebookHandle` places it, the design source is
/// `docs/specs/ui-mocks/product-v3`, `comp=b`): a 36 x 5 pt grabber in the ground's own ink, low in opacity, and until the Notebook
/// has been opened three times one quiet line under it, "Swipe up for the Notebook". A tap on it opens the Notebook, as the header's
/// button does; the swipe up on the picture is unchanged.
///
/// - A visual affordance, not a second control: hidden from VoiceOver (the header's Notebook button is the one way in), still a
///   44 pt tap target for touch, with a faint wash under a press as the header's buttons have.
/// - The ink is the ground zone's (`SceneInk.words(in: .ground)`): the day's ink by day and at dusk, chalk at night; the grabber at
///   0.34 of it (0.46 in chalk), and plainer under Increase Contrast (0.6); the caption in the zone's first ink (its second falls
///   under 4.5:1 there once the ground has turned to chalk at nightfall: `tools/watercolor-art/check_scene_ink.py`) on the zone's
///   veil, which follows Increase Contrast and Reduce Transparency as the notes' does.
/// - It arrives with the strip in the opening (`HomeScenePage`) and does nothing else: no nudge, nothing that loops
///   (docs/specs/notebook-motion.md).
struct SceneNotebookHandleView: View {
    let placed: SceneNotebookHandle.Placed
    let words: SceneInk.Words
    /// The ground's words are in chalk (night).
    let chalk: Bool
    let increasedContrast: Bool
    let action: () -> Void

    /// The grabber's opacity over the zone's ink.
    static func gripOpacity(chalk: Bool, increasedContrast: Bool) -> Double {
        if increasedContrast { return 0.6 }
        return chalk ? 0.46 : 0.34
    }

    var body: some View {
        if placed.mode != .none {
            Button(action: action) {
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
                .contentShape(.rect)
            }
            .buttonStyle(SceneHandleButtonStyle(ink: words.primary))
            .accessibilityHidden(true)
            .accessibilityIdentifier(AccessibilityID.Scene.notebookHandle)
            .position(x: placed.target.midX, y: placed.target.midY)
        }
    }
}

/// The handle's one line, in the scene Home's quiet note face at 14 pt, following Dynamic Type (the host shows it only off the
/// accessibility sizes, and only where it fits one line); in Chinese with 0.04 em of tracking, as the prototype sets it.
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

/// The handle's press: a faint wash of its ink under the finger, as the header's buttons (`SceneIconButtonStyle`).
private struct SceneHandleButtonStyle: ButtonStyle {
    let ink: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background {
                RoundedRectangle(cornerRadius: 12)
                    .fill(configuration.isPressed ? ink.opacity(0.08) : Color.clear)
            }
    }
}
