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

    /// The latest Monday 00:00 at or before `date`, local under `offset` (the same instant as the device's C1 weekly cutoff in
    /// SceneEngine; `TrialEndToEndTests.adapters` checks it against a stored entry).
    static func weekCutoff(_ date: Date, offset: TimeInterval) -> Date {
        let local = day(date, offset: offset)
        let sinceMonday = ((local - TrialConstants.epochMondayDay) % 7 + 7) % 7
        return start(ofDay: local - sinceMonday, offset: offset)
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
