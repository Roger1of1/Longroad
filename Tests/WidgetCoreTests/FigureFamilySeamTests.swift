import AppCore
import Foundation
import SceneRendering
import Storage
import Testing
import VitalsCore
@testable import WidgetCore

/// The figure family seam (the daily age's phase 2): one stored setting in the app's preferences, read by the widget from the same
/// JSON, with one default across AppCore, WidgetCore and SceneRendering (the reference figure's family).
@Suite("The figure family seam")
struct FigureFamilySeamTests {

    @Test("The widget reads the app's family from the same JSON; the default is the reference family everywhere")
    func figureFamilySeam() throws {
        let suite = "FigureFamilySeam-" + UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(FigureFamilyPreference.family(in: defaults) == FigureFamilyPreference.defaultFamily)
        #expect(FigureFamilyPreference.defaultFamily == AppCoreConstants.Settings.defaultFigureFamily)
        #expect(FigureFamilyPreference.defaultFamily == SceneFigureBody.defaultFamily)
        let shared = SharedDefaults(defaults)
        AppPreferences().save(to: shared)
        #expect(FigureFamilyPreference.family(in: defaults) == "first")
        var chosen = AppPreferences()
        chosen.figureFamily = "woman"
        chosen.save(to: shared)
        #expect(FigureFamilyPreference.family(in: defaults) == "woman")
        #expect(WidgetCoreConstants.Defaults.appPreferencesKey == AppCoreConstants.Settings.preferencesDefaultsKey)
    }
}
