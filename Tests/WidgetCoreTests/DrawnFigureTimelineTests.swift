import Foundation
import Testing
@testable import WidgetCore

/// How the living widget's timelines renew themselves (`DrawnFigureTimeline`): they never wait for the app, and no timer counts much past a day.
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
}
