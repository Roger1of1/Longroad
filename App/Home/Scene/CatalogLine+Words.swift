import AppPresentation
import Foundation

extension CatalogLine {
    /// The line as the person reads it: its key in the app's language, its times and counts in their own formats (`locale`: the
    /// environment's, which the app's root sets).
    func words(_ locale: Locale) -> String {
        let pattern: String = Bundle.main.localizedString(forKey: key, value: nil, table: nil)
        return Self.filled(pattern, with: values) { $0.words(locale) }
    }
}

extension CatalogLine.Value {
    fileprivate func words(_ locale: Locale) -> String {
        switch self {
        case .time(let moment):
            let style: Date.FormatStyle = Date.FormatStyle().hour().minute().locale(locale)
            return moment.formatted(style)
        case .count(let count):
            let style: IntegerFormatStyle<Int> = IntegerFormatStyle<Int>().locale(locale)
            return count.formatted(style)
        case .minutes(let minutes):
            let style: IntegerFormatStyle<Int> = IntegerFormatStyle<Int>().precision(.integerLength(2...)).locale(locale)
            return minutes.formatted(style)
        case .line(let line):
            return line.words(locale)
        }
    }
}
