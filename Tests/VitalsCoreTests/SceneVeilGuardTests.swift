import Foundation
import Testing

/// Words over the scene Home's picture stand on a soft wash (`sceneVeil`), which is a little larger than they are. What they are called has to
/// come before it: called after it, the words and the wash are one element for whoever finds them by name, as large as the wash. In the Mac's
/// round of 29 December 2026 the line on the grass had no words to read and lay 7 pt over the grabber, and a page's close button was 64 pt
/// wide and stood 2 pt past the screen's edge. Neither is so on the screen.
///
/// Read from the sources, because only the Mac builds the app; there the UI tests find the words by their names.
@Suite("Source: words are named before their veil is laid behind them")
struct SceneVeilGuardTests {

    private static let veils: [String] = [".sceneVeil(", ".modifier(SheetTopVeil("]
    private static let names: [String] = [".accessibilityIdentifier(", ".accessibilityLabel(", ".accessibilityValue(", ".accessibilityHint("]

    private static func margin(_ line: String) -> Int {
        line.prefix { $0 == " " }.count
    }

    /// The veils of a source, and what is wrong with them: a name after one in the same chain of modifiers, or one that a view lays behind the
    /// whole of itself (`var body`), where a name given to that view from outside comes after it.
    private static func look(at source: String) -> (veils: Int, wrong: [String]) {
        let lines: [String] = source.components(separatedBy: "\n")
        var veiled = 0
        var wrong: [String] = []
        for (index, line) in lines.enumerated() {
            let words: String = line.trimmingCharacters(in: .whitespaces)
            guard Self.veils.contains(where: { words.hasPrefix($0) }) else { continue }
            veiled += 1
            let margin: Int = Self.margin(line)
            for next in lines.dropFirst(index + 1) {
                let rest: String = next.trimmingCharacters(in: .whitespaces)
                let indent: Int = Self.margin(next)
                // A comment between two modifiers, and what is inside one that runs over several lines.
                if rest.hasPrefix("//") || indent > margin || (indent == margin && rest.hasPrefix("}")) { continue }
                guard indent == margin, rest.hasPrefix(".") else { break }
                // A container of its own is a new element, which may be named.
                if rest.hasPrefix(".accessibilityElement(") { break }
                if Self.names.contains(where: { rest.hasPrefix($0) }) { wrong.append("\(index + 1): \(rest)") }
            }
            // The declaration it stands in: the nearest one above that is further out.
            let above: String? = lines[..<index].last { Self.margin($0) < margin && ($0.contains("some View {") || $0.contains(" -> some View")) }
            if let above, above.contains("var body: some View"), margin - Self.margin(above) <= 8 {
                wrong.append("\(index + 1): a view's own body ends in its veil")
            }
        }
        return (veiled, wrong)
    }

    @Test("no veil is followed by a name, a label, a value or a hint, and no view lays one behind the whole of itself")
    func namedBefore() throws {
        var veiled = 0
        var wrong: [String] = []
        for file in try RepositorySources.swiftFiles(in: ["App"]) {
            let found = Self.look(at: file.source)
            veiled += found.veils
            wrong += found.wrong.map { file.path + ":" + $0 }
        }
        #expect(veiled >= 6, "the veils are found")
        #expect(wrong.isEmpty, "\(wrong)")
    }

    @Test("both ways it was wrong until 30 December 2026 are seen, and the way it is now is not")
    func seesTheRound() {
        let caption = """
        struct Caption: View {
            var body: some View {
                Text(verbatim: words)
                    .fixedSize()
                    .sceneVeil(ink)
            }
        }
        """
        #expect(Self.look(at: caption).wrong == ["5: a view's own body ends in its veil"])
        let button = """
            private func closeButton() -> some View {
                return Button(action: close.action) {
                    MarkImage(.close)
                }
                .modifier(SheetTopVeil(words: words))
                // A word between.
                .accessibilityLabel(Text("common.close"))
                .accessibilityIdentifier(close.identifier)
            }
        """
        #expect(Self.look(at: button).wrong.count == 2)
        let now = """
            private func captionView() -> some View {
                caption
                    .accessibilityIdentifier(AccessibilityID.Scene.touchCaption)
                    .sceneVeil(caption.ink)
                    .position(x: line.midX, y: line.midY)
            }
        """
        #expect(Self.look(at: now).wrong.isEmpty)
        #expect(Self.look(at: now).veils == 1)
    }
}
