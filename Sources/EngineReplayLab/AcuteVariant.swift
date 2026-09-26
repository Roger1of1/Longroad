import Foundation
import ModelEngine

/// A3 预注册网格的一格（阶段 7 Task 10，AE 表）：一个 `AcuteTuning` 与它在网格里的位置。引擎按它整段重跑（`UserReplay.run(tuning:)`）。
///
/// 预注册（计划 Task 10，地基闸冻结，未改动）：
/// - 阶段 1（18 格）：刻度 {mad15, qnClean(67, 7, 30)} × RHR 下限 {无, 1.0, 1.5} bpm × RR 下限 {无, 0.3, 0.5} rpm；男性皮温下限固定 0.2 °C、
///   ln rMSSD 下限固定 0.05。
/// - 阶段 2（6 格）：阶段 1 的赢家 × φ {现行, 相邻对（0.4, 30, 10, [0, 0.8]）} × 校准 {单位方差, 经验方差, 块自助}。
/// - 阶段 3（8 格）：阶段 2 的赢家 × R1 补喂 {关, 开} × 睡眠判据 {固定, z ≤ −1.5} × 门 {现行, 皮温夜要 RR z ≥ 1}。
/// - 目标：感染检出最大；约束：红色事件 ≤ 3.00 / 激活人年、无意义推送 ≤ 6.0 / 人年（阶段 1、2 用「本格红色事件 + 现行周报误报」近似）；
///   平局：检出相差 < 0.5 个百分点视为并列，取改动更少的（`AcuteVariantSelection`）。
/// 「现行」行（阶段 0）是 `AcuteTuning.legacy`（ModelEngine 2.11.0），与第 16 节的现行值逐位相同。
public struct AcuteVariant: Sendable, Hashable, Comparable {
    /// 0 = 现行；1–3 = 预注册的三个阶段；4 = T11 第四轮（裁定 R-P7-C12）。
    public let stage: Int
    /// 阶段内的序号（从 1 起，按网格的笛卡尔积顺序）。
    public let index: Int
    public let tuning: AcuteTuning

    public init(stage: Int, index: Int, tuning: AcuteTuning) {
        self.stage = stage
        self.index = index
        self.tuning = tuning
    }

    /// 稳定的编号：「1-07」「2-03」；现行为「0」。
    public var id: String {
        stage == 0 ? "0" : "\(stage)-" + (index < 10 ? "0\(index)" : "\(index)")
    }

    public static func < (lhs: AcuteVariant, rhs: AcuteVariant) -> Bool {
        (lhs.stage, lhs.index) < (rhs.stage, rhs.index)
    }

    /// 现行（2.11.0）。
    public static let legacy = AcuteVariant(stage: 0, index: 0, tuning: .legacy)

    // MARK: - 预注册网格

    /// 阶段 1 的 18 格。
    public static func stage1() -> [AcuteVariant] {
        var cells: [AcuteVariant] = []
        for scale in [AcuteTuning.ScaleSource.mad15, AcuteTuning.qnCleanScale] {
            for rhr in EngineParameters.AcuteScale.sleepRHRFloorCandidates {
                for rr in EngineParameters.AcuteScale.respiratoryRateFloorCandidates {
                    let floors = AcuteTuning.Floors(
                        sleepRHR: rhr, respiratoryRate: rr,
                        skinTempMale: EngineParameters.AcuteScale.skinTempMaleFloor,
                        lnRMSSD: EngineParameters.AcuteScale.lnRMSSDFloor
                    )
                    cells.append(AcuteVariant(stage: 1, index: cells.count + 1, tuning: AcuteTuning(scale: scale, floors: floors)))
                }
            }
        }
        return cells
    }

    /// 阶段 2 的 6 格（阶段 1 赢家的刻度与下限）。
    public static func stage2(winner: AcuteTuning) -> [AcuteVariant] {
        var cells: [AcuteVariant] = []
        for phi in [AcuteTuning.PhiEstimator.splicedYuleWalkerZeroFallback, AcuteTuning.adjacentPairPhi] {
            for calibration in [AcuteTuning.Calibration.unitVarianceAR1, .empiricalVarianceAR1, AcuteTuning.blockBootstrapCalibration] {
                let tuning = AcuteTuning(scale: winner.scale, floors: winner.floors, phi: phi, calibration: calibration)
                cells.append(AcuteVariant(stage: 2, index: cells.count + 1, tuning: tuning))
            }
        }
        return cells
    }

    /// 阶段 3 的 8 格（阶段 2 赢家的刻度、下限、φ 与校准）。
    public static func stage3(winner: AcuteTuning) -> [AcuteVariant] {
        var cells: [AcuteVariant] = []
        for feed in [false, true] {
            for sleep in [AcuteTuning.SleepWorsenedCriteria.fixedDeltas, AcuteTuning.zBasedSleepWorsened] {
                for gate in [AcuteTuning.GateVariant.current, AcuteTuning.skinNeedsRespiratoryGate] {
                    let tuning = AcuteTuning(
                        scale: winner.scale, floors: winner.floors, phi: winner.phi, calibration: winner.calibration,
                        feedUnconfirmedR1: feed, sleepWorsened: sleep, gate: gate
                    )
                    cells.append(AcuteVariant(stage: 3, index: cells.count + 1, tuning: tuning))
                }
            }
        }
        return cells
    }

    /// 第四轮（T11，裁定 R-P7-C12，预注册见回放第 20.3 节）的三个底格：第三阶段的 3-03、3-06、3-08（沿第一轮选出的路径 1-02 → 2-01 重建）。
    public static var round4Bases: [AcuteVariant] {
        let stage2 = stage2(winner: stage1()[1].tuning)
        let stage3 = stage3(winner: stage2[0].tuning)
        return [stage3[2], stage3[5], stage3[7]]
    }

    /// 第四轮的 18 格：4-01…4-06 = 3-03 × m 升序，4-07…4-12 = 3-06 × m，4-13…4-18 = 3-08 × m。
    public static func round4() -> [AcuteVariant] {
        var cells: [AcuteVariant] = []
        for base in round4Bases {
            for scale in EngineParameters.AcuteScale.thresholdScaleCandidates {
                let tuning = AcuteTuning(
                    scale: base.tuning.scale, floors: base.tuning.floors, phi: base.tuning.phi, calibration: base.tuning.calibration,
                    feedUnconfirmedR1: base.tuning.feedUnconfirmedR1, sleepWorsened: base.tuning.sleepWorsened, gate: base.tuning.gate,
                    thresholdScale: scale
                )
                cells.append(AcuteVariant(stage: 4, index: cells.count + 1, tuning: tuning))
            }
        }
        return cells
    }

    /// 第四轮的格对应的第三阶段底格编号（「3-03」等）；其余为 nil。
    public var round4Base: String? {
        guard stage == 4 else { return nil }
        return ["3-03", "3-06", "3-08"][(index - 1) / EngineParameters.AcuteScale.thresholdScaleCandidates.count]
    }

    // MARK: - 描述

    /// 表里的一行说明（只写与现行不同的部件）。
    public var summary: String {
        guard stage != 0 else { return "现行（2.11.0：15 夜 MAD、无下限、拼接 φ、单位方差、R1 不补、固定判据、现行门）" }
        if let base = round4Base {
            return "\(base) × h \(Self.number(tuning.thresholdScale))"
        }
        var parts: [String] = []
        switch tuning.scale {
        case .mad15: parts.append("MAD15")
        case .qnClean(let start, let end, let minimum): parts.append("Qn(t−\(start)…t−\(end), ≥\(minimum))")
        }
        let floors = tuning.floors
        parts.append("RHR≥" + (floors.sleepRHR.map { Self.number($0) } ?? "—"))
        parts.append("RR≥" + (floors.respiratoryRate.map { Self.number($0) } ?? "—"))
        if let skin = floors.skinTempMale { parts.append("男皮温≥\(Self.number(skin))") }
        if let ln = floors.lnRMSSD { parts.append("lnRMSSD≥\(Self.number(ln))") }
        if stage >= 2 {
            switch tuning.phi {
            case .splicedYuleWalkerZeroFallback: parts.append("φ 拼接")
            case .adjacentPairs: parts.append("φ 相邻对")
            }
            switch tuning.calibration {
            case .unitVarianceAR1: parts.append("单位方差")
            case .empiricalVarianceAR1: parts.append("经验方差")
            case .blockBootstrap: parts.append("块自助")
            }
        }
        if stage >= 3 {
            parts.append(tuning.feedUnconfirmedR1 ? "R1 补喂" : "R1 不补")
            parts.append(tuning.sleepWorsened == .fixedDeltas ? "固定判据" : "z 判据")
            parts.append(tuning.gate == .current ? "现行门" : "皮温夜要 RR")
        }
        return parts.joined(separator: "、")
    }

    /// 下限的显示：两位小数去掉末尾的 0（1.0、1.5、0.3、0.05），POSIX 区域。
    static func number(_ value: Double) -> String {
        value.formatted(.number.locale(Locale(identifier: "en_US_POSIX")).precision(.fractionLength(1...2)).grouping(.never))
    }
}
