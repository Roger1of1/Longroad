import Foundation
import VitalsCore

extension ReportCopy {
    // MARK: - 导出（Task 24）：方法说明、片段、受众

    /// 免责句的键。它是全部文案里**唯一**含「医疗 / medical」字样的一句（wellness 禁用表的唯一例外，规格 10.6；与方法页的免责句逐字相同，
    /// AppCore 的测试对拍）。
    public static let exportDisclaimerKey = "export.disclaimer"

    public static let exportDisclaimer = LocalizedCopy(
        en: "For general wellness only. Not a medical device. Talk with your doctor about medical decisions.",
        zhHans: "仅供健康参考，非医疗器械；医疗决定请咨询医生。"
    )

    /// 方法说明（`WellnessExport.methodNotes` 的键 → 句子）。`{lower}`、`{upper}`、`{weeks}`、`{level}` 由 `ReportRenderer.exportNote` 填。
    public static let exportNotes: [(key: String, copy: LocalizedCopy)] = [
        (exportDisclaimerKey, exportDisclaimer),
        ("export.note.summaries", LocalizedCopy(
            en: "Each measure is summarized by month as the middle value and the middle half of your days ({lower}th to {upper}th percentile)",
            zhHans: "每项指标按月给出中间值与中间一半的日子的范围（第 {lower} 到第 {upper} 百分位）"
        )),
        ("export.note.noFilling", LocalizedCopy(
            en: "Days without a reading are left blank. Nothing is filled in or adjusted",
            zhHans: "没有读数的日子留空，不填补、不校正"
        )),
        ("export.note.devices", LocalizedCopy(
            en: "Each value is labeled with the device it came from, and readings from different devices aren't compared",
            zhHans: "每个数都标明来自哪台设备，不同设备的读数不放在一起比"
        )),
        ("export.note.hrvScale", LocalizedCopy(
            en: "Overnight heart rate variability is listed in milliseconds. Its changes are worked out on a log scale and given as a percent",
            zhHans: "夜间心率变异性以毫秒列出；它的变化在对数刻度上算，以百分比给出"
        )),
        ("export.note.trends", LocalizedCopy(
            en: "Trends are {weeks}-week changes with a {level}% interval, listed only when they pass a meaningful size",
            zhHans: "趋势是 {weeks} 周的变化与 {level}% 区间，只列出超过有意义幅度的"
        )),
        ("export.note.cardioDirectionOnly", LocalizedCopy(
            en: "Cardio fitness estimated by the watch is read for its direction only",
            zhHans: "手表估计的最大摄氧量只看方向"
        )),
        ("export.note.bodyAgeExcluded", LocalizedCopy(en: "Body age isn't included", zhHans: "不含身体年龄")),
        ("export.note.cyclePaused", LocalizedCopy(
            en: "Cycle modeling was paused for part of this period",
            zhHans: "这段时间里周期建模暂停过"
        )),
    ]

    /// 一类片段的句子（`{count}` 次数，`{days}` 天数）。
    public static func exportEpisode(_ kind: EpisodeKind) -> LocalizedCopy {
        switch kind {
        case .loadAlert: LocalizedCopy(en: "Strain signal notifications: {count}, on {days} days", zhHans: "负荷信号提醒：{count} 次，共 {days} 天")
        case .feelingUnwell: LocalizedCopy(
            en: "Marked as feeling unwell: {count} times, {days} days in all", zhHans: "标了身体不适：{count} 次，共 {days} 天"
        )
        case .travel: LocalizedCopy(en: "Travel across time zones: {count} trips, {days} nights", zhHans: "跨时区出行：{count} 次，共 {days} 晚")
        case .altitude: LocalizedCopy(en: "Time at high altitude: {count} trips, {days} nights", zhHans: "在高海拔：{count} 次，共 {days} 晚")
        }
    }

    /// 受众的标题。
    public static func exportAudience(_ audience: ExportAudience) -> LocalizedCopy {
        switch audience {
        // Decision 12, F16 (1 November 2026): a summary "for your doctor" read like monitoring for a clinician. Latent: no screen
        // builds the export yet. Until then "Wellness summary to share with your doctor" / 「给医生看的健康摘要」.
        case .doctor: LocalizedCopy(en: "Wellness summary to share", zhHans: "可分享的健康摘要")
        case .coach: LocalizedCopy(en: "Wellness summary to share with your coach", zhHans: "给教练看的健康摘要")
        case .personal: LocalizedCopy(en: "Your wellness summary", zhHans: "你的健康摘要")
        }
    }

    /// Task 24 加进目录的导出条目。
    public static let exportCatalog: [CopyEntry] = exportNotes.map { CopyEntry($0.key, $0.copy) }
        + EpisodeKind.allCases.map { CopyEntry("export.episode." + $0.rawValue, exportEpisode($0)) }
        + ExportAudience.allCases.map { CopyEntry("export.audience." + $0.rawValue, exportAudience($0)) }
}
