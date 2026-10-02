import Foundation
import VitalsCore

extension AdoptionJudge {

    // MARK: - 判据用到的量（`ActionAdoption.evidence`；阶段 4b Task 16，校准清单第 32 条「各判据的余量分布」）
    //
    // 与判据同一份输入、同一套中间量（D / W 的锻炼先经 `sessions` 合成「一次训练」），只把判定时实际比较的数交出来。
    // 键是稳定的 lowerCamel 英文（事件里的键，改名即断复盘）；取不到的量不出键（nil 不编码），非有限的量由 `ActionAdoption.init` 滤掉。
    // 分钟与秒的单位写在键名里。

    /// A（`actions-v1`）：N、会话里已采纳的走动分钟、两段 12:00–20:00 步数与门槛（前一日 + 100 N）。
    public static func walkEvidence(
        minutes n: Int, adoptedWalkMinutes: Double, stepsWindowToday: Double?, stepsWindowYesterday: Double?
    ) -> [String: Double] {
        var evidence: [String: Double] = ["walkMinutes": Double(n), "adoptedWalkMinutes": adoptedWalkMinutes]
        evidence["stepsToday"] = stepsWindowToday
        evidence["stepsYesterday"] = stepsWindowYesterday
        evidence["stepsRequired"] = stepsWindowYesterday.map { $0 + ActionConstants.Adoption.walkStepsPerMinute * Double(n) }
        return evidence
    }

    /// A（`actions-v2`）：N、会话里已采纳的走动分钟、今天 12:00–20:00 步数、个人基线与它用到的天数（没查步数为 nil）、门槛（基线 + 0.8 × 100 N）。
    public static func walkEvidence(
        minutes n: Int, adoptedWalkMinutes: Double, stepsWindowToday: Double?, stepsBaseline: Double?, baselineDays: Int?
    ) -> [String: Double] {
        var evidence: [String: Double] = ["walkMinutes": Double(n), "adoptedWalkMinutes": adoptedWalkMinutes]
        evidence["baselineDays"] = baselineDays.map(Double.init)
        evidence["stepsToday"] = stepsWindowToday
        evidence["stepsBaseline"] = stepsBaseline
        evidence["stepsRequired"] = stepsBaseline.map { walkStepsRequired(minutes: n, baseline: $0) }
        return evidence
    }

    /// B：X（当地钟点分钟）、次夜入睡的当地钟点分钟、相对 X 的环形带符号差（分钟，正 = 晚于 X）。
    public static func bedtimeEvidence(targetMinuteOfDay x: Int, nextNight: SleepNight?) -> [String: Double] {
        var evidence: [String: Double] = ["targetMinute": Double(x)]
        if let nextNight {
            evidence["onsetMinute"] = Double(nextNight.localOnsetMinute)
            evidence["lateMinutes"] = Double(CircularMinutes.signedDifference(nextNight.localOnsetMinute, from: x))
        }
        return evidence
    }

    /// C（`actions-v2`）：M、钟点、判据钟点（钟点 + M/2）、次夜入睡的当地钟点分钟、相对判据钟点的环形带符号差（分钟，正 = 晚）。
    public static func extraSleepEvidence(minutes m: Int, bedtimeMinuteOfDay: Int?, nextNight: SleepNight?) -> [String: Double] {
        var evidence: [String: Double] = ["extraSleepMinutes": Double(m)]
        guard let clock = bedtimeMinuteOfDay else { return evidence }
        let target = extraSleepTarget(bedtime: clock, minutes: m)
        evidence["bedtimeMinute"] = Double(clock)
        evidence["targetMinute"] = Double(target)
        if let nextNight {
            evidence["onsetMinute"] = Double(nextNight.localOnsetMinute)
            evidence["lateMinutes"] = Double(CircularMinutes.signedDifference(nextNight.localOnsetMinute, from: target))
        }
        return evidence
    }

    /// C（`actions-v1`）：M、昨夜与次夜的 TST（分钟）、多睡的分钟与门槛 0.6 M。
    public static func extraSleepEvidence(minutes m: Int, lastNight: SleepNight, nextNight: SleepNight?) -> [String: Double] {
        let perMinute = ActionConstants.secondsPerMinute
        var evidence: [String: Double] = [
            "extraSleepMinutes": Double(m),
            "requiredGainMinutes": ActionConstants.Adoption.extraSleepFraction * Double(m),
        ]
        evidence["lastNightSleepMinutes"] = lastNight.totalSleepTime.map { $0 / perMinute }
        evidence["nextNightSleepMinutes"] = nextNight?.totalSleepTime.map { $0 / perMinute }
        if let before = lastNight.totalSleepTime, let after = nextNight?.totalSleepTime {
            evidence["gainedMinutes"] = (after - before) / perMinute
        }
        return evidence
    }

    /// D：合成后的训练次数、其中带可用区间的次数、带区间的训练合计的 zone 1–2 占比与 zone 4–5 秒数（`easyDay` 比较的两个量）。
    /// 调用方只在锻炼读得到时调（读不到时 `easyDay` 判不可判，证据由调用方另记原因）。
    public static func easyDayEvidence(workouts: [WorkoutRecord]) -> [String: Double] {
        let merged = sessions(workouts)
        var low: TimeInterval = 0
        var high: TimeInterval = 0
        var total: TimeInterval = 0
        var zoned = 0
        for session in merged where session.hasZoneData {
            zoned += 1
            low += seconds(session.zoneDurations, in: ActionConstants.Adoption.easyDayLowZones)
            high += seconds(session.zoneDurations, in: ActionConstants.Adoption.easyDayHighZones)
            total += session.zoneDurations.reduce(0, +)
        }
        var evidence: [String: Double] = [
            "sessions": Double(merged.count), "zonedSessions": Double(zoned), "highZoneSeconds": high,
        ]
        if total > 0 { evidence["lowZoneFraction"] = low / total }
        return evidence
    }

    /// W：窗内（按训练开始时刻）合成后的训练次数、其中符合「户外有氧」的次数、窗内合格 VO2 max 样本数。
    public static func weeklyAerobicEvidence(workouts: [WorkoutRecord], vo2SampleDates: [Date], window: DateInterval) -> [String: Double] {
        func inWindow(_ date: Date) -> Bool {
            date >= window.start && date < window.end
        }
        let merged = sessions(workouts).filter { inWindow($0.start) }
        return [
            "sessions": Double(merged.count),
            "qualifyingSessions": Double(merged.filter(isOutdoorAerobic).count),
            "vo2Samples": Double(vo2SampleDates.filter(inWindow).count),
        ]
    }
}
