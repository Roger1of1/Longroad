import FigureRig
import Foundation
import Synchronization
import VitalsCore

/// The figure's daily age to a painted body (the daily age's phase 2, 11 November 2026; design note
/// `docs/plans/2026-11-10-figure-daily-age-design.md` §10, "the seam for the resolver lane").
///
/// **The one mapping.** The day's level (`VitalsCore.FigureAgeLevel`, from `SceneParameters.figureAge`) asks the catalog for the
/// same age (`FigureAge(level:)`: child → `.child`, middle → `.middle`, old → `.old`), and the person's figure family picks the
/// look (`AppPreferences.figureFamily`, default `defaultFamily`). The catalog answers with the family's painting at that age, its
/// nearest painted age, or the reference (`FigureBodyCatalog.resolve(family:age:)`). So with only the reference painted every level
/// draws the reference (the child of Roger's words: the registry's `young`, the nearest age to `.child`); a body painted later (an
/// older man, a middle-aged man) is drawn on its days with no change here. The resolver reads nothing else: no score, real age or
/// body age.
extension FigureAge {

    /// The catalog's age for a day's level.
    public init(level: FigureAgeLevel) {
        switch level {
        case .child: self = .child
        case .middle: self = .middle
        case .old: self = .old
        }
    }
}

extension SceneFigureBody {

    /// The figure family drawn when the person has chosen none: the illustrator's first figure (`FigureBodyCatalog.referenceFamily`;
    /// AppCore's `AppCoreConstants.Settings.defaultFigureFamily` and WidgetCore's `FigureFamilyPreference.defaultFamily` agree,
    /// `FigureFamilySeamTests`).
    public static let defaultFamily = FigureBodyCatalog.referenceFamily

    /// The body for a family and a day's level, or nil for the reference (also for no level): what Home's picture and the widgets
    /// set in the environment (`sceneFigureBody`). `bundle`: where a body that does not ship is looked for (the app's DEBUG build
    /// passes its own bundle with a catalog that includes the TEST-ONLY bodies); nil, shipped bodies only.
    public static func resolved(
        family: String, level: FigureAgeLevel?, catalog: FigureBodyCatalog = .bundled, bundle: Bundle? = nil
    ) -> SceneFigureBody? {
        guard let level else { return nil }
        let entry = catalog.resolve(family: family, age: FigureAge(level: level))
        guard entry.id != FigureBodyCatalog.referenceEntry.id else { return nil }
        return loaded(entry.id, bundle: bundle)
    }

    /// A body loaded once and kept (its table read and measured once; the same instance every time, so its pose source and images,
    /// keyed by the body's identity, live on from frame to frame): one that ships, else one in `bundle`; nil when neither has it
    /// whole, which is remembered too.
    static func loaded(_ id: String, bundle: Bundle?) -> SceneFigureBody? {
        let key = (bundle?.bundleURL.path ?? "") + "\u{1F}" + id
        return loadedBodies.withLock { made in
            if let known = made[key] { return known }
            let body: SceneFigureBody? = bundled(id) ?? bundle.flatMap { named(id, bundle: $0) }
            made[key] = .some(body)
            return body
        }
    }

    private static let loadedBodies = Mutex<[String: SceneFigureBody?]>([:])

    /// The same, with the body tables found in `bundle` added to the shipped catalog (the app's DEBUG build passes its own bundle,
    /// whose `App/Debug/FigureBodies` hold the TEST-ONLY elder and child; a shipped body at the same age comes first), to prove the path from a level to a painted body before
    /// more ages are painted. The catalog is made once per bundle.
    public static func resolved(family: String, level: FigureAgeLevel?, includingBodiesIn bundle: Bundle) -> SceneFigureBody? {
        resolved(family: family, level: level, catalog: catalog(includingBodiesIn: bundle), bundle: bundle)
    }

    /// The shipped catalog and the bodies whose tables (`figure-body-<id>.json`) are in `bundle`, each with an age the catalog knows.
    static func catalog(includingBodiesIn bundle: Bundle) -> FigureBodyCatalog {
        addedCatalogs.withLock { made in
            if let known = made[bundle.bundleURL] { return known }
            let prefix = FigureBody.resourceName("")
            let urls: [URL] = bundle.paths(forResourcesOfType: "json", inDirectory: nil)
                .map { URL(fileURLWithPath: $0) }
                .filter { $0.lastPathComponent.hasPrefix(prefix) }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            let added: [FigureBodyCatalog.Entry] = urls.compactMap { url in
                guard let body = try? FigureBody.load(contentsOf: url), let age = body.age.flatMap(FigureAge.init(rawValue:)) else {
                    return nil
                }
                return FigureBodyCatalog.Entry(id: body.id, family: body.family, age: age)
            }
            let catalog = FigureBodyCatalog(Array(FigureBodyCatalog.bundled.entries.dropFirst()) + added)
            made[bundle.bundleURL] = catalog
            return catalog
        }
    }

    private static let addedCatalogs = Mutex<[URL: FigureBodyCatalog]>([:])
}
