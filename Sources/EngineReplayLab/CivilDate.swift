import Foundation

/// 本地日历日的分量（只在实验室里用；引擎的日历运算不经这里）。
struct CivilDate: Sendable, Equatable {
    let year: Int
    let month: Int
    let day: Int
    /// 年内第几天，1 起。
    let yearDay: Int
    /// 0 = 周一 … 6 = 周日（1970-01-01 是周四）。
    let weekday: Int

    init(dayNumber: Int, calendar: Calendar) {
        let date = Date(timeIntervalSince1970: TimeInterval(dayNumber) * 86_400)
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        year = components.year ?? 1970
        month = components.month ?? 1
        day = components.day ?? 1
        yearDay = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        weekday = ((dayNumber + 3) % 7 + 7) % 7
    }

    /// 12-20…01-02 的年末假期。
    var isYearEndHoliday: Bool {
        (month == 12 && day >= 20) || (month == 1 && day <= 2)
    }

    /// 北半球夏令时的近似窗：03-25 起、10-28 前。
    var isNorthernDST: Bool {
        let key = month * 100 + day
        return key >= 325 && key < 1028
    }
}

/// 每年一段暑假（年内日的闭区间）。
struct VacationCalendar: Sendable {
    let spans: [Int: ClosedRange<Int>]

    func contains(_ yearDay: Int, year: Int) -> Bool {
        spans[year]?.contains(yearDay) ?? false
    }
}
