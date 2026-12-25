import AppPresentation
import Foundation

/// The string catalogue as the tests of pure lines read it (`CatalogLine`): a line's words in one language, its times and counts
/// written in one fixed way. Straight from `Shared/Localizable.xcstrings`, so that a test sees what a person reads.
struct CatalogText: Sendable {

    enum Language: String, CaseIterable, Sendable {
        case english = "en"
        case chinese = "zh-Hans"
    }

    /// Key, then language: the value of an entry without plural forms.
    private let strings: [String: [String: String]]

    static let shared: CatalogText = {
        do {
            return try CatalogText()
        } catch {
            fatalError("Shared/Localizable.xcstrings cannot be read: \(error)")
        }
    }()

    private init() throws {
        // Tests/AppPresentationTests/Scene/CatalogText.swift → the repository's root.
        let root = (0..<4).reduce(URL(fileURLWithPath: #filePath)) { url, _ in url.deletingLastPathComponent() }
        let data = try Data(contentsOf: root.appendingPathComponent("Shared/Localizable.xcstrings"))
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any], let entries = object["strings"] as? [String: Any] else {
            throw CocoaError(.fileReadCorruptFile)
        }
        strings = entries.mapValues { entry in
            let localizations = (entry as? [String: Any])?["localizations"] as? [String: Any] ?? [:]
            return localizations.compactMapValues { localization in
                let unit = (localization as? [String: Any])?["stringUnit"] as? [String: Any]
                return unit?["value"] as? String
            }
        }
    }

    /// The value of a key without plural forms; nil: the catalogue has no such key in that language.
    func value(_ key: String, _ language: Language) -> String? {
        strings[key]?[language.rawValue]
    }

    /// The line's words; a key the catalogue lacks comes back as itself, in brackets.
    func words(_ line: CatalogLine, _ language: Language) -> String {
        guard let pattern = value(line.key, language) else { return "[\(line.key)]" }
        return CatalogLine.filled(pattern, with: line.values) { filling in
            switch filling {
            case .time(let date): Self.clock(date, language)
            case .count(let count): count >= 1_000 ? "\(count / 1_000),\(Self.digits(count % 1_000, 3))" : "\(count)"
            case .minutes(let minutes): Self.digits(minutes, 2)
            case .line(let inner): words(inner, language)
            }
        }
    }

    /// "2:45 PM" in English, "14:45" in Chinese; UTC.
    static func clock(_ date: Date, _ language: Language) -> String {
        let minute = Int(date.timeIntervalSince1970 / 60) % 1_440
        let (hour, rest) = (minute / 60, digits(minute % 60, 2))
        if language == .chinese { return "\(hour):\(rest)" }
        return "\((hour + 11) % 12 + 1):\(rest) \(hour < 12 ? "AM" : "PM")"
    }

    private static func digits(_ number: Int, _ width: Int) -> String {
        let plain = String(number)
        return String(repeating: "0", count: max(0, width - plain.count)) + plain
    }
}
