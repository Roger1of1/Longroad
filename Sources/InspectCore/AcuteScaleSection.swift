import Foundation
import ModelEngine
import VitalsCore

/// 第 9 节「急性刻度诊断」（阶段 7 Task 10、11；实机第 26 项、校准清单第 52–55 条）：在同一批行上比较 A3 之前（2.11.0 的急性层，
/// `AcuteTuning.legacy`）与生产（`AcuteTuning.production`）两种设置——逐通道干净夜 z 的 SD、恶化方向越过 2 的夜占比、分母取自
/// Qn 干净窗与被下限托住的夜占比、相邻对与拼接的 φ̂，以及两种设置下红色夜数之比。只列比例、倍数与无量纲的 z 统计，不列健康数值。
///
/// 口径：干净夜 = 有效标签与 `calibrationExcludedLabels`（R0 ∪ EXOGENOUS ∪ TRANSIENT_IMMUNE）不相交、有该通道的基线 z（回放 AB 表同一口径）。
/// 「Qn / 下限」按全量重放结束时的改标与急性激活记录逐日重算基线（诊断用：R3 事后撤销的红在那之前的日子里可能还算激活，差别只在个别夜）。
enum AcuteScaleSection {

    static let title = "## 9. 急性刻度诊断"

    static func render(_ analysis: InspectAnalysis) -> String {
        var lines = [title, ""]
        guard let outputs = analysis.outputs, let snapshot = analysis.finalSnapshot, let profile = analysis.profile else {
            lines.append("跳过：\(analysis.profileNote)。")
            return lines.joined(separator: "\n")
        }
        let productionIsLegacy = AcuteTuning.production == AcuteTuning.legacy
        var settings: [(name: String, tuning: AcuteTuning, outputs: [DailyEngineOutput], snapshot: EngineSnapshot)] = [
            ("生产（ModelEngine \(ModelEngine.version)）", .production, outputs, snapshot),
        ]
        if !productionIsLegacy {
            let legacy = EngineRunner.replay(
                rows: analysis.rows, profile: profile, seed: analysis.seed,
                calibrationSimulations: analysis.options.calibrationSimulations, anchor: analysis.anchor, tuning: .legacy
            )
            settings.append(("A3 之前（2.11.0 的急性层）", .legacy, legacy.outputs, legacy.snapshot))
        }
        lines.append(
            productionIsLegacy
                ? "生产的急性层就是 A3 之前的现行规则（`AcuteTuning.production == .legacy`），只有一行。"
                : "两行在同一批行、同一个种子上全量重放，只差 `AcuteTuning`。"
        )
        lines.append("")

        var table = MarkdownTable([
            "设置", "通道", "干净夜", "z 的 SD", "恶化方向越过 2", "分母取自 Qn", "分母被下限托住",
        ])
        for setting in settings {
            let diagnostics = channelDiagnostics(
                rows: analysis.rows, outputs: setting.outputs, snapshot: setting.snapshot, tuning: setting.tuning, profile: profile
            )
            for channel in AcuteChannel.allCases {
                let item = diagnostics[channel] ?? ChannelDiagnostics()
                table.append([
                    setting.name, channelTitle(channel), "\(item.count)",
                    item.sd.map { InspectFormat.number($0, 2) } ?? "—",
                    share(item.beyondTwo, of: item.count),
                    share(item.qnNights, of: item.zNights),
                    share(item.floorNights, of: item.zNights),
                ])
            }
        }
        lines.append(table.render())
        lines.append("")

        var phiTable = MarkdownTable(["设置", "干净 RHR z 的夜", "日历相邻的对", "拼接 φ̂（Yule–Walker）", "相邻对 r₁", "相邻对收缩 φ̃", "最近一次校准的 φ"])
        for setting in settings {
            let clean = cleanRHR(outputs: setting.outputs)
            let pairs = AdjacentPairPhi.adjacentPairs(clean)
            phiTable.append([
                setting.name, "\(clean.count)", "\(pairs.count)",
                InspectFormat.optional(ARCalibrator.estimatePhi(residuals: clean.map(\.value)), 2),
                InspectFormat.optional(AdjacentPairPhi.correlation(pairs), 2),
                InspectFormat.number(AdjacentPairPhi.estimate(
                    z: clean, shrinkTarget: EngineParameters.AcuteScale.phiShrinkTarget,
                    priorPairs: EngineParameters.AcuteScale.phiPriorPairs, minimumPairs: EngineParameters.AcuteScale.phiMinimumPairs,
                    bounds: EngineParameters.AcuteScale.phiBounds
                ), 2),
                InspectFormat.optional(setting.snapshot.calibration?.phi, 2),
            ])
        }
        lines.append(phiTable.render())
        lines.append("")
        if settings.count == 2 {
            let productionReds = settings[0].outputs.filter(\.cusumIsRed).count
            let legacyReds = settings[1].outputs.filter(\.cusumIsRed).count
            lines.append(
                "红色夜数之比（生产 ÷ A3 之前）："
                    + (legacyReds > 0 ? InspectFormat.number(Double(productionReds) / Double(legacyReds), 2) : "A3 之前没有红色夜")
                    + "。"
            )
        }
        lines.append(
            "判读（实机第 26 项、校准清单第 52 条）：干净夜 z 的 SD 应在 0.9–1.25；某通道被下限托住的夜 > 50% → 下限可能过高，先在实验室重跑 AE 表该通道。"
        )
        return lines.joined(separator: "\n")
    }

    struct ChannelDiagnostics {
        var count = 0
        var sum = 0.0
        var sumOfSquares = 0.0
        var beyondTwo = 0
        /// 有该通道 z 的全部夜（不论干净）与其中分母取自 Qn、被下限托住的夜。
        var zNights = 0
        var qnNights = 0
        var floorNights = 0

        var sd: Double? {
            guard count > 1 else { return nil }
            let mean = sum / Double(count)
            return max(0, sumOfSquares / Double(count) - mean * mean).squareRoot()
        }
    }

    static func channelDiagnostics(
        rows: [FeatureRow], outputs: [DailyEngineOutput], snapshot: EngineSnapshot, tuning: AcuteTuning, profile: UserProfile
    ) -> [AcuteChannel: ChannelDiagnostics] {
        var result: [AcuteChannel: ChannelDiagnostics] = [:]
        let options = BaselineOptions.forProfile(profile)
        let active = snapshot.acuteActivity?.activeDays(relabels: snapshot.relabels) ?? []
        let scale = tuning.baselineScale(profile: profile, acuteActiveDays: active)
        for output in outputs {
            let clean = output.labels.isDisjoint(with: EngineParameters.Runner.calibrationExcludedLabels)
            let assessment = output.baselineZ.isEmpty
                ? nil
                : RobustBaseline.assess(rows: rows, at: output.dayIndex, labelOverrides: snapshot.relabels, options: options, scale: scale)
            for channel in AcuteChannel.allCases {
                guard let z = output.baselineZ[channel] else { continue }
                var item = result[channel] ?? ChannelDiagnostics()
                item.zNights += 1
                if assessment?.qnChannels.contains(channel) == true { item.qnNights += 1 }
                if assessment?.floorBoundChannels.contains(channel) == true { item.floorNights += 1 }
                if clean {
                    item.count += 1
                    item.sum += z
                    item.sumOfSquares += z * z
                    if channel == .lnRMSSD ? z <= -2 : z >= 2 { item.beyondTwo += 1 }
                }
                result[channel] = item
            }
        }
        return result
    }

    /// 干净夜的 RHR z（裁到 ±3，与校准同一口径），按行下标。
    static func cleanRHR(outputs: [DailyEngineOutput]) -> [(day: Int, value: Double)] {
        let clip = EngineParameters.FeatureModel.residualClip
        return outputs.compactMap { output in
            guard output.labels.isDisjoint(with: EngineParameters.Runner.calibrationExcludedLabels),
                  let z = output.baselineZ[.sleepRHR], z.isFinite
            else { return nil }
            return (day: output.dayIndex, value: min(max(z, -clip), clip))
        }
    }

    static func channelTitle(_ channel: AcuteChannel) -> String {
        switch channel {
        case .sleepRHR: "睡眠 RHR"
        case .respiratoryRate: "呼吸率"
        case .skinTemp: "皮温"
        case .lnRMSSD: "ln rMSSD（z ≤ −2）"
        }
    }

    static func share(_ part: Int, of whole: Int) -> String {
        whole > 0 ? InspectFormat.percent(Double(part) / Double(whole)) : "—"
    }
}
