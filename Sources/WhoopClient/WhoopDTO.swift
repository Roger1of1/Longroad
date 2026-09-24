import Foundation
import VitalsCore

/// 一页结果。WHOOP 的分页游标叫 next_token，缺失或 null 表示到底。
struct Page<Record: Decodable>: Decodable {
    let records: [Record]
    let nextToken: String?

    enum CodingKeys: String, CodingKey {
        case records
        case nextToken = "next_token"
    }
}

/// 把 "+08:00" / "-05:00" / "Z" 解析成相对 UTC 的秒数。
enum TimezoneOffsetParser {
    static func seconds(from raw: String?) -> TimeInterval {
        guard let raw, raw != "Z" else { return 0 }
        let sign: TimeInterval = raw.hasPrefix("-") ? -1 : 1
        // 只在确实带符号位时才丢弃首字符，否则无符号形式（如 "10:00"）会被错误地吞掉首位数字。
        let digits = (raw.hasPrefix("+") || raw.hasPrefix("-")) ? raw.dropFirst() : raw[...]
        let parts = digits.split(separator: ":")
        guard let hours = Double(parts.first ?? "0") else { return 0 }
        let minutes = parts.count > 1 ? (Double(parts[1]) ?? 0) : 0
        return sign * (hours * 3600 + minutes * 60)
    }
}

// MARK: - Recovery

struct RecoveryDTO: Decodable {
    let cycleID: Int
    let sleepID: String
    let updatedAt: Date
    let scoreState: String
    let score: Score?

    struct Score: Decodable {
        let userCalibrating: Bool
        let restingHeartRate: Double?
        let hrvRMSSDMilli: Double?
        let spo2Percentage: Double?
        let skinTempCelsius: Double?

        enum CodingKeys: String, CodingKey {
            case userCalibrating = "user_calibrating"
            case restingHeartRate = "resting_heart_rate"
            case hrvRMSSDMilli = "hrv_rmssd_milli"
            case spo2Percentage = "spo2_percentage"
            case skinTempCelsius = "skin_temp_celsius"
        }
    }

    enum CodingKeys: String, CodingKey {
        case cycleID = "cycle_id"
        case sleepID = "sleep_id"
        case updatedAt = "updated_at"
        case scoreState = "score_state"
        case score
    }

    func toRecord() -> RecoveryRecord {
        RecoveryRecord(
            cycleID: CycleID(String(cycleID)),
            sleepID: SleepID(sleepID),
            scoreState: ScoreState(rawValue: scoreState) ?? .unscorable,
            userCalibrating: score?.userCalibrating ?? false,
            restingHeartRate: score?.restingHeartRate,
            hrvRMSSD: score?.hrvRMSSDMilli,
            spo2Percentage: score?.spo2Percentage,
            skinTempCelsius: score?.skinTempCelsius,
            updatedAt: updatedAt
        )
    }
}

// MARK: - Cycle

struct CycleDTO: Decodable {
    let id: Int
    let start: Date
    let end: Date?
    let timezoneOffset: String?
    let updatedAt: Date
    let scoreState: String
    let score: Score?

    struct Score: Decodable {
        let strain: Double?
    }

    enum CodingKeys: String, CodingKey {
        case id, start, end, score
        case timezoneOffset = "timezone_offset"
        case updatedAt = "updated_at"
        case scoreState = "score_state"
    }

    func toRecord() -> CycleRecord {
        CycleRecord(
            cycleID: CycleID(String(id)),
            start: start,
            end: end,
            timezoneOffset: TimezoneOffsetParser.seconds(from: timezoneOffset),
            strain: score?.strain,
            scoreState: ScoreState(rawValue: scoreState) ?? .unscorable,
            updatedAt: updatedAt
        )
    }
}

// MARK: - Sleep

struct SleepDTO: Decodable {
    let id: String
    let start: Date
    let end: Date
    let timezoneOffset: String?
    let nap: Bool
    let updatedAt: Date
    let scoreState: String
    let score: Score?

    struct Score: Decodable {
        let stageSummary: StageSummary?
        let sleepNeeded: SleepNeeded?
        let respiratoryRate: Double?

        enum CodingKeys: String, CodingKey {
            case stageSummary = "stage_summary"
            case sleepNeeded = "sleep_needed"
            case respiratoryRate = "respiratory_rate"
        }
    }

    struct StageSummary: Decodable {
        let totalAwakeTimeMilli: Int?
        let totalLightSleepTimeMilli: Int?
        let totalSlowWaveSleepTimeMilli: Int?
        let totalRemSleepTimeMilli: Int?

        enum CodingKeys: String, CodingKey {
            case totalAwakeTimeMilli = "total_awake_time_milli"
            case totalLightSleepTimeMilli = "total_light_sleep_time_milli"
            case totalSlowWaveSleepTimeMilli = "total_slow_wave_sleep_time_milli"
            case totalRemSleepTimeMilli = "total_rem_sleep_time_milli"
        }

        /// 总睡眠时长 = 浅睡 + 慢波 + REM，不含清醒。
        var totalSleepSeconds: TimeInterval? {
            guard let light = totalLightSleepTimeMilli,
                  let sws = totalSlowWaveSleepTimeMilli,
                  let rem = totalRemSleepTimeMilli else { return nil }
            return TimeInterval(light + sws + rem) / 1000
        }
    }

    struct SleepNeeded: Decodable {
        let baselineMilli: Int?
        let needFromSleepDebtMilli: Int?
        let needFromRecentStrainMilli: Int?
        let needFromRecentNapMilli: Int?

        enum CodingKeys: String, CodingKey {
            case baselineMilli = "baseline_milli"
            case needFromSleepDebtMilli = "need_from_sleep_debt_milli"
            case needFromRecentStrainMilli = "need_from_recent_strain_milli"
            case needFromRecentNapMilli = "need_from_recent_nap_milli"
        }

        var totalSeconds: TimeInterval? {
            guard let baseline = baselineMilli else { return nil }
            let total = baseline
                + (needFromSleepDebtMilli ?? 0)
                + (needFromRecentStrainMilli ?? 0)
                + (needFromRecentNapMilli ?? 0)
            return TimeInterval(total) / 1000
        }
    }

    enum CodingKeys: String, CodingKey {
        case id, start, end, nap, score
        case timezoneOffset = "timezone_offset"
        case updatedAt = "updated_at"
        case scoreState = "score_state"
    }

    func toRecord() -> SleepRecord {
        let summary = score?.stageSummary
        return SleepRecord(
            sleepID: SleepID(id),
            start: start,
            end: end,
            timezoneOffset: TimezoneOffsetParser.seconds(from: timezoneOffset),
            isNap: nap,
            scoreState: ScoreState(rawValue: scoreState) ?? .unscorable,
            totalSleepTime: summary?.totalSleepSeconds,
            remTime: summary?.totalRemSleepTimeMilli.map { TimeInterval($0) / 1000 },
            slowWaveTime: summary?.totalSlowWaveSleepTimeMilli.map { TimeInterval($0) / 1000 },
            awakeTime: summary?.totalAwakeTimeMilli.map { TimeInterval($0) / 1000 },
            respiratoryRate: score?.respiratoryRate,
            sleepNeeded: score?.sleepNeeded?.totalSeconds,
            updatedAt: updatedAt
        )
    }
}

// MARK: - Workout

/// `/v2/activity/workout` 的一条（WHOOP API v2 Workout，官方文档 developer.whoop.com/api，2026-09-24 读）。
/// 文档把 `score` 与其中各量都标为必有；按周期、睡眠、recovery 的惯例 `score` 只在 `SCORED` 时出现（锻炼的待实机核对），所以这里除
/// id / start / end / score_state 外一律按可选解，
/// 缺哪个记 nil，不让一条记录的缺项让整页解不开（整页解不开 = `WhoopError.decoding`，回填与结算都会把它当作被拒）。
struct WorkoutDTO: Decodable {
    let id: String
    let start: Date
    let end: Date
    let createdAt: Date?
    let updatedAt: Date?
    let timezoneOffset: String?
    let sportName: String?
    let sportID: Int?
    let scoreState: String
    let score: Score?

    struct Score: Decodable {
        let strain: Double?
        let averageHeartRate: Double?
        let maxHeartRate: Double?
        let kilojoule: Double?
        let percentRecorded: Double?
        let distanceMeter: Double?
        let altitudeGainMeter: Double?
        let altitudeChangeMeter: Double?
        let zoneDurations: ZoneDurations?

        enum CodingKeys: String, CodingKey {
            case strain, kilojoule
            case averageHeartRate = "average_heart_rate"
            case maxHeartRate = "max_heart_rate"
            case percentRecorded = "percent_recorded"
            case distanceMeter = "distance_meter"
            case altitudeGainMeter = "altitude_gain_meter"
            case altitudeChangeMeter = "altitude_change_meter"
            case zoneDurations = "zone_durations"
        }
    }

    struct ZoneDurations: Decodable {
        let zoneZeroMilli: Int?
        let zoneOneMilli: Int?
        let zoneTwoMilli: Int?
        let zoneThreeMilli: Int?
        let zoneFourMilli: Int?
        let zoneFiveMilli: Int?

        enum CodingKeys: String, CodingKey {
            case zoneZeroMilli = "zone_zero_milli"
            case zoneOneMilli = "zone_one_milli"
            case zoneTwoMilli = "zone_two_milli"
            case zoneThreeMilli = "zone_three_milli"
            case zoneFourMilli = "zone_four_milli"
            case zoneFiveMilli = "zone_five_milli"
        }

        /// zone 0–5 的秒数，下标即区间号；缺的区间按 0。
        var seconds: [TimeInterval] {
            [zoneZeroMilli, zoneOneMilli, zoneTwoMilli,
             zoneThreeMilli, zoneFourMilli, zoneFiveMilli]
                .map { TimeInterval($0 ?? 0) / 1000 }
        }
    }

    enum CodingKeys: String, CodingKey {
        case id, start, end, score
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case timezoneOffset = "timezone_offset"
        case sportName = "sport_name"
        case sportID = "sport_id"
        case scoreState = "score_state"
    }

    /// 版本戳取 `updated_at`；文档说必有，万一缺了退到 `created_at`、再退到 `end`（那时来源事后的编辑就看不出来了——实机核对项，
    /// `docs/field-validation.md`）。
    func toRecord() -> WhoopWorkoutRecord {
        WhoopWorkoutRecord(
            workoutID: WorkoutID(id),
            start: start,
            end: end,
            timezoneOffset: TimezoneOffsetParser.seconds(from: timezoneOffset),
            sportName: sportName,
            sportID: sportID,
            scoreState: ScoreState(rawValue: scoreState) ?? .unscorable,
            strain: score?.strain,
            averageHeartRate: score?.averageHeartRate,
            maxHeartRate: score?.maxHeartRate,
            kilojoule: score?.kilojoule,
            percentRecorded: score?.percentRecorded,
            distanceMeter: score?.distanceMeter,
            altitudeGainMeter: score?.altitudeGainMeter,
            altitudeChangeMeter: score?.altitudeChangeMeter,
            zoneDurations: score?.zoneDurations?.seconds ?? [],
            updatedAt: updatedAt ?? createdAt ?? end
        )
    }
}
