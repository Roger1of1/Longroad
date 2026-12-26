import Foundation
import Testing
import VitalsCore
@testable import WidgetCore

@Suite struct DrawnFigureProgrammeTests {
    @Test func look() throws {
        let data = try Data(contentsOf: URL(fileURLWithPath: "/tmp/claude-0/s/738872949850/scratchpad/lanes/living-widget/run-base/drawn-clips.json"))
        let table = try DrawnFigureClips(json: data)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let programme = DrawnFigureProgramme(clips: table, calendar: calendar)
        let begin = calendar.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 7))!
        let clock = Date()
        for age in FigureAgeLevel.allCases {
            for tired in [false, true] {
                let now = DrawnFigureMinute.tenths(at: begin)
                let moments = [
                    DrawnFigureProgramme.Moment(at: now, mood: DrawnFigureMood(age: age, posture: .walk, isTired: tired)),
                    DrawnFigureProgramme.Moment(at: now + 13 * 36_000, mood: DrawnFigureMood(age: age, posture: .seat, isTired: tired)),
                    DrawnFigureProgramme.Moment(at: now + 16 * 36_000, mood: DrawnFigureMood(age: age, posture: .sleep, isTired: tired)),
                ]
                let course = programme.course(from: now, until: now + 18 * 36_000, moments: moments, atMost: 400)
                print("PRINT \(age) tired \(tired): \(course.parts.count) parts, blinks \(programme.blinks(age, .stand)) \(programme.blinks(age, .seat))")
                for part in course.parts {
                    let minutes = Double(part.at - now) / 600
                    let what = part.minute.stretches.compactMap { $0.act.map { "\($0.rawValue)" } ?? "\($0.posture.rawValue)(\($0.frames))" }
                        .filter { !$0.contains("link") }.joined(separator: " ")
                    print("PRINT   \(String(format: "%7.2f", minutes)) texts \(part.minute.texts) MB \(part.minute.bytes / 1_000_000) \(what)")
                }
            }
        }
        print("PRINT took \(Date().timeIntervalSince(clock))")
    }
}
