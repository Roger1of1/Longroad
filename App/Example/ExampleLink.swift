import SwiftUI

/// "See an example ›" (`scene.example.link`; Chinese "先看示例"): the pen link that opens Home on sample data (`ExampleHomeScreen`),
/// on the onboarding night-data page and on Home before its first settled picture, open or locked (`ExampleEntry`). Field
/// Notebook's pen link (`.notebookLink(.regular)`, 16 pt Medium, pen blue: "pen blue marks what can be tapped", D-UI-9), its
/// words and chevron in `LabelStampLayout` as on the night-data page's other link, so the words are offered the whole line and
/// the chevron goes under them rather than squeezing them. At least 44 × 44 pt. VoiceOver reads the words and a hint that
/// nothing of the person's is read or saved; the caller gives the identifier (`onboarding.exampleLink`, `scene.exampleLink`) and
/// the leading alignment (the style's 6 pt inset).
struct ExampleLink: View {
    let identifier: String
    /// The link's ink: nil (the default) for the pen, on paper; the words' ink where the link lies on a painted picture (the scene
    /// Home's first run over a painted, unsettled picture, `SceneHomeSketch.Plan.linksTakeWordsInk`; D-UI-17: the painting's ink by
    /// daylight, the pen is the paper's).
    var ink: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            LabelStampLayout(alignment: .center, gap: 2) {
                Text("scene.example.link")
                    .fixedSize(horizontal: false, vertical: true)
                LinkChevron()
            }
        }
        .buttonStyle(.notebookLink(.regular, ink: ink))
        .accessibilityHint(Text("scene.example.link.hint"))
        .accessibilityIdentifier(identifier)
    }
}

#if DEBUG
/// Preview: the link on the pad, light and dark.
private struct ExampleLinkPreview: View {
    var body: some View {
        ExampleLink(identifier: "preview.exampleLink") {}
            .padding(.leading, NotebookMetrics.textLeading - 6)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, 24)
            .notebookPage(pattern: .grid(offset: NotebookMetrics.homeGridOffset))
    }
}

#Preview("Example link, light") {
    ExampleLinkPreview()
}

#Preview("Example link, dark") {
    ExampleLinkPreview()
        .preferredColorScheme(.dark)
}
#endif
