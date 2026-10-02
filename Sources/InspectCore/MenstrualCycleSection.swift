import Foundation
import Ingestion
import ModelEngine
import VitalsCore

/// 第 10 节「周期相位与门控」（阶段 7 计划第 2 节表、Task 12；实机第 27 项、校准清单第 56 条）。只列比例：真实行里各相位的夜占比（新规则
/// 与现行生产规则并列）、每个已完成周期「实际下次开始 − 预测下次」的分布、生殖区间读没读到。周期模型取快照里上次运行用的那份
///（生产每次从 HealthKit 读，Mac 上读不到）。锚点续跑的次数在 `engineReplay` 事件里（理由 `menstrualAnchorChanged`），本工具不读事件体。
enum MenstrualCycleSection {

    static let title = "10. 周期相位与门控"

    /// 一段行在一个模型下的相位计数。
    struct PhaseShares: Equatable {
        var nights = 0
        var follicular = 0
        var luteal = 0
        var unknown: [MenstrualPhase.UnknownReason: Int] = [:]
        var suppressed: [ReproductiveGate: Int] = [:]
        /// 现行生产规则（`MenstrualTuning.production`）下打 LUTEAL 的夜。
        var productionLuteal = 0
    }

    static func shares(rows: [FeatureRow], model: CycleModel) -> PhaseShares {
        var shares = PhaseShares()
        let production = MenstrualTuning.production.phaseRule
        for row in rows where !row.cycleID.rawValue.hasPrefix(FeatureRowBuilder.missingCycleIDPrefix) {
            shares.nights += 1
            let phase = model.phase(atNight: row)
            switch phase {
            case .follicular: shares.follicular += 1
            case .luteal: shares.luteal += 1
            case .unknown(let reason): shares.unknown[reason, default: 0] += 1
            case .suppressed(let gate): shares.suppressed[gate, default: 0] += 1
            }
            let productionLuteal = production == .anchoredCycle
                ? phase.isLuteal
                : model.legacyAnchor.isLuteal(at: CycleModel.nightDate(of: row))
            if productionLuteal { shares.productionLuteal += 1 }
        }
        return shares
    }

    /// 每个已完成周期「实际下次开始 − 预测下次」（天）：预测 = 那次开始的 as-of 周期长（`CycleModel` 的规则），开始当夜相位未知或门控的周期不算。
    static func overdueDays(model: CycleModel) -> [Int] {
        var result: [Int] = []
        for (start, next) in zip(model.periodStarts, model.periodStarts.dropFirst()) {
            let length = CycleModel.days(from: start, to: next)
            guard EngineParameters.Menstrual.loggedCycleLengthRange.contains(length) else { continue }
            // 开始当夜相位已知时，黄体窗第一夜的 daysToNext = 13 → 预测下次 = 该夜 + 13。
            var predicted: Int?
            for day in 0..<length {
                if case .luteal(let daysToNext) = model.phase(at: start.addingTimeInterval(Double(day) * 86_400)) {
                    predicted = day + daysToNext
                    break
                }
            }
            if let predicted { result.append(length - predicted) }
        }
        return result
    }

    static func render(_ analysis: InspectAnalysis) -> String {
        var lines = ["## \(title)", ""]
        guard let profile = analysis.profile, profile.sex == .female, profile.menstrualCycleLengthDays != nil,
              let model = analysis.cycleModel else {
            lines.append("不适用：档案不是有经期记录的女性，或库里的快照没有周期模型。")
            return lines.joined(separator: "\n")
        }
        let shares = shares(rows: analysis.rows, model: model)
        let total = Double(max(shares.nights, 1))
        func share(_ count: Int) -> String { InspectFormat.percent(Double(count) / total) }
        lines.append("- 现行生产的相位规则：\(MenstrualTuning.production.phaseRule.rawValue)；黄体期处理：\(MenstrualTuning.production.handling.rawValue)。")
        lines.append("- 生殖健康区间：\(model.reproductiveStatus.isAvailable ? "读到了（\(model.gates.count) 段）" : "没读到（还没请求过生殖健康读权限，宫内节育器规则对所有人）")。")
        lines.append("- 经期起点 \(model.periodStarts.count) 个，已登记周期 \(model.loggedCycleLengths.count) 个。")
        lines.append("")
        var table = MarkdownTable(["相位（新规则，R-P7-17）", "夜占比"])
        table.append(["卵泡", share(shares.follicular)])
        table.append(["黄体（含超期第 1–7 天）", share(shares.luteal)])
        for reason in MenstrualPhase.UnknownReason.allCases {
            table.append(["未知·\(reason.rawValue)", share(shares.unknown[reason] ?? 0)])
        }
        for gate in ReproductiveGate.allCases {
            table.append(["门控·\(gate.rawValue)", share(shares.suppressed[gate] ?? 0)])
        }
        table.append(["现行生产规则下打 LUTEAL", share(shares.productionLuteal)])
        lines.append(table.render())
        let overdue = overdueDays(model: model)
        if !overdue.isEmpty {
            let count = Double(overdue.count)
            func fraction(_ predicate: (Int) -> Bool) -> String { InspectFormat.percent(Double(overdue.filter(predicate).count) / count) }
            lines.append("")
            lines.append(
                "已完成周期 \(overdue.count) 个的「实际下次 − 预测下次」：提前或按时 \(fraction { $0 <= 0 })、晚 1–3 天 \(fraction { (1...3).contains($0) })、"
                    + "晚 4–7 天 \(fraction { (4...7).contains($0) })、晚 7 天以上 \(fraction { $0 > 7 })（> 7 天的周期占比 > 20% → 查登记习惯，校准清单第 56 条）。"
            )
        }
        return lines.joined(separator: "\n")
    }
}
