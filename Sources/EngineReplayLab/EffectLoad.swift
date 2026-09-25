import Foundation

/// 一夜上所有注入效应的合计。
struct EffectLoad: Sendable {
    var rhr = 0.0
    var respiratoryRate = 0.0
    var skinTemp = 0.0
    var lnRMSSDDrop = 0.0
    /// 急性簇强度的最大值（REM、SpO2 用）。
    var shape = 0.0
    /// 只算感染簇的强度（白天休息、步数下降用；疫苗不让人卧床）。
    var infectionShape = 0.0
    var vo2Max = 0.0
    var steps = 0.0
    var irregularitySD = 0.0
    var forcesWorn = false
    /// 高原：SpO₂ 下降（点）与当夜所在时区相对家庭时区的偏移（小时；阶段 7 Task 2）。
    var spo2Drop = 0.0
    var timezoneShiftHours = 0
    /// WHOOP 睡眠 RHR 读数的附加量（测量的系统差，不进生理；阶段 7 Task 2）。
    var whoopRHROffset = 0.0

    init(effects: [InjectedEffect], night: Int) {
        for effect in effects {
            switch effect {
            case .acute(let cluster):
                let s = cluster.shape(atNight: night)
                rhr += s * cluster.peakRHR
                respiratoryRate += s * cluster.peakRespiratoryRate
                skinTemp += s * cluster.peakSkinTemp
                lnRMSSDDrop += s * cluster.peakLnRMSSDDrop
                shape = max(shape, s)
                if cluster.kind == .infection {
                    infectionShape = max(infectionShape, s)
                }
            case .slow(let change):
                let amount = change.amount(atNight: night)
                switch change.kind {
                case .vo2MaxDecline: vo2Max += amount
                case .stepsDecline: steps += amount
                case .sleepIrregularity: irregularitySD = max(irregularitySD, amount)
                case .restingHeartRateRise: rhr += amount
                // amount 有符号：下降（≤ 0）记成正的 drop，回升（≥ 0）记成负的 drop。
                case .hrvDecline, .hrvFastDecline, .hrvRise: lnRMSSDDrop -= amount
                }
            case .altitude(let trip):
                let k = trip.intensity(atNight: night)
                if k > 0 {
                    spo2Drop += trip.spo2Drop(atNight: night)
                    rhr += trip.restingHeartRateRise(atNight: night)
                    respiratoryRate += trip.respiratoryRise * k
                    lnRMSSDDrop += trip.lnRMSSDDrop * k
                    timezoneShiftHours = trip.timezoneShiftHours
                }
            case .whoopStep(let step):
                whoopRHROffset += step.offset(atNight: night)
            }
            if let window = effect.forcedWornNights, window.contains(night) {
                forcesWorn = true
            }
        }
    }
}
