import Foundation
import VitalsCore

/// 数据产品的双语目录（计划 Task 3「文案目录」）：英文为主、简体中文第二（`LocalizedCopy`，两种语言必须同时给）。键前缀 `report.`、`readiness.`、
/// `offsignal.`、`contributor.`、`digest.`、`series.`、`association.`、`export.`、`feel.`；这里放通用句（haze 原因、置信三档、「数据不够」
/// 「变化不够判断」「没有明显原因」、基线暂定、身体不适与常见的日常原因），各主题的句子在 `ReportCopy+*.swift`。
///
/// 规则（`ReportCopyTests` 逐条钉住）：每句过 wellness / tone / statistics 三张禁用表（两种语言）；中英占位符集合相同；去掉占位符后无数字
///（句子里的数字只来自占位符）；「不适」一律 feeling unwell / 身体不适，「良性原因」一律 common everyday reasons / 常见的日常原因，不点病名、不下判断。
public enum ReportCopy {

    // MARK: - haze 原因

    // 阶段 7 车道 I T35：不点名设备（WHOOP 与只戴 Apple Watch 共用一套句子）。
    public static let hazeAwaitingScore = LocalizedCopy(
        en: "Last night's data hasn't come in yet, so today's reading is on hold",
        zhHans: "昨晚的数据还没到，今天的判断先等一等"
    )
    public static let hazeUnscorable = LocalizedCopy(
        en: "Last night's data couldn't be scored, so there's no reading for today",
        zhHans: "昨晚的数据没法评分，今天没有判断"
    )
    public static let hazeNoSleepRecord = LocalizedCopy(en: "No sleep was recorded last night", zhHans: "昨晚没有睡眠记录")
    public static let hazeTravelNotAssessed = LocalizedCopy(
        en: "You're traveling across time zones, so today isn't assessed",
        zhHans: "你在跨时区出行，今天不做判断"
    )
    public static let hazeWeekWindowThin = LocalizedCopy(
        en: "Too few nights this week to place you in your range",
        zhHans: "这一周的夜晚太少，还放不进你的范围"
    )
    public static let hazeBandNotEstablished = LocalizedCopy(en: "Still learning your personal range", zhHans: "还在认识你的个人范围")
    public static let hazeWatchWearLow = LocalizedCopy(en: "Your watch wasn't worn long enough yesterday", zhHans: "昨天手表戴的时间不够")
    public static let hazeAppleDataUnavailable = LocalizedCopy(
        en: "Apple Health data isn't available right now",
        zhHans: "现在读不到健康 App 的数据"
    )
    /// True of an early body age and of none at all, for someone new and for someone whose last fitness reading is too old
    /// (AgeEngine 3.7.1).
    public static let hazeBodyAgeCalibrating = LocalizedCopy(en: "Body age is waiting for more readings", zhHans: "身体年龄还在等更多读数")
    public static let hazeStale = LocalizedCopy(
        en: "The latest data is more than a day and a half old",
        zhHans: "最新的数据已经超过一天半了"
    )

    /// 一个 haze 原因的句子。
    public static func haze(_ reason: HazeReason) -> LocalizedCopy {
        switch reason {
        case .awaitingScore: hazeAwaitingScore
        case .unscorable: hazeUnscorable
        case .noSleepRecord: hazeNoSleepRecord
        case .travelNotAssessed: hazeTravelNotAssessed
        case .weekWindowThin: hazeWeekWindowThin
        case .bandNotEstablished: hazeBandNotEstablished
        case .watchWearLow: hazeWatchWearLow
        case .appleDataUnavailable: hazeAppleDataUnavailable
        case .bodyAgeCalibrating: hazeBodyAgeCalibrating
        case .stale: hazeStale
        }
    }

    // MARK: - 置信

    public static let confidenceHigh = LocalizedCopy(en: "Solid data behind today's reading", zhHans: "今天的判断数据扎实")
    public static let confidenceMedium = LocalizedCopy(en: "Reasonable data behind today's reading", zhHans: "今天的判断数据尚可")
    public static let confidenceLow = LocalizedCopy(
        en: "Thin data behind today's reading, so it leans toward the middle",
        zhHans: "今天的判断数据偏少，所以往中间靠"
    )

    public static func confidence(_ level: ConfidenceLevel) -> LocalizedCopy {
        switch level {
        case .high: confidenceHigh
        case .medium: confidenceMedium
        case .low: confidenceLow
        }
    }

    // MARK: - 其余通用句

    public static let notEnoughData = LocalizedCopy(en: "Not enough data yet", zhHans: "数据还不够")
    public static let notEnoughChangeToCall = LocalizedCopy(en: "Not enough change to call", zhHans: "变化不够判断")
    public static let noClearDriver = LocalizedCopy(en: "No clear driver today", zhHans: "今天没有明显原因")
    /// 基线暂定（R-P7-4）。`{nights}` 已有的有效夜数，`{needed}` 需要的夜数。
    public static let baselineTentative = LocalizedCopy(
        en: "Still learning your range: {nights} of {needed} nights so far",
        zhHans: "还在认识你的范围：已有 {nights} 夜，需要 {needed} 夜"
    )
    public static let userMarkedUnwell = LocalizedCopy(en: "You marked that you're feeling unwell", zhHans: "你标了身体不适")
    public static let genericEverydayReasons = LocalizedCopy(
        en: "Common everyday reasons include a late night, a hard workout, alcohol, or a warm room",
        zhHans: "常见的日常原因有晚睡、高强度训练、饮酒或房间太热"
    )

    // MARK: - 目录

    /// 全部条目（目录测试逐条核对）。
    public static let catalog: [CopyEntry] = HazeReason.allCases.map { CopyEntry("report.haze." + $0.rawValue, haze($0)) }
        + [
            CopyEntry("report.confidence.low", confidenceLow),
            CopyEntry("report.confidence.medium", confidenceMedium),
            CopyEntry("report.confidence.high", confidenceHigh),
            CopyEntry("report.notEnoughData", notEnoughData),
            CopyEntry("series.notEnoughChangeToCall", notEnoughChangeToCall),
            CopyEntry("readiness.noClearDriver", noClearDriver),
            CopyEntry("readiness.baselineTentative", baselineTentative),
            CopyEntry("offsignal.userMarkedUnwell", userMarkedUnwell),
            CopyEntry("offsignal.genericEverydayReasons", genericEverydayReasons),
        ]

    /// 目录允许的键前缀（计划 Task 3）。
    public static let keyPrefixes = [
        "report.", "readiness.", "offsignal.", "contributor.", "digest.", "series.", "association.", "export.", "feel.",
    ]
}
