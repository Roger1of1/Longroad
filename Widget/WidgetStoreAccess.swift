import Foundation
import os
import SceneEngine
import SceneRendering
import Storage
import VitalsCore
import WidgetCore

/// widget 进程读库的生产装配（规格 11.6）：App Group 容器 → 存储 URL（只拼路径，不建目录）→ schema 标记比对 →
/// `VitalsSchema.readOnlyContainer` → `ReadOnlyVitalsStore`。编排与全部分支在 `WidgetCore.SceneWidgetLoader`（有测试），这里只接线。
enum WidgetStoreAccess {
    private static let logger = Logger(subsystem: "com.longroad.app.widget", category: "store")

    /// The App Store purchase is part of this build: false under `LONGROAD_FREE` (the Beta and Internal configurations, as the app's
    /// `BuildVariant.purchasesAvailable`). Compile-time, so the purchase-free widget is unlocked without relying on a cache write the
    /// purchase-free app does not make (`EntitlementAccess.current`). The app's DEBUG `-DVFreeBuild` does not reach this process.
    private static let purchasesAvailable: Bool = {
        #if LONGROAD_FREE
        return false
        #else
        return true
        #endif
    }()

    static func loader() -> SceneWidgetLoader {
        SceneWidgetLoader(
            gate: {
                guard let storeURL = storeURL() else { return .missing }
                return SceneWidgetStoreGate.evaluate(storeDirectory: storeURL.deletingLastPathComponent())
            },
            open: {
                guard let storeURL = storeURL() else { throw VitalsSchemaError.needsMigrationByApp }
                return ReadOnlyVitalsStore(container: try VitalsSchema.readOnlyContainer(at: storeURL))
            },
            ageLineFlag: {
                UserDefaults(suiteName: VitalsSchema.appGroupIdentifier).flatMap(AgeLineFlag.until(in:))
            },
            hidesAgeLine: {
                UserDefaults(suiteName: VitalsSchema.appGroupIdentifier).map(AgeLinePreference.hidesAgeLine(in:)) ?? false
            },
            access: {
                EntitlementAccess.current(purchasesAvailable: purchasesAvailable) {
                    UserDefaults(suiteName: VitalsSchema.appGroupIdentifier).flatMap(EntitlementAccess.load(from:))
                }
            },
            freshPictureSince: { cycleID, now in
                guard let defaults = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier) else { return nil }
                return FreshPictureMark.since(cycleID: cycleID, now: now, in: defaults)
            },
            now: { Date() },
            calendar: .current
        )
    }

    /// The body the widget's figure draws for `parameters` at `date` (the figure's daily age, phase 2, 11 November 2026): the day's
    /// age from the snapshot (`SceneParameters.figureAge`) in the person's figure family (`FigureFamilyPreference`, the main app's
    /// preferences in the App Group), resolved as Home resolves it (`SceneFigureBody.resolved(family:level:)`); nil, the reference.
    /// A sketched figure keeps the reference. Every family draws it, the Lock Screen's included (the same figure layer in one ink).
    /// In the Internal build (`LONGROAD_MOTION_TEST`) a preview chosen in the app's Settings for today stands in
    /// (`FigureAgeOverride`, App Group key `LongroadFigureAgePreview`, the app's `FigureAgePreviewSetting.key`). The Beta had it until 25
    /// December 2026 (D-UI-25), as its Settings row, and reads no value an earlier Beta left; the public Release build never compiled any
    /// of it (`tools/check-release-harness.sh`).
    static func figureBody(for parameters: SceneParameters, at date: Date) -> SceneFigureBody? {
        let defaults: UserDefaults? = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier)
        return figureBody(level: figureAge(for: parameters, at: date, defaults: defaults), defaults: defaults)
    }

    /// The body drawn at `level` in the person's figure family (`FigureFamilyPreference`, the main app's preferences in the App
    /// Group), resolved as Home resolves it (`SceneFigureBody.resolved(family:level:)`); nil, the reference. The drawn-figure
    /// widget lays the pool of shadow under its clip from the body at the clip's age (7 December 2026, `DrawnFigureLightScene`).
    static func figureBody(
        level: FigureAgeLevel?, defaults: UserDefaults? = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier)
    ) -> SceneFigureBody? {
        let family: String = defaults.map(FigureFamilyPreference.family(in:)) ?? FigureFamilyPreference.defaultFamily
        return SceneFigureBody.resolved(family: family, level: level)
    }

    /// The age the widget's figure is drawn at for `parameters` at `date`: the day's age from the snapshot
    /// (`SceneParameters.figureAge`), nil for a sketched figure (the reference), and in the Internal build the preview
    /// chosen in the app's Settings for today where there is one (`figureBody(for:at:)` above). The drawn-figure widget reads it
    /// to choose its age clip (28 November 2026, WidgetCore's `DrawnFigureAges`), so its clip and the rig's body agree.
    static func figureAge(
        for parameters: SceneParameters, at date: Date,
        defaults: UserDefaults? = UserDefaults(suiteName: VitalsSchema.appGroupIdentifier)
    ) -> FigureAgeLevel? {
        let sketched: Bool = parameters.sketch.contains(.figureSketch)
        let recorded: FigureAgeLevel? = sketched ? nil : parameters.figureAge
        #if LONGROAD_FREE && LONGROAD_MOTION_TEST
        let preview: FigureAgeOverride? = FigureAgeOverride.decoded(defaults?.data(forKey: "LongroadFigureAgePreview"))
        let level: FigureAgeLevel? = FigureAgeOverride.drawn(
            recorded: recorded, override: preview, sketched: sketched, at: date, calendar: .current
        )
        #else
        let level: FigureAgeLevel? = recorded
        #endif
        return level
    }

    /// App Group 里的存储文件；容器拿不到（entitlement 缺失）为 nil——按「app 从没开过库」给占位，不退回别的路径。
    private static func storeURL() -> URL? {
        do {
            let container = try VitalsStoreLocation.appGroupContainerURL(identifier: VitalsSchema.appGroupIdentifier)
            return VitalsStoreLocation.storeURL(inContainer: container)
        } catch {
            logger.error("App Group 容器拿不到：\(String(describing: error), privacy: .public)")
            return nil
        }
    }
}
