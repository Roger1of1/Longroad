import Foundation
import os
import Storage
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
