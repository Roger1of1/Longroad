import Foundation

/// The person's figure family in the widget process (the daily age's phase 2, 11 November 2026): the `figureFamily` key of the
/// main app's `AppCore.AppPreferences` JSON in the App Group (`WidgetCoreConstants.Defaults.appPreferencesKey`), which the widget
/// reads as `AgeLinePreference` reads its two keys (the widget does not link AppCore). Nothing stored, unreadable or empty reads
/// the default, the illustrator's first figure (`defaultFamily`; `FigureFamilySeamTests` checks it against AppCore's and
/// SceneRendering's). The widgets resolve the day's body from it and the snapshot's age (`SceneFigureBody.resolved(family:level:)`).
public enum FigureFamilyPreference {

    /// The family drawn when none is chosen.
    public static let defaultFamily = "first"

    private struct Stored: Decodable {
        let figureFamily: String?

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            figureFamily = try? container.decodeIfPresent(String.self, forKey: .figureFamily)
        }

        enum CodingKeys: String, CodingKey {
            case figureFamily
        }
    }

    public static func family(in defaults: UserDefaults) -> String {
        guard let data = defaults.data(forKey: WidgetCoreConstants.Defaults.appPreferencesKey),
              let stored = try? JSONDecoder().decode(Stored.self, from: data),
              let family = stored.figureFamily, !family.isEmpty
        else {
            return defaultFamily
        }
        return family
    }
}
