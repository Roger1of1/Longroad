import Foundation

/// Fixed-offset calendar arithmetic (no `Calendar`, no time-zone database): local day numbers, clock slots, the weekly cutoff and
/// timestamps for reports. Every date in the analysis carries its own fixed UTC offset.
enum TrialCalendar {

    static let secondsPerDay: TimeInterval = 86_400

    /// Days since 1970-01-01 of `date`'s local day under the fixed offset.
    static func day(_ date: Date, offset: TimeInterval) -> Int {
        Int(((date.timeIntervalSince1970 + offset) / secondsPerDay).rounded(.down))
    }

    /// The first instant of local day `day` under `offset`.
    static func start(ofDay day: Int, offset: TimeInterval) -> Date {
        Date(timeIntervalSince1970: Double(day) * secondsPerDay - offset)
    }

    /// The latest Monday 00:00 at or before `date`, local under `offset` (the device's C1 weekly cutoff in SceneEngine under a
    /// fixed offset; `TrialEndToEndTests.adapters` checks it against a stored entry). The device takes the cutoff in its zone, so
    /// in a week with a daylight-saving change a stored cutoff can differ from this by the shift; the analysis reads the stored one
    /// by offline recomputation's acceptance rule (`TrialRecord.estimationCutoff`).
    static func weekCutoff(_ date: Date, offset: TimeInterval) -> Date {
        let local = day(date, offset: offset)
        let sinceMonday = ((local - TrialConstants.epochMondayDay) % 7 + 7) % 7
        return start(ofDay: local - sinceMonday, offset: offset)
    }

    /// The week of `date` under `offset`: 0 is the week of Monday 1970-01-05.
    static func week(_ date: Date, offset: TimeInterval) -> Int {
        weekOfDay(day(date, offset: offset))
    }

    /// The week a stored weekly cutoff opens, read under a record's issue-time `offset`: the week of the local midnight nearest to
    /// it. A stored cutoff is Monday 00:00 in the device's zone; under the issue-time offset that is Monday 00:00, or a daylight-
    /// saving shift (one or two hours) off it when the week holds a change, or a record written with candidate version 1.0.0 (which
    /// took the cutoff under the issue-time offset) on the far side of one. The nearest midnight is that Monday in every case, and
    /// after a flight the new zone's Monday 00:00 is Monday 00:00 under the new offset too.
    static func week(ofCutoff cutoff: Date, offset: TimeInterval) -> Int {
        weekOfDay(Int(((cutoff.timeIntervalSince1970 + offset) / secondsPerDay).rounded()))
    }

    private static func weekOfDay(_ day: Int) -> Int {
        let sinceEpochMonday = day - TrialConstants.epochMondayDay
        return sinceEpochMonday >= 0 ? sinceEpochMonday / 7 : -((-sinceEpochMonday + 6) / 7)
    }

    enum Slot: Int, CaseIterable, Comparable {
        case morning, afternoon, evening

        var name: String {
            switch self {
            case .morning: "before 12:00"
            case .afternoon: "12:00–18:00"
            case .evening: "after 18:00"
            }
        }

        static func < (lhs: Slot, rhs: Slot) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// The clock slot of `date` (`FeelCheckInRules.slot`: before 12:00, 12:00–18:00, after 18:00).
    static func slot(_ date: Date, offset: TimeInterval) -> Slot {
        var seconds = (date.timeIntervalSince1970 + offset).truncatingRemainder(dividingBy: secondsPerDay)
        if seconds < 0 { seconds += secondsPerDay }
        let hour = Int((seconds / 3_600).rounded(.down))
        if hour < TrialConstants.morningEndsHour { return .morning }
        if hour < TrialConstants.afternoonEndsHour { return .afternoon }
        return .evening
    }

    /// "2026-11-02" for local day `day`.
    static func dateText(day: Int) -> String {
        let (year, month, dayOfMonth) = civil(day)
        return "\(year)-\(twoDigits(month))-\(twoDigits(dayOfMonth))"
    }

    /// "2026-11-02 09:30 UTC" (reports print instants in UTC, so they do not depend on the machine's zone).
    static func timestamp(_ date: Date) -> String {
        let seconds = Int(date.timeIntervalSince1970.rounded(.down))
        let dayNumber = Int((Double(seconds) / secondsPerDay).rounded(.down))
        let inDay = seconds - dayNumber * 86_400
        return "\(dateText(day: dayNumber)) \(twoDigits(inDay / 3_600)):\(twoDigits(inDay % 3_600 / 60)) UTC"
    }

    private static func twoDigits(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }

    /// Days since 1970-01-01 → (year, month, day) in the proleptic Gregorian calendar (Hinnant's civil_from_days).
    private static func civil(_ days: Int) -> (Int, Int, Int) {
        let z = days + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let dayOfEra = z - era * 146_097
        let yearOfEra = (dayOfEra - dayOfEra / 1_460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let monthPrime = (5 * dayOfYear + 2) / 153
        let day = dayOfYear - (153 * monthPrime + 2) / 5 + 1
        let month = monthPrime < 10 ? monthPrime + 3 : monthPrime - 9
        return (yearOfEra + era * 400 + (month <= 2 ? 1 : 0), month, day)
    }
}
