import Foundation
import SceneEngine
import Testing
import VitalsCore
@testable import AppPresentation

/// 走动节奏表的「today」（`WalkRhythmToday`）：今天的、坡面不是虚线的画对应的档；锁定、虚线、不是今天都没有。
@Suite("Readouts：走动节奏表的今天 WalkRhythmToday")
struct WalkRhythmTodayTests {

    static func calendar() throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/London"))
        return calendar
    }

    static func date(_ calendar: Calendar, day: Int, hour: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour)))
    }

    @Test("坡与档一一对应，是 SlopeTier(tier:) 的反向")
    func slopeMapsBackToTier() {
        for tier in [StatusTier.go, .steady, .care, .recover] {
            #expect(WalkRhythmToday.statusTier(for: SlopeTier(tier: tier)) == tier)
        }
        #expect(WalkRhythmToday.statusTier(for: .gentle) == .steady)
    }

    @Test("今天早上生成的实线画：给那一档")
    func todaysSolidSceneGivesItsTier() throws {
        let calendar = try Self.calendar()
        let tier = WalkRhythmToday.tier(
            slope: .uphill, isDashed: false, generatedAt: try Self.date(calendar, day: 9, hour: 7), isLocked: false,
            now: try Self.date(calendar, day: 9, hour: 15), calendar: calendar
        )
        #expect(tier == .care)
    }

    @Test("虚线的坡、昨天的画、锁定、没有快照：都没有 today")
    func otherwiseNoToday() throws {
        let calendar = try Self.calendar()
        let now = try Self.date(calendar, day: 9, hour: 15)
        let morning = try Self.date(calendar, day: 9, hour: 7)
        #expect(WalkRhythmToday.tier(slope: .gentle, isDashed: true, generatedAt: morning, isLocked: false, now: now, calendar: calendar) == nil)
        let yesterday = try Self.date(calendar, day: 8, hour: 23)
        #expect(WalkRhythmToday.tier(slope: .flat, isDashed: false, generatedAt: yesterday, isLocked: false, now: now, calendar: calendar) == nil)
        #expect(WalkRhythmToday.tier(slope: .flat, isDashed: false, generatedAt: morning, isLocked: true, now: now, calendar: calendar) == nil)
        #expect(WalkRhythmToday.tier(slope: nil, isDashed: false, generatedAt: nil, isLocked: false, now: now, calendar: calendar) == nil)
    }
}
