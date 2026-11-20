import Foundation
import SceneEngine
import Storage
import Synchronization
import Testing
@testable import WidgetCore

/// Smart Stack relevance (WG-1, 1 November 2026): high for scene entries while the morning's new picture is fresh, low for every
/// other entry; the window starts when the widget first draws a new cycle and survives the day's later reloads. Nothing drawn
/// changes.
@Suite("Widget Smart Stack relevance (WG-1)", .serialized)
struct SceneWidgetRelevanceTests {

    private static let high = WidgetCoreConstants.Relevance.freshPictureScore
    private static let low = WidgetCoreConstants.Relevance.otherScore

    private static func scene(at date: Date) -> SceneWidgetEntry {
        SceneWidgetEntry(
            date: date, parameters: Fixture.base(), showsAgeLine: false, focusActive: false, focusTimer: nil, placeholder: nil
        )
    }

    @Test("Inside the window a scene entry scores high to the window's end; after it, and for placeholders, low while it is shown")
    func scoresFollowTheWindow() {
        let window = FreshPictureMark.window(since: Fixture.at(hour: 7.25))
        #expect(window.end == Fixture.at(hour: 9.25))
        let entries: [SceneWidgetEntry] = [
            Self.scene(at: Fixture.at(hour: 7.25)),
            Self.scene(at: Fixture.at(hour: 8)),
            .locked(at: Fixture.at(hour: 8.5)),
            Self.scene(at: Fixture.at(hour: 9.25)),
            .placeholder(.stale, at: Fixture.at(day: 1, hour: 4)),
        ]

        let relevances = SceneWidgetRelevance.relevances(for: entries, freshPicture: window)

        #expect(relevances == [
            SceneWidgetRelevance(score: Self.high, duration: 2 * 3_600),
            SceneWidgetRelevance(score: Self.high, duration: 1.25 * 3_600),
            SceneWidgetRelevance(score: Self.low, duration: 0.75 * 3_600),
            SceneWidgetRelevance(score: Self.low, duration: Fixture.at(day: 1, hour: 4).timeIntervalSince(Fixture.at(hour: 9.25))),
            SceneWidgetRelevance(score: Self.low, duration: 0),
        ])
    }

    @Test("Without a window every entry scores low; the scale keeps the low score above zero")
    func noWindowScoresLow() {
        let entries = [Self.scene(at: Fixture.at(hour: 10)), Self.scene(at: Fixture.at(hour: 12))]
        let relevances = SceneWidgetRelevance.relevances(for: entries, freshPicture: nil)
        #expect(relevances.map(\.score) == [Self.low, Self.low])
        #expect(relevances.map(\.duration) == [TimeInterval(2 * 3_600), 0])
        #expect(Self.low > 0 && Self.high > Self.low)
    }

    @Test("The mark: no window before the widget has drawn any cycle; a new cycle opens one at that moment; the same cycle keeps it")
    func markOpensOnANewCycleOnly() {
        let defaults = Fixture.makeDefaults()
        #expect(FreshPictureMark.since(cycleID: "cycle-1", now: Fixture.at(hour: 15), in: defaults) == nil, "placing the widget")
        #expect(FreshPictureMark.since(cycleID: "cycle-1", now: Fixture.at(hour: 16), in: defaults) == nil)

        let morning = Fixture.at(day: 1, hour: 7.25)
        #expect(FreshPictureMark.since(cycleID: "cycle-2", now: morning, in: defaults) == morning, "the morning settlement")
        #expect(FreshPictureMark.since(cycleID: "cycle-2", now: Fixture.at(day: 1, hour: 8), in: defaults) == morning, "a later reload")

        defaults.set(Data("not json".utf8), forKey: WidgetCoreConstants.Defaults.freshPictureKey)
        #expect(FreshPictureMark.since(cycleID: "cycle-3", now: Fixture.at(day: 2, hour: 7), in: defaults) == nil, "unreadable: none")
    }

    @Test("The loader asks for the row's cycle and attaches the window; the entries are exactly those without it")
    func loaderAttachesTheWindowOnly() async throws {
        let now = Fixture.at(hour: 10.1)
        let snapshot = Fixture.snapshot(weather: [WeatherTransition(at: Fixture.at(hour: 12), weather: .cloudy)])
        let row = try Fixture.row(snapshot)
        let asked = Mutex<[String]>([])
        let since = Fixture.at(hour: 9.5)
        let loader = SceneWidgetLoader(
            gate: { .ready },
            open: { FakeSource(snapshotRow: .success(row)) },
            ageLineFlag: { nil },
            freshPictureSince: { cycleID, _ in
                asked.withLock { $0.append(cycleID) }
                return since
            },
            now: { now },
            calendar: Fixture.calendar
        )

        let timeline = await loader.timeline()

        #expect(asked.withLock { $0 } == [row.cycleID])
        #expect(timeline.freshPicture == FreshPictureMark.window(since: since))
        let plain = SceneWidgetPlanner.timeline(snapshot: snapshot, focus: nil, ageLineFlagUntil: nil, now: now, calendar: Fixture.calendar)
        #expect(timeline.entries == plain.entries && timeline.policy == plain.policy, "relevance changes nothing drawn")
        let relevances = timeline.relevances
        #expect(relevances.count == timeline.entries.count)
        #expect(relevances.first == SceneWidgetRelevance(score: Self.high, duration: Fixture.at(hour: 11.5).timeIntervalSince(now)))
        #expect(relevances.dropFirst().allSatisfy { $0.score == Self.low })
    }

    @Test("A plan that ends inside the timeline keeps the window; its lock entry scores low")
    func planEndCapKeepsTheWindow() {
        let window = FreshPictureMark.window(since: Fixture.at(hour: 7))
        let timeline = SceneWidgetTimeline(
            entries: [Self.scene(at: Fixture.at(hour: 7)), Self.scene(at: Fixture.at(hour: 12))], policy: .atEnd, freshPicture: window
        )
        let capped = timeline.capped(by: .until(endsAt: Fixture.at(hour: 8)))
        #expect(capped.freshPicture == window)
        #expect(capped.entries.map(\.isLocked) == [false, true])
        #expect(capped.relevances.map(\.score) == [Self.high, Self.low])
    }
}
