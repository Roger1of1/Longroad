import Foundation

/// Where a sentence in the headline's place breaks when one line cannot hold it (D-UI-25, the plan's 3.10 b): after its first
/// clause, so that "You slept less. You may feel old today" is not cut as "…You may feel / old today" and a Chinese line does not
/// leave one character alone. The view tries the sentence on one line, then this, then the plain wrap; VoiceOver keeps the
/// sentence whole.
///
/// Never after a colon (`docs/plans/2026-12-25-coast-and-pages.md`, 4.2): "Uphill:" alone on its line is a word of the picture without what
/// it means. Such an answer is one clause, and one clause breaks near its middle: "Uphill: your body / needs more rest", not "…needs
/// more / rest".
public enum HeadlineBreak {

    /// The ends of a clause, the strongest first: semicolon, full stop, comma, each in its full-width form and in the Latin one. The
    /// Latin ones count only before a space: "7.5" has none.
    private static let ends: [[String]] = [["\u{FF1B}", "; "], ["\u{3002}", ". "], ["\u{FF0C}", ", "]]

    /// `sentence` on two lines, broken after the first end of a clause of the strongest kind it has, or near its middle where it is one
    /// clause; nil where there is no place to break: a single word, or Chinese, which wraps by the character.
    public static func broken(_ sentence: String) -> String? {
        let clauses: [String] = clauses(sentence)
        return clauses.count > 1 ? clauses.joined(separator: "\n") : halved(sentence)
    }

    /// `sentence` cut after the first end of a clause of the strongest kind it has, or whole where it is one clause. The pages behind Home's
    /// picture give each a line of its own and let each wrap into even lines (`PageHeadline`).
    public static func clauses(_ sentence: String) -> [String] {
        for kind in ends {
            guard let end = kind.compactMap({ sentence.range(of: $0) }).min(by: { $0.lowerBound < $1.lowerBound }) else { continue }
            let first: String = sentence[..<end.upperBound].trimmingCharacters(in: .whitespaces)
            let second: String = sentence[end.upperBound...].trimmingCharacters(in: .whitespaces)
            return second.isEmpty ? [sentence] : [first, second]
        }
        return [sentence]
    }

    /// Broken at the space that leaves the two lines nearest in length.
    private static func halved(_ sentence: String) -> String? {
        let characters: [Character] = Array(sentence)
        let spaces: [Int] = characters.indices.filter { characters[$0] == " " }
        guard let middle = spaces.min(by: { abs(2 * $0 + 1 - characters.count) < abs(2 * $1 + 1 - characters.count) }) else { return nil }
        return String(characters[..<middle]) + "\n" + String(characters[(middle + 1)...])
    }
}
