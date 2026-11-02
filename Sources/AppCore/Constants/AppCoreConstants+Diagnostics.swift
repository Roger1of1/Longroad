import Foundation

extension AppCoreConstants {
    /// 设备端诊断包（阶段 5 C 线，裁定 R-P5-C2）：MetricKit 载荷的保留、运维计数的键、报告的篇幅。全部裁定值，规格未给。
    public enum Diagnostics {
        /// App Group 容器下放 MetricKit 载荷的目录（目录级排除 iCloud 备份，不进加密导出）。
        public static let directoryName = "Diagnostics"
        /// The Data Protection class of that directory (research PR-1, 1 November 2026): class C, as the store
        /// (`VitalsStoreLocation.storeProtection`), set explicitly. Not class A: MetricKit hands its payloads over whenever the
        /// app runs, a background launch with the phone locked included (a HealthKit delivery, BGAppRefresh), and a class A file
        /// cannot be created then, so that payload would be lost (MetricKit does not deliver it again). The payloads hold no
        /// health data, and the report the person shares is text built in the foreground, not a file.
        public static let archiveProtection: FileProtectionType = .completeUntilFirstUserAuthentication
        /// 至多保留这么多个载荷（MetricKit 一天至多各一个指标、诊断载荷，30 个约两周多）。
        public static let maximumPayloads = 30
        /// 载荷最久保留这么多天（与上一条两者取严）。
        public static let maximumAgeDays = 60
        /// 单个载荷的大小上限（字节）：崩溃诊断带调用栈，正常几十 KB；超过的不存（坏数据或异常大，不让它占满磁盘）。
        public static let maximumPayloadBytes = 4 * 1_024 * 1_024
        /// 报告里列出最近几个 MetricKit 载荷的摘要。
        public static let reportedPayloads = 5
        /// App Group UserDefaults 里后台刷新计数的键（`BackgroundRefreshStats`）。不进加密备份。
        public static let backgroundRefreshStatsKey = "diagnostics.backgroundRefresh"
        /// Ruled value (research BG-1, 1 November 2026): `BackgroundRefreshStats` keeps the latest this many runs (about seven
        /// weeks at one grant a day; a run is a few hundred bytes of JSON).
        public static let backgroundRunsKept = 50
        /// The report lists the latest this many of the kept runs one by one (two weeks at one a day); its summary covers all.
        public static let reportedBackgroundRuns = 14
        /// App Group UserDefaults key of the HealthKit observer deliveries per type and day (`ObserverDeliveryCounts`, BG-1).
        /// Device-local diagnostics, not in the encrypted backup.
        public static let observerDeliveriesKey = "diagnostics.observerDeliveries"
        /// `ObserverDeliveryCounts` keeps the local days of the latest two weeks, today included.
        public static let observerDeliveryDays = 14
        /// The report counts the notifications sent in the latest this many local months that have any (`NotificationMonthCounts`,
        /// research PR-3): a year, the span of the replay's per-person-year alert budget.
        public static let notificationMonths = 12
        /// 事件种类、降级 key 这类「代码里的标识」在报告里的最大长度；超过或不像标识的归到「其它」。
        public static let identifierLength = 64
    }
}
