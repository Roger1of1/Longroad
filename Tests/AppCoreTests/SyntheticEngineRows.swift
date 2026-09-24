import Foundation
import ModelEngine
import VitalsCore

/// 真实引擎（`EngineRunner.replay`）跑实验接缝测试用的合成特征行（阶段 4 收口 M2）。
///
/// 与 `ModelEngineTests` 的 `SyntheticRows` / `makeSyntheticRows` **同一构造**：同一残基排列、同一组通道常数与相位、同一抽样顺序、
/// 同一 `SeededGenerator` 抖动，同一 seed 逐行逐位相同——那边已经证明的性质在这里照样成立：平静序列上急性层与确认层从不触发；
/// seed 41 的第 80–81 夜注入感染样夜 → 第 81 夜 R2 候选、第 82 夜四通道回带、R3 把 80…81 改标 TRANSIENT_IMMUNE
/// （`EngineRunnerTests.transientImmuneClusterIsRelabelledRetroactively`）。测试 target 之间不共享源文件，这里只抄用到的部分。
enum SyntheticEngineRows {

    static let timezoneOffset: TimeInterval = 8 * 3_600
    /// 2026-01-04 23:00 +08:00（周日夜入睡）。第 d 行的起床日 = 2026-01-05（周一）+ d 天。
    static let epoch = Date(timeIntervalSince1970: 1_767_538_800)
    /// {−4,−4,−3,−3,−2,−2,−1,0,1,2,2,3,3,4,4} 的固定排列（任意 15 个连续下标恰好各取一次，基线窗的 |z| 有上界）。
    static let pattern: [Double] = [0, 3, -4, 2, -2, 4, -3, 1, -4, 3, -1, 2, -3, 4, -2]

    /// 通道 = 均值 + 步长 × pattern[(day + 相位) mod 15] + 抖动（|抖动| ≤ 步长 / 8）。
    private struct Channel {
        let mean: Double
        let step: Double
        let phase: Int
    }

    private static let lnRMSSD = Channel(mean: 4.0, step: 0.02, phase: 0)
    private static let sleepRHR = Channel(mean: 52, step: 0.2, phase: 4)
    private static let respiratoryRate = Channel(mean: 14.5, step: 0.06, phase: 8)
    private static let skinTemp = Channel(mean: 33.2, step: 0.03, phase: 12)
    private static let spo2 = Channel(mean: 96.0, step: 0.05, phase: 2)
    private static let remMinutes = Channel(mean: 90, step: 1.5, phase: 6)
    private static let slowWaveMinutes = Channel(mean: 80, step: 1.0, phase: 10)
    private static let totalSleepMinutes = Channel(mean: 420, step: 8, phase: 14)
    private static let onsetMinutes = Channel(mean: 0, step: 6, phase: 3)
    private static let strain = Channel(mean: 10, step: 0.4, phase: 7)
    private static let steps = Channel(mean: 8000, step: 150, phase: 11)
    private static let walkingSpeed = Channel(mean: 1.25, step: 0.01, phase: 5)
    private static let standHours = Channel(mean: 10, step: 0.2, phase: 9)
    private static let vo2Max = Channel(mean: 42, step: 0.1, phase: 1)

    /// `days` 天的平静序列（每天一行、全部已打分、无标签、cycleID `synthetic-<d>`）。
    static func rows(days: Int, seed: UInt64) -> [FeatureRow] {
        var generator = SeededGenerator(seed: seed)
        func sample(_ channel: Channel, _ day: Int) -> Double {
            let residue = pattern[(day + channel.phase) % pattern.count]
            let unit = generator.nextUnitOpen()
            return channel.mean + channel.step * residue + (2 * unit - 1) * channel.step / 8
        }
        return (0..<days).map { day in
            // 抽样顺序固定（与 `SyntheticRows.Sampler.row(day:)` 相同），同一 seed 逐位可复现。
            let ln = sample(lnRMSSD, day)
            let rhr = sample(sleepRHR, day)
            let oxygen = sample(spo2, day)
            let skin = sample(skinTemp, day)
            let total = sample(totalSleepMinutes, day)
            let rem = sample(remMinutes, day)
            let slowWave = sample(slowWaveMinutes, day)
            let respiration = sample(respiratoryRate, day)
            let onsetOffset = sample(onsetMinutes, day)
            let dayStrain = sample(strain, day)
            let daySteps = sample(steps, day)
            let speed = sample(walkingSpeed, day)
            let vo2: Double? = day % 7 == 0 ? sample(vo2Max, day) : nil
            let stand = sample(standHours, day)
            let onset = epoch.addingTimeInterval(TimeInterval(day) * 86_400 + onsetOffset * 60)
            return FeatureRow(
                cycleID: CycleID("synthetic-\(day)"), cycleStart: onset, timezoneOffset: timezoneOffset, labels: [],
                lnRMSSD: ln, sleepRHR: rhr, spo2: oxygen, skinTemp: skin, isCalibrating: false, isScored: true,
                totalSleepTime: total * 60, remTime: rem * 60, slowWaveTime: slowWave * 60, respiratoryRate: respiration,
                sleepOnset: onset, sleepEnd: onset.addingTimeInterval(total * 60 + 1_800),
                strain: dayStrain, steps: daySteps, walkingSpeed: speed, vo2Max: vo2, standHours: stand
            )
        }
    }

    /// 饮酒夜（R1a）：RHR 70（z ≈ 20）、ln rMSSD 3.3；呼吸率与皮温略低（RR_z、皮温_z 为负）；REM 缩到 40 分钟（较前夜变差）。
    static func injectingDrinkingNight(_ rows: [FeatureRow], at index: Int) -> [FeatureRow] {
        editing(rows, at: index) { row in
            row.sleepRHR = 70
            row.lnRMSSD = 3.3
            row.respiratoryRate = row.respiratoryRate.map { $0 - 0.3 }
            row.skinTemp = row.skinTemp.map { $0 - 0.1 }
            row.remTime = 40 * 60
        }
    }

    /// 感染样夜（R2）：RHR +10、呼吸率 +2.0、皮温 +0.6 °C、ln rMSSD −0.5。
    static func injectingIllnessNight(_ rows: [FeatureRow], at index: Int) -> [FeatureRow] {
        editing(rows, at: index) { row in
            row.sleepRHR = row.sleepRHR.map { $0 + 10 }
            row.respiratoryRate = row.respiratoryRate.map { $0 + 2.0 }
            row.skinTemp = row.skinTemp.map { $0 + 0.6 }
            row.lnRMSSD = row.lnRMSSD.map { $0 - 0.5 }
        }
    }

    /// 第 `index` 夜睡眠 RHR 多 `bpm`（其余不变）：放在饮酒夜的次夜，RHR ≥ 中位数 + 2 → R1b 不确认。
    static func raisingRHR(_ rows: [FeatureRow], at index: Int, by bpm: Double) -> [FeatureRow] {
        editing(rows, at: index) { row in
            row.sleepRHR = row.sleepRHR.map { $0 + bpm }
        }
    }

    /// 每行一个 WHOOP 周期记录：起点 = 行的 `cycleStart`，终点 = 下一行的起点（最后一行开放）。
    static func cycles(_ rows: [FeatureRow]) -> [CycleRecord] {
        rows.indices.map { index in
            let row = rows[index]
            return CycleRecord(
                cycleID: row.cycleID, start: row.cycleStart,
                end: index + 1 < rows.count ? rows[index + 1].cycleStart : nil,
                timezoneOffset: row.timezoneOffset, strain: row.strain, scoreState: .scored, updatedAt: row.cycleStart
            )
        }
    }

    /// 第 `index` 行的清晨字段可改的镜像（`FeatureRow` 全字段 `let`）。只放注入用得到的五个。
    struct NightFields {
        var sleepRHR: Double?
        var lnRMSSD: Double?
        var respiratoryRate: Double?
        var skinTemp: Double?
        var remTime: TimeInterval?
    }

    private static func editing(_ rows: [FeatureRow], at index: Int, _ edit: (inout NightFields) -> Void) -> [FeatureRow] {
        var copy = rows
        let row = rows[index]
        var fields = NightFields(
            sleepRHR: row.sleepRHR, lnRMSSD: row.lnRMSSD, respiratoryRate: row.respiratoryRate, skinTemp: row.skinTemp, remTime: row.remTime
        )
        edit(&fields)
        copy[index] = FeatureRow(
            cycleID: row.cycleID, cycleStart: row.cycleStart, timezoneOffset: row.timezoneOffset, labels: row.labels,
            lnRMSSD: fields.lnRMSSD, sleepRHR: fields.sleepRHR, spo2: row.spo2, skinTemp: fields.skinTemp,
            isCalibrating: row.isCalibrating, isScored: row.isScored,
            totalSleepTime: row.totalSleepTime, remTime: fields.remTime, slowWaveTime: row.slowWaveTime,
            respiratoryRate: fields.respiratoryRate, sleepOnset: row.sleepOnset, sleepEnd: row.sleepEnd,
            strain: row.strain, steps: row.steps, walkingSpeed: row.walkingSpeed, vo2Max: row.vo2Max, standHours: row.standHours,
            isWorkday: row.isWorkday, hardwareChanged: row.hardwareChanged
        )
        return copy
    }
}
