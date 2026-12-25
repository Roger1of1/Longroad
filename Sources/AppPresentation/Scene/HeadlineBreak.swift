import Foundation

/// Where a sentence in the headline's place breaks when one line cannot hold it (D-UI-25, the plan's 3.10 b): after its first
/// clause, so that "You slept less, so you look old today" is not cut as "…so you look / old today" and a Chinese line does not
/// leave one character alone. The view tries the sentence on one line, then this, then the plain wrap; VoiceOver keeps the
/// sentence whole.
public enum HeadlineBreak {

    /// The ends of a clause, the strongest first: semicolon, full stop, comma, colon, each in its full-width form and in the Latin
    /// one. The Latin ones count only before a space: "2:45 PM" and "7.5" have none.
    private static let ends: [[String]] = [["\u{FF1B}", "; "], ["\u{3002}", ". "], ["\u{FF0C}", ", "], ["\u{FF1A}", ": "]]

    /// `sentence` on two lines, broken after the first end of a clause of the strongest kind it has; nil where it has none, or
    /// nothing after it.
    public static func broken(_ sentence: String) -> String? {
        for kind in ends {
            guard let end = kind.compactMap({ sentence.range(of: $0) }).min(by: { $0.lowerBound < $1.lowerBound }) else { continue }
            let first = sentence[..<end.upperBound].trimmingCharacters(in: .whitespaces)
            let second = sentence[end.upperBound...].trimmingCharacters(in: .whitespaces)
            return second.isEmpty ? nil : first + "\n" + second
        }
        return nil
    }
}
