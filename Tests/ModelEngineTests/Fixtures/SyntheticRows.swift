import Foundation
import VitalsCore
@testable import ModelEngine

/// 合成 `days` 天的特征行（每天一行、下标连续、全部已打分、无标签），供 `EngineRunnerTests` 的重放测试用。
///
/// 设计目标是「平静」：任何 15 个连续下标的基线窗（规格 7.1：t−21…t−7）里当夜 |z| 都有上界，急性规则 R1/R2/R4
/// 与确认层 CUSUM 在原始序列上绝不触发，R3 的「四通道回带」在去趋势窗满（t ≥ 74）后必然成立；测试可以只在指定的
/// 日子注入事件，并确定地断言其它日子的默认值。
///
/// 做法：每个通道 = 均值 + 步长 × pattern[(day + 相位) mod 15] + 抖动。pattern 是多重集 {−4,−4,−3,−3,−2,−2,−1,0,1,2,2,3,3,4,4}
/// 的一个固定排列（中位数 0，|残基| 的第 8 小值 = 3），抖动 |·| ≤ 步长/8 来自 `SeededGenerator.nextUnitOpen()`（R-2-3）。
/// 任意 15 个连续下标恰好覆盖 15 个残基各一次，所以窗内 15 个值 = 残基 × 步长 + 抖动：
/// - 窗中位数 = 残基 0 那行（± 步长/8）；MAD ≥ 3 − 1/4 = 2.75 × 步长；当夜偏离 ≤ 4 + 1/4 = 4.25 × 步长；
///   |z| ≤ 4.25 / (1.4826 × 2.75) = 1.04 < 2（R1/R2/R4 的 ≥ 2 与 ≤ −2 永不成立）。
/// - 皮温经 Task 7 的 60 日去趋势（窗减 t−14 处的 60 值中位数、当夜减 t 处的 60 值中位数）：窗满时两个中位数
///   都落在残基 0 的值 ± 步长/8，噪声合计 ≤ 步长/4：MAD ≥ 2.5、偏离 ≤ 4.5，|z| ≤ 4.5 / (1.4826 × 2.5) = 1.21 < inBandZ 1.349；
///   窗未满时中位数可能落到残基 ±2，|z| ≤ 6.5 / (1.4826 × 2.75) = 1.59 < 2，仍不触发 R1/R2/R4。
/// - RHR 偏离 ≤ 4.25 × 0.2 = 0.85 bpm < 4 bpm（R2 的「基线 + 4 bpm」永不成立）。
/// 抖动按固定顺序抽取，同一 seed 两次调用逐位相同。
func makeSyntheticRows(days: Int, seed: UInt64) -> [FeatureRow] {
    var sampler = SyntheticRows.Sampler(generator: SeededGenerator(seed: seed))
    return (0..<days).map { day in sampler.row(day: day) }
}

enum SyntheticRows {

    static let timezoneOffset: TimeInterval = 8 * 3600
    /// 2026-01-04 23:00 +08:00（周日夜入睡）= 2026-01-04T15:00:00Z。第 d 行的起床日 = 2026-01-05（周一）+ d 天，
    /// 所以第 7k 行起床在周一：ISO 周（R-2-1）在 d % 7 == 0 的行切换，第 0…6 行 = 202602、第 56 行 = 202610、第 98 行 = 202616。
    static let epoch = Date(timeIntervalSince1970: 1_767_538_800)
    /// {−4,−4,−3,−3,−2,−2,−1,0,1,2,2,3,3,4,4} 的固定排列，见文件顶部说明。
    static let pattern: [Double] = [0, 3, -4, 2, -2, 4, -3, 1, -4, 3, -1, 2, -3, 4, -2]
    /// 抖动幅度 = 步长 / jitterDivisor。
    static let jitterDivisor: Double = 8

    struct Channel {
        let mean: Double
        let step: Double
        /// 各通道相位错开，避免通道之间锁步同向。
        let phase: Int
    }

    enum Channels {
        static let lnRMSSD = Channel(mean: 4.0, step: 0.02, phase: 0)
        static let sleepRHR = Channel(mean: 52, step: 0.2, phase: 4)
        static let respiratoryRate = Channel(mean: 14.5, step: 0.06, phase: 8)
        static let skinTemp = Channel(mean: 33.2, step: 0.03, phase: 12)
        static let spo2 = Channel(mean: 96.0, step: 0.05, phase: 2)
        static let remMinutes = Channel(mean: 90, step: 1.5, phase: 6)
        /// 慢波 ≥ 76 分钟，永远高于规格 5.6 的 30 分钟门槛，HRV 观测噪声不 ×4。
        static let slowWaveMinutes = Channel(mean: 80, step: 1.0, phase: 10)
        static let totalSleepMinutes = Channel(mean: 420, step: 8, phase: 14)
        /// 相对 23:00 的入睡偏移（分钟），±25 内，不跨本地午夜。
        static let onsetMinutes = Channel(mean: 0, step: 6, phase: 3)
        static let strain = Channel(mean: 10, step: 0.4, phase: 7)
        static let steps = Channel(mean: 8000, step: 150, phase: 11)
        static let walkingSpeed = Channel(mean: 1.25, step: 0.01, phase: 5)
        static let standHours = Channel(mean: 10, step: 0.2, phase: 9)
        /// 只在 day % 7 == 0 的日子有估计（规格 4.2：稀疏观测）。
        static let vo2Max = Channel(mean: 42, step: 0.1, phase: 1)
    }

    struct Sampler {
        var generator: SeededGenerator

        mutating func sample(_ channel: Channel, day: Int) -> Double {
            let residue = SyntheticRows.pattern[(day + channel.phase) % SyntheticRows.pattern.count]
            let unit = generator.nextUnitOpen()
            return channel.mean + channel.step * residue + (2 * unit - 1) * channel.step / SyntheticRows.jitterDivisor
        }

        /// 抽样顺序固定（字段声明顺序），保证同一 seed 逐位可复现。
        mutating func row(day: Int) -> FeatureRow {
            let lnRMSSD = sample(Channels.lnRMSSD, day: day)
            let sleepRHR = sample(Channels.sleepRHR, day: day)
            let spo2 = sample(Channels.spo2, day: day)
            let skinTemp = sample(Channels.skinTemp, day: day)
            let totalSleepMinutes = sample(Channels.totalSleepMinutes, day: day)
            let remMinutes = sample(Channels.remMinutes, day: day)
            let slowWaveMinutes = sample(Channels.slowWaveMinutes, day: day)
            let respiratoryRate = sample(Channels.respiratoryRate, day: day)
            let onsetMinutes = sample(Channels.onsetMinutes, day: day)
            let strain = sample(Channels.strain, day: day)
            let steps = sample(Channels.steps, day: day)
            let walkingSpeed = sample(Channels.walkingSpeed, day: day)
            let vo2Max: Double? = day % 7 == 0 ? sample(Channels.vo2Max, day: day) : nil
            let standHours = sample(Channels.standHours, day: day)

            // R-1-1：cycleStart = 主睡眠入睡时刻；sleepEnd = 起床（次日 07:00 前后）；白天字段是本周期自己那个白天的。
            let onset = SyntheticRows.epoch.addingTimeInterval(TimeInterval(day) * 86_400 + onsetMinutes * 60)
            let sleepEnd = onset.addingTimeInterval(totalSleepMinutes * 60 + 1_800)
            return FeatureRow(
                cycleID: CycleID("synthetic-\(day)"),
                cycleStart: onset,
                timezoneOffset: SyntheticRows.timezoneOffset,
                labels: [],
                lnRMSSD: lnRMSSD,
                sleepRHR: sleepRHR,
                spo2: spo2,
                skinTemp: skinTemp,
                isCalibrating: false,
                isScored: true,
                totalSleepTime: totalSleepMinutes * 60,
                remTime: remMinutes * 60,
                slowWaveTime: slowWaveMinutes * 60,
                respiratoryRate: respiratoryRate,
                sleepOnset: onset,
                sleepEnd: sleepEnd,
                strain: strain,
                steps: steps,
                walkingSpeed: walkingSpeed,
                vo2Max: vo2Max,
                standHours: standHours
            )
        }
    }

    // MARK: - 事件注入

    /// 饮酒夜（规格 7.1 R1 模式）：RHR 升到 70 bpm（z ≈ 20）、ln rMSSD 降到 3.3（z ≈ −8）；呼吸率与皮温略低于常态，
    /// 保证 RR_z、皮温_z 为负（< 1.5：既不是感染也不是热夜）；REM 缩到 40 分钟（较前夜 90 ± 6 分钟缩短 ≥ 44 分钟 > 15 分钟，R-8-3）。
    /// 次夜 RHR 回到 52 ± 0.85 < 中位数 + 2 → R1 确认，EXOGENOUS。
    static func injectingDrinkingNight(_ rows: [FeatureRow], at index: Int) -> [FeatureRow] {
        rows.editing(index) { row in
            row.sleepRHR = 70
            row.lnRMSSD = 3.3
            row.respiratoryRate = row.respiratoryRate.map { $0 - 0.3 }
            row.skinTemp = row.skinTemp.map { $0 - 0.1 }
            row.remTime = 40 * 60
        }
    }

    /// 感染样夜（规格 7.1 R2 模式）：RHR +10 bpm（z ≈ 11，且 ≥ 中位数 + 4）、呼吸率 +2.0 rpm（z ≈ 7.5 ≥ 2）、
    /// 皮温 +0.6 °C（z ≥ 3.7 ≥ 2）、ln rMSSD −0.5（z ≈ −5.6）。RR_z ≥ 1.5 所以不会被 R1 吃掉；RR_z ≥ 1 所以不是热夜。
    static func injectingIllnessNight(_ rows: [FeatureRow], at index: Int) -> [FeatureRow] {
        rows.editing(index) { row in
            row.sleepRHR = row.sleepRHR.map { $0 + 10 }
            row.respiratoryRate = row.respiratoryRate.map { $0 + 2.0 }
            row.skinTemp = row.skinTemp.map { $0 + 0.6 }
            row.lnRMSSD = row.lnRMSSD.map { $0 - 0.5 }
        }
    }

    /// 步数从第 0 天起每天少 `perDay` 步：行为层斜率检验的确定性阳性（规格 7.3：−1,000 步/日的实际阈）。
    static func decliningSteps(_ rows: [FeatureRow], perDay: Double) -> [FeatureRow] {
        rows.enumerated().map { day, row in
            var mutable = MutableRow(row)
            mutable.steps = mutable.steps.map { $0 - perDay * Double(day) }
            return mutable.row
        }
    }

    /// 第 r 行起（含）睡眠 RHR 每天多加 `perDay`（第 r 行 +perDay，第 r + k 行 +(k + 1)·perDay）：真实的持续变化。
    static func rampingRHR(_ rows: [FeatureRow], from r: Int, perDay: Double) -> [FeatureRow] {
        var copy = rows
        for index in r..<rows.count {
            copy = copy.editing(index) { row in
                row.sleepRHR = row.sleepRHR.map { $0 + perDay * Double(index - r + 1) }
            }
        }
        return copy
    }

    /// 睡眠 RHR 相对夹具均值的残差放大 `factor` 倍（夹具 SD ≈ 0.55 bpm；×5 ≈ 2.8 bpm，WHOOP 夜间 RHR 的实际量级）。
    static func scalingRHRNoise(_ rows: [FeatureRow], by factor: Double) -> [FeatureRow] {
        let mean = Channels.sleepRHR.mean
        var copy = rows
        for index in rows.indices {
            copy = copy.editing(index) { row in
                row.sleepRHR = row.sleepRHR.map { mean + ($0 - mean) * factor }
            }
        }
        return copy
    }

    /// 把全部行的睡眠 RHR 换成同一个常数：基线窗 MAD = 0 → RHR 通道缺席 → 确认层残差序列为空（R-10-3 的 φ 估不出场景）。
    static func constantRHR(_ rows: [FeatureRow], value: Double) -> [FeatureRow] {
        rows.map { row in
            var mutable = MutableRow(row)
            mutable.sleepRHR = value
            return mutable.row
        }
    }

    /// 把 `indices` 里的行换成缺失占位行（保留 cycleID / cycleStart / timezoneOffset，保证下标连续）。
    static func replacingWithMissing(_ rows: [FeatureRow], at indices: Range<Int>) -> [FeatureRow] {
        var copy = rows
        for index in indices {
            copy[index] = FeatureRow.missing(
                cycleID: rows[index].cycleID,
                cycleStart: rows[index].cycleStart,
                timezoneOffset: rows[index].timezoneOffset
            )
        }
        return copy
    }
}

/// `FeatureRow` 全字段 `let`；测试要改某夜的值时，经这个可变镜像重建整行。字段与 `FeatureRow` 一一对应。
struct MutableRow {
    var cycleID: CycleID
    var cycleStart: Date
    var timezoneOffset: TimeInterval
    var labels: Set<ContextLabel>
    var lnRMSSD: Double?
    var sleepRHR: Double?
    var spo2: Double?
    var skinTemp: Double?
    var isCalibrating: Bool
    var isScored: Bool
    var totalSleepTime: TimeInterval?
    var remTime: TimeInterval?
    var slowWaveTime: TimeInterval?
    var respiratoryRate: Double?
    var sleepOnset: Date?
    var sleepEnd: Date?
    var strain: Double?
    var steps: Double?
    var walkingSpeed: Double?
    var vo2Max: Double?
    var standHours: Double?
    var isWorkday: Bool?
    var hardwareChanged: Bool
    /// 阶段 7 Task 18 的两个心肺字段（`lnSDNN`、`precedingDaytimeZeroStepHR` 不在镜像里：用到它们的测试直接构造行）。
    var walkingHeartRate: Double?
    var heartRateRecovery: Double?

    init(_ row: FeatureRow) {
        cycleID = row.cycleID
        cycleStart = row.cycleStart
        timezoneOffset = row.timezoneOffset
        labels = row.labels
        lnRMSSD = row.lnRMSSD
        sleepRHR = row.sleepRHR
        spo2 = row.spo2
        skinTemp = row.skinTemp
        isCalibrating = row.isCalibrating
        isScored = row.isScored
        totalSleepTime = row.totalSleepTime
        remTime = row.remTime
        slowWaveTime = row.slowWaveTime
        respiratoryRate = row.respiratoryRate
        sleepOnset = row.sleepOnset
        sleepEnd = row.sleepEnd
        strain = row.strain
        steps = row.steps
        walkingSpeed = row.walkingSpeed
        vo2Max = row.vo2Max
        standHours = row.standHours
        isWorkday = row.isWorkday
        hardwareChanged = row.hardwareChanged
        walkingHeartRate = row.walkingHeartRate
        heartRateRecovery = row.heartRateRecovery
    }

    var row: FeatureRow {
        FeatureRow(
            cycleID: cycleID, cycleStart: cycleStart, timezoneOffset: timezoneOffset, labels: labels,
            lnRMSSD: lnRMSSD, sleepRHR: sleepRHR, spo2: spo2, skinTemp: skinTemp,
            isCalibrating: isCalibrating, isScored: isScored,
            totalSleepTime: totalSleepTime, remTime: remTime, slowWaveTime: slowWaveTime,
            respiratoryRate: respiratoryRate, sleepOnset: sleepOnset, sleepEnd: sleepEnd,
            strain: strain, steps: steps, walkingSpeed: walkingSpeed, vo2Max: vo2Max, standHours: standHours,
            isWorkday: isWorkday, hardwareChanged: hardwareChanged,
            walkingHeartRate: walkingHeartRate, heartRateRecovery: heartRateRecovery
        )
    }
}

extension Array where Element == FeatureRow {
    /// 返回把第 `index` 行按 `edit` 修改后的副本。
    func editing(_ index: Int, _ edit: (inout MutableRow) -> Void) -> [FeatureRow] {
        var copy = self
        var mutable = MutableRow(copy[index])
        edit(&mutable)
        copy[index] = mutable.row
        return copy
    }
}

extension SyntheticRows {
    /// 阶段 7 Task 14（协变量缺失的高斯边缘化，裁定 R-P7-23）的夹具：240 天平静序列（长期层在第 182 天启用），第 45 夜饮酒、
    /// 第 150–152 夜感染样（确认层统计量 > 0 的冻结日，有回归块的两个键走 `.regressionOnly`），另把三个协变量散着挖掉：
    /// - 前一白天 strain 缺（行在、strain 为 nil）：第 40、90、150、219 行 → 第 41、91、151、220 夜缺 z(strain_{t−1})；
    ///   第 151 夜正在冻结期里；
    /// - 当夜 TST 缺：第 60、130、180、220 夜；
    /// - 当夜入睡时刻缺：第 75、170、180、220 夜（第 180 夜缺两列、第 220 夜三列全缺）；
    /// - 第 110–112 行是缺失周期的占位行 → 第 113 夜缺 z(strain_{t−1})（缺陷 9 的原场景：没戴那晚之后的一夜）。
    /// 2.11.0 在这些夜整条丢掉 ln rMSSD 与睡眠 RHR 的观测（`UpdateMask.none`），新版对缺列做边缘化后照常入滤波。
    static func covariateGaps() -> [FeatureRow] {
        var rows = makeSyntheticRows(days: 240, seed: 29)
        rows = injectingDrinkingNight(rows, at: 45)
        for day in 150...152 {
            rows = injectingIllnessNight(rows, at: day)
        }
        for day in [40, 90, 150, 219] {
            rows = rows.editing(day) { $0.strain = nil }
        }
        for day in [60, 130, 180, 220] {
            rows = rows.editing(day) { $0.totalSleepTime = nil }
        }
        for day in [75, 170, 180, 220] {
            rows = rows.editing(day) { $0.sleepOnset = nil }
        }
        return replacingWithMissing(rows, at: 110..<113)
    }
}
