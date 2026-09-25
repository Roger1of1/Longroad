import Foundation
import VitalsCore

extension ReportCopy {
    // MARK: - 感觉打卡（Task 22，裁定 R-P7-40：一键「你感觉怎样」、尊重你的感觉、分歧照实说、不据此改阈值）

    public static let feelPrompt = LocalizedCopy(en: "How do you feel right now?", zhHans: "现在感觉怎样？")
    public static let feelEnergyPrompt = LocalizedCopy(en: "And your energy?", zhHans: "精力呢？")

    public static let feelAgrees = LocalizedCopy(
        en: "How you felt this morning matches today's reading",
        zhHans: "你今早的感觉和今天的判断对得上"
    )
    public static let feelBetterThanData = LocalizedCopy(
        en: "You feel better than today's reading. Your own sense counts too",
        zhHans: "你觉得比今天的判断好。你自己的感觉同样算数"
    )
    public static let feelWorseThanData = LocalizedCopy(
        en: "You feel worse than today's reading. Go with how you feel",
        zhHans: "你觉得比今天的判断差。按你的感觉来"
    )
    public static let feelNoData = LocalizedCopy(
        en: "No reading this morning to compare with how you feel",
        zhHans: "今早没有判断可以和你的感觉对照"
    )
    /// 滚动一致率。`{agreed}` 对得上的早上数，`{total}` 可比的早上数。
    public static let feelAgreementStats = LocalizedCopy(
        en: "On {agreed} of your last {total} mornings, how you felt matched the reading",
        zhHans: "最近 {total} 个早上里，有 {agreed} 个你的感觉和判断对得上"
    )

    /// 一致性四态的句子。
    public static func feelAgreement(_ agreement: FeelAgreement) -> LocalizedCopy {
        switch agreement {
        case .agrees: feelAgrees
        case .feelsBetterThanData: feelBetterThanData
        case .feelsWorseThanData: feelWorseThanData
        case .noData: feelNoData
        }
    }

    /// Task 22 加进目录的条目。
    public static let feelCatalog: [CopyEntry] = FeelAgreement.allCases.map { CopyEntry("feel.agreement." + $0.rawValue, feelAgreement($0)) }
        + [
            CopyEntry("feel.prompt", feelPrompt),
            CopyEntry("feel.energyPrompt", feelEnergyPrompt),
            CopyEntry("feel.agreementStats", feelAgreementStats),
        ]
}
