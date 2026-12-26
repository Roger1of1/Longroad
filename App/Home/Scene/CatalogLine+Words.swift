import AppPresentation
import Foundation

extension CatalogLine {
    /// The line as the person reads it: its key in the app's language, its times, counts and lengths of time in their own formats
    /// (`locale`: the environment's, which the app's root sets).
    func words(_ locale: Locale) -> String { written(locale, spoken: false) }

    /// The line as VoiceOver says it: the same words, a length of time with its units in full.
    func spoken(_ locale: Locale) -> String { written(locale, spoken: true) }

    private func written(_ locale: Locale, spoken: Bool) -> String {
        let pattern: String = Bundle.main.localizedString(forKey: key, value: nil, table: nil)
        return Self.filled(pattern, with: values) { $0.written(locale, spoken: spoken) }
    }
}

extension CatalogLine.Value {
    fileprivate func written(_ locale: Locale, spoken: Bool) -> String {
        switch self {
        case .time(let moment):
            let style: Date.FormatStyle = Date.FormatStyle().hour().minute().locale(locale)
            return moment.formatted(style)
        case .count(let count):
            let style: IntegerFormatStyle<Int> = IntegerFormatStyle<Int>().locale(locale)
            return count.formatted(style)
        case .length(let parts):
            return spoken ? parts.spoken(locale) : parts.words(locale)
        }
    }
}

extension DurationParts {
    /// "5h 50m", "8h", "45 min" (`CatalogLine.duration`).
    func words(_ locale: Locale) -> String { CatalogLine.duration(self).words(locale) }

    /// "5 hours, 50 minutes", for VoiceOver, which can take "50m" for metres.
    func spoken(_ locale: Locale) -> String {
        let style: Duration.UnitsFormatStyle = Duration.UnitsFormatStyle.units(allowed: [.hours, .minutes], width: .wide).locale(locale)
        return Duration.seconds(hours * 3_600 + minutes * 60).formatted(style)
    }
}
