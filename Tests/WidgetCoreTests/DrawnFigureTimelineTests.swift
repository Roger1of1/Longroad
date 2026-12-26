import Foundation
import Testing
@testable import WidgetCore

/// How the living widget's timelines renew themselves (`DrawnFigureTimeline`): they never wait for the app, no timer counts much past a day, and
/// a cold start shows one still second.
@Suite("The living widget: its timelines")
struct DrawnFigureTimelineTests {

    private static let now = Date(timeIntervalSince1970: 1_798_300_800 + 12_345)
    private static func after(_ seconds: TimeInterval) -> Date { now.addingTimeInterval(seconds) }

    @Test("the next timeline is asked for within two hours, a placeholder's within one, where his parts end if that is sooner, never `.never` and never in the past")
    func reloadDates() {
        func reload(_ policy: SceneWidgetTimeline.ReloadPolicy, ends: TimeInterval = 86_400, placeholder: Bool = false) -> TimeInterval {
            DrawnFigureTimeline.reloadDate(policy, ends: Self.after(ends), placeholder: placeholder, now: Self.now).timeIntervalSince(Self.now)
        }
        #expect(reload(.never) == 7_200 && reload(.atEnd) == 7_200)
        #expect(reload(.never, placeholder: true) == 3_600)
        #expect(reload(.after(Self.after(1_800))) == 1_800 && reload(.after(Self.after(90_000))) == 7_200)
        #expect(reload(.never, ends: 5_000) == 5_000)
        #expect(reload(.never, ends: -50) == 60 && reload(.after(Self.after(1))) == 60)
    }

    @Test("an entry at each UTC day's start from the first one on, until two days after the last")
    func anchors() {
        let day = Date(timeIntervalSince1970: 1_798_300_800 - 1_798_300_800.truncatingRemainder(dividingBy: 86_400))
        #expect(DrawnFigureTimeline.anchorDates(after: day.addingTimeInterval(5), last: day.addingTimeInterval(80_000))
            == [1, 2].map { day.addingTimeInterval($0 * 86_400) })
        #expect(DrawnFigureTimeline.anchorDates(after: day, last: day.addingTimeInterval(90_000))
            == [1, 2, 3].map { day.addingTimeInterval($0 * 86_400) })
    }

    @Test("the still starts a timeline only when this kind and size had none that moved from this build within a day and a renewal; the moving entry follows a second later unless the next comes sooner")
    func warmUp() {
        let limit: TimeInterval = DrawnFigureTimeline.warmWithin
        func still(_ build: String, _ since: TimeInterval) -> Bool {
            DrawnFigureTimeline.startsStill(last: (build, Self.after(-since)), build: "7", now: Self.now)
        }
        #expect(DrawnFigureTimeline.startsStill(last: nil, build: "7", now: Self.now))
        #expect(!still("7", 60) && !still("7", limit) && still("7", limit + 1))
        #expect(still("6", 60), "an update starts still once")
        #expect(still("7", -5), "a clock set back")
        #expect(DrawnFigureTimeline.movingFrom(first: Self.now, next: nil, now: Self.now) == Self.after(1))
        #expect(DrawnFigureTimeline.movingFrom(first: Self.after(-60), next: Self.after(30), now: Self.now) == Self.after(1))
        #expect(DrawnFigureTimeline.movingFrom(first: Self.now, next: Self.after(1), now: Self.now) == nil)
    }
}
