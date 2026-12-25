import Foundation

/// A line of the string catalogue chosen by pure code, with what fills its places (D-UI-25, 25 December 2026). Which line a state
/// gets, and with which time or count, is decided and tested here, against the catalogue itself in both languages; the app looks
/// the key up in its own language and writes the values the person's way (App, `CatalogLine.words`).
///
/// A key is written as SwiftUI would make it from an interpolation, its places as `\(CatalogLine.text)` and
/// `\(CatalogLine.number)`, so that the catalogue's checks (no dead key, no missing one) read it like any other.
public struct CatalogLine: Sendable, Hashable {

    /// What fills a place in a line.
    public enum Value: Sendable, Hashable {
        /// A moment of the day, in the person's own clock style ("2:45 PM", "14:45").
        case time(Date)
        /// A count, with the person's own grouping of digits ("8,100").
        case count(Int)
        /// The minutes after an hour, always two digits ("5 h 05").
        case minutes(Int)
        /// Another line of the catalogue.
        case line(CatalogLine)
    }

    /// The key as the catalogue has it, its specifiers included.
    public let key: String
    /// What fills the key's places, in their order.
    public let values: [Value]

    public init(_ key: String, _ values: Value...) {
        self.key = key
        self.values = values
    }

    /// A key's place for words, and for a whole number.
    public static let text = "%@"
    public static let number = "%lld"

    /// `pattern` (the key's value in one language) with its places filled by `values`, each written by `write`: "%@" and "%lld" take
    /// the next value, "%2$@" the second whatever its place in the sentence, "%%" is a percent sign. A place without a value stays
    /// as it is, which the tests would show.
    public static func filled(_ pattern: String, with values: [Value], write: (Value) -> String) -> String {
        var result = ""
        var next = 0
        var rest = pattern[...]
        while let percent = rest.firstIndex(of: "%") {
            result += rest[..<percent]
            let tail = rest[rest.index(after: percent)...]
            if tail.first == "%" {
                result += "%"
                rest = tail.dropFirst()
                continue
            }
            let digits = tail.prefix(while: \.isNumber)
            let isPositioned: Bool = !digits.isEmpty && tail.dropFirst(digits.count).first == "$"
            let form = isPositioned ? tail.dropFirst(digits.count + 1) : tail
            guard let specifier = ["@", "lld"].first(where: form.hasPrefix) else {
                result += "%"
                rest = tail
                continue
            }
            let index: Int = isPositioned ? (Int(digits) ?? 0) - 1 : next
            if !isPositioned { next += 1 }
            rest = form.dropFirst(specifier.count)
            result += values.indices.contains(index) ? write(values[index]) : "%" + tail.prefix(upTo: rest.startIndex)
        }
        return result + rest
    }
}
