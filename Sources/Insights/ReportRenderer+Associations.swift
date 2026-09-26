import Foundation
import VitalsCore

extension ReportRenderer {

    /// 一条行为关联的句子（Task 25），按顺序：关联句（多少天、次夜的什么、平均高 / 低多少）、「关联，未证实」、每个常一起出现的行为一句、
    /// 自我实验提议（clear 才有）。纯函数；数字只经占位符（效应按展示单位取位数，睡眠时长说分钟）。
    public static func lines(for association: BehaviorAssociation, language: CopyLanguage) -> [String] {
        let copy = association.effect >= 0 ? ReportCopy.associationHigher : ReportCopy.associationLower
        var lines = [copy.text(language, [
            "days": String(association.daysWith),
            "behaviorDays": ReportCopy.behaviorDays(association.behavior).text(language),
            "outcome": ReportCopy.associationOutcome(association.outcome).text(language),
            "amount": amountText(abs(association.effect), unit: association.unit, language: language),
        ])]
        lines.append(ReportCopy.associationNotProven.text(language))
        for other in association.coOccursWith {
            lines.append(ReportCopy.associationCoOccurs.text(language, [
                "behavior": capitalizedFirst(ReportCopy.behaviorName(association.behavior).text(language), language: language),
                "other": ReportCopy.behaviorName(other).text(language),
            ]))
        }
        if let proposal = association.proposal {
            lines.append(ReportCopy.associationProposal.text(language, [
                "blocks": String(proposal.schedule.count),
                "length": String(proposal.blockLengthDays),
                "total": String(proposal.schedule.count * proposal.blockLengthDays),
            ]))
        }
        return lines
    }

    /// 英文句首大写（行为的说法放在句首时）。
    static func capitalizedFirst(_ text: String, language: CopyLanguage) -> String {
        guard language == .en, let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }
}
