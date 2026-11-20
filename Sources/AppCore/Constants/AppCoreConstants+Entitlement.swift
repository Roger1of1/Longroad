import Foundation
import Insights
import VitalsCore

extension AppCoreConstants {

    // MARK: - 阶段 5：购买的权益（`EntitlementPolicy`、`EntitlementService`）

    /// The App Store purchase (阶段 5 B 线计划第 1 节、裁定 R-P5-B1…B8; three tiers since 20 November 2026: the yearly and monthly
    /// subscriptions and the lifetime purchase, `EntitlementProduct`). No price and no trial length is written here: both come from
    /// the App Store.
    public enum Entitlement {
        /// How long before the end of a period an auto-renewable subscription must be cancelled so it does not renew: Apple's rule
        /// ("automatically renews unless auto-renew is turned off at least 24 hours before the end of the current period"), stated
        /// in the paywall's terms (`paywall.terms.*`, through a placeholder).
        public static let cancelNoticeHours: Int = 24
        /// The lifetime purchase shows its early-bird label while its price is below this many yearly prices. The regular lifetime
        /// price is 2.5 yearly prices ($99.99 against $39.99) and the early-bird one 1.5 ($59.99), and Apple keeps those ratios on
        /// every storefront when it converts prices, so the midpoint tells the two apart in any currency without a price in the
        /// code (pricing baseline, 20 November 2026).
        public static let earlyBirdBelowYearlyMultiple: Decimal = 2
        /// App Group 里给组件与冷启动用的访问缓存（`EntitlementAccessCache`；R-P5-B6、B8）。组件侧在 WidgetCore 里按同一个键读
        ///（`EntitlementAccess.defaultsKey`，WidgetCoreTests 核对两边相等）。不进加密备份。
        public static let accessDefaultsKey = "entitlement.access"
        /// 本机见过的最晚时刻（`timeIntervalSince1970` 的 Double；回拨时钟的下限，R-P5-B2）。只在本机有意义，不进备份。
        public static let highWaterMarkDefaultsKey = "entitlement.highWaterMark"
        /// 这一段锁定从何时起（`timeIntervalSince1970`；R-P5-B7 判断要不要重开回填）。放行时清掉。
        public static let lockedSinceDefaultsKey = "entitlement.lockedSince"
        /// 锁定至少这么久，放行时才重开首次回填（R-P5-B7）。
        // 裁定值，规格未给：短于一天的锁定（试用到点后几分钟就买了）与「某天没解锁手机」是同一情形，日常路径与追赶补得齐；
        // 一天以上的缺口里，追赶只补 14 天内、每天至多 6 次的 recovery，补不齐——重开回填（至多 20 个请求 + 一次全量重放）。
        public static let rearmAfterLock: TimeInterval = 86_400
        /// 首次载入权益时最多等 StoreKit 多久（秒）；到时按缓存（没有缓存按锁定）判定，之后的刷新接着把真相补上。
        // 裁定值，规格未给：`Transaction.all` 读的是本机缓存，正常几十毫秒；5 s 盖住冷启动时 StoreKit 守护进程起来的时间，
        // 又不让 BG 的 30 秒窗口大半耗在这里。
        public static let firstLoadTimeout: TimeInterval = 5
    }

    // MARK: - 阶段 5：数据权利（`DataErasureService`）

    public enum DataRights {
        /// app 私有 `UserDefaults.standard` 里的墓碑键（`ErasureTombstone`；R-P5-B12）。不在 App Group：删除全部数据要清掉整个
        /// App Group 域，墓碑必须留到最后一步之后。
        public static let tombstoneDefaultsKey = "dataRights.pendingErasure"
        /// App Group 里的安装标记（R-P5-B13）：没有它且引导没走完 = 这是一次全新安装，先删 Keychain 里上一次安装留下的 WHOOP 凭据。
        public static let installMarkerDefaultsKey = "install.marker"
        /// 撤销 WHOOP 授权（`DELETE /v2/user/access`）最多等多久（秒）。
        // 裁定值，规格未给：撤销是尽力而为，失败只记日志；断开是用户在设置页点的，不能让一个挂住的请求把删除拖住。
        public static let revokeTimeout: TimeInterval = 10
        /// `deleteWhoopData` 保留的事件种类（R-P5-B10）：实验生命周期的记录与 App Group 里保留的已定案因子配套；本人记下的感觉打卡与
        /// 「身体不适」标签（2026-10-08 接上入口）不是 WHOOP 的数据、也重算不出来，同样保留。
        public static var retainedEventKindsOnWhoopPurge: Set<String> {
            [ExperimentData.lifecycleEventKind, FeelCheckIn.eventKind, UserStateTagChange.eventKind]
        }
        /// `deleteWhoopData` 删掉的 App Group 键（R-P5-B10）：都由 WHOOP 数据或其派生算出、以后会重算的缓存与状态。
        public static var whoopDerivedDefaultsKeys: [String] {
            [
                ForecastCalibration.defaultsKey,
                Action.calibrationDefaultsKey,
                Action.weeklyCacheDefaultsKey,
                Notification.weeklyPendingDefaultsKey,
                Notification.readinessDefaultsKey,
                Intraday.baselineCacheKey,
            ]
        }
        /// 加密导出写在临时目录里的文件名前后缀（`AppEnvironment.exportEncryptedBackup`）；删除全部数据时一并删掉。
        /// 改名 Longroad 时前后缀随之换（裁定 R-P6-33）。导入不看后缀（文件选择器收 `.data`），改名前导出的备份照样能导入。
        public static let exportFilePrefix = "Longroad-"
        public static let exportFileExtension = "lrbackup"
        /// Research BG-2 (1 November 2026): the start of every data job's continued-processing identifier. `App/Info.plist`
        /// permits it as the wildcard `com.longroad.app.datajob.*` (`BGTaskSchedulerPermittedIdentifiers`, beside
        /// `Background.taskIdentifier`); each run submits `<prefix><job>-<UUID>` (`DataJob.continuedProcessingIdentifier`).
        public static let continuedProcessingIdentifierPrefix = "com.longroad.app.datajob."
        /// How an export file (the encrypted backup and the wellness export, `AppEnvironment.writeExportFile`) is written:
        /// atomically, with Data Protection class A (complete protection; research PR-1, 1 November 2026). An export is written
        /// when the person asks for it and only handed to the share sheet; nothing reads it in the background, so the class costs
        /// nothing, and the copy left in the temporary directory is unreadable about 10 seconds after the phone locks. Since BG-2
        /// (1 November 2026) the export can finish after the person leaves the app (`DataJobRun`); a file written more than about
        /// 10 seconds after the phone locked fails under class A, and the export reports it as any failed export ("no file was
        /// saved"; field check 77). Never for the store, the App Group defaults or the diagnostics archive, which background work
        /// reads or writes while the phone is locked (`VitalsStoreLocation.storeProtection`, `Diagnostics.archiveProtection`).
        public static let exportWritingOptions: Data.WritingOptions = [.atomic, .completeFileProtection]
    }
}
