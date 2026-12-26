import AppPresentation
import Foundation
import Testing

/// What the pages' tests share: a page's answer as a person reads it, in one language.
struct PageWords: Equatable, CustomStringConvertible {
    let headline: String
    let line: String?
    let advice: String?

    init(_ headline: String, _ line: String?, _ advice: String?) {
        self.headline = headline
        self.line = line
        self.advice = advice
    }

    init(_ answer: PageAnswer, _ language: CatalogText.Language) {
        let text = CatalogText.shared
        self.init(text.words(answer.headline, language), answer.line.map { text.words($0, language) }, answer.advice.map { text.words($0, language) })
    }

    var description: String { "\(headline) | \(line ?? "-") | \(advice ?? "-")" }

    /// Every line of `answer` is in the catalogue in Chinese too, with all its places filled.
    static func isWholeInChinese(_ answer: PageAnswer) -> Bool {
        let words = PageWords(answer, .chinese)
        return [words.headline, words.line, words.advice].compactMap { $0 }.allSatisfy { line in
            !line.contains("[") && !line.contains("%@") && !line.contains("lld")
        }
    }
}
