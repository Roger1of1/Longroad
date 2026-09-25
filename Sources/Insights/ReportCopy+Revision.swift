import Foundation
import VitalsCore

extension ReportCopy {
    // MARK: - 修订（Task 19，裁定 R-P7-3：已显示的当日判定固定，修正与升版只追加修订、在详情里说清）

    public static let revisionWhoopRescored = LocalizedCopy(
        en: "WHOOP updated last night's score after you saw today's reading. The reading you saw stays, and the update is noted here",
        zhHans: "你看到今天的判断之后，WHOOP 更新了昨晚的评分。你看到的判断不变，更新记在这里"
    )
    public static let revisionInputsLate = LocalizedCopy(
        en: "More data arrived after you saw today's reading. The reading you saw stays, and the update is noted here",
        zhHans: "你看到今天的判断之后又到了更多数据。你看到的判断不变，更新记在这里"
    )
    public static let revisionUserTagged = LocalizedCopy(
        en: "You added a tag after you saw today's reading. The reading you saw stays, and the update is noted here",
        zhHans: "你看到今天的判断之后加了标签。你看到的判断不变，更新记在这里"
    )
    public static let revisionEngineUpgraded = LocalizedCopy(
        en: "Recalculated with an updated model. The reading shown that day stays as it was",
        zhHans: "已按更新后的模型重算。当天显示的判断保持原样"
    )
    /// 升版重算、那天的档从没上过屏（`ReportRevision.shownTier == nil`）。
    public static let revisionRecalculated = LocalizedCopy(
        en: "Recalculated with an updated model",
        zhHans: "已按更新后的模型重算"
    )

    /// 一条修订的句子。
    public static func revision(_ revision: ReportRevision) -> LocalizedCopy {
        guard revision.shownTier != nil else { return revisionRecalculated }
        switch revision.reason {
        case .whoopRescored: return revisionWhoopRescored
        case .inputsLate: return revisionInputsLate
        case .userTagged: return revisionUserTagged
        case .engineUpgraded: return revisionEngineUpgraded
        }
    }

    /// Task 19 加进目录的条目。
    public static let revisionCatalog: [CopyEntry] = RevisionReason.allCases.map { reason in
        CopyEntry(
            "report.revision." + reason.rawValue,
            revision(ReportRevision(shownTier: .steady, recomputedTier: nil, reason: reason, at: Date(timeIntervalSince1970: 0)))
        )
    } + [CopyEntry("report.revision.recalculated", revisionRecalculated)]
}
