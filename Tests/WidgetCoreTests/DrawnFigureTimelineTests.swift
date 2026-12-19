import Foundation
import SceneEngine
import Testing
@testable import WidgetCore

/// The drawn-figure widgets' timelines (23 November 2026; Roger, TestFlight 2062.2: the widget black after a few days until the app
/// was opened, and black for several seconds when first put on the Home Screen): never waiting for the app, renewed within hours,
/// an entry at each UTC day's start, the still for the first second of a cold timeline only; and the motion test's 15 fps probe in
/// the bundled table.
@Suite("Drawn figure prototype: its timelines and its probe")
struct DrawnFigureTimelineTests {

    /// 15:30 UTC on 24 November 2026 (07:30 in Seattle).
    private let now = Date(timeIntervalSince1970: 1_795_534_200)
    private let day: TimeInterval = 86_400

    @Test("the next timeline is asked for within three hours (a placeholder within one), never `.never`, never in the past")
    func reloadDates() {
        let timeline = DrawnFigureTimeline.self
        #expect(timeline.reloadDate(.never, lastEntry: nil, placeholder: false, now: now) == now.addingTimeInterval(3 * 3600))
        #expect(timeline.reloadDate(.never, lastEntry: nil, placeholder: true, now: now) == now.addingTimeInterval(3600))
        // The end of a day's entries (the next 04:00) is far: three hours. A sooner end (the half-hour retry) stays.
        let horizon: Date = now.addingTimeInterval(20 * 3600)
        #expect(timeline.reloadDate(.atEnd, lastEntry: horizon, placeholder: false, now: now) == now.addingTimeInterval(3 * 3600))
        let retry: Date = now.addingTimeInterval(1800)
        #expect(timeline.reloadDate(.after(retry), lastEntry: nil, placeholder: true, now: now) == retry)
        #expect(timeline.reloadDate(.atEnd, lastEntry: now.addingTimeInterval(600), placeholder: false, now: now) == now.addingTimeInterval(600))
        // A date in the past or this instant waits a minute.
        #expect(timeline.reloadDate(.after(now.addingTimeInterval(-60)), lastEntry: nil, placeholder: false, now: now) == now.addingTimeInterval(60))
        #expect(timeline.reloadDate(.atEnd, lastEntry: now, placeholder: false, now: now) == now.addingTimeInterval(60))
    }

    @Test("an entry at each UTC day's start after the first entry and up to two days after the last, none where an entry is already; no entry's lanes count past a day and a minute")
    func anchors() {
        let midnight: Date = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / day).rounded(.down) * day)
        let anchors: [Date] = DrawnFigureTimeline.anchorDates(for: [now])
        #expect(anchors == [midnight.addingTimeInterval(day), midnight.addingTimeInterval(2 * day)])
        let tomorrow: Date = midnight.addingTimeInterval(day)
        #expect(DrawnFigureTimeline.anchorDates(for: [now, tomorrow, tomorrow.addingTimeInterval(3600)]) ==
                [midnight.addingTimeInterval(2 * day), midnight.addingTimeInterval(3 * day)])
        #expect(DrawnFigureTimeline.anchorDates(for: []).isEmpty)
        // Each entry's lanes, until the next one: at most a day and a minute of counting.
        let dates: [Date] = ([now] + anchors).sorted()
        for (entry, next) in zip(dates, dates.dropFirst()) {
            #expect(DrawnFigureTimeline.countedSeconds(entry: entry, at: next) <= day + 60)
        }
        #expect(DrawnFigureTimeline.countedSeconds(entry: now, at: now) == now.timeIntervalSince(midnight) + 60)
    }

    @Test("a placeholder that waited for the app (`.never`) asks again within the hour and carries its anchors; a scene's day keeps its entries and asks within three hours")
    func renewedSceneTimeline() {
        let stale = SceneWidgetTimeline(entries: [.placeholder(.stale, at: now)], policy: .never)
        let renewed = stale.renewedForDrawnFigure(now: now)
        #expect(renewed.policy == .after(now.addingTimeInterval(DrawnFigureTimeline.placeholderRetry)))
        #expect(renewed.entries.count == 3)
        #expect(renewed.entries.allSatisfy { $0.placeholder == .stale })
        #expect(renewed.entries.dropFirst().map(\.date) == DrawnFigureTimeline.anchorDates(for: [now]))
        let offsets: [TimeInterval] = [0, 3600, 10 * 3600, 20 * 3600]
        let entries: [SceneWidgetEntry] = offsets.map { offset in
            SceneWidgetEntry.gallery(at: now.addingTimeInterval(offset))
        }
        let daily = SceneWidgetTimeline(entries: entries, policy: .atEnd).renewedForDrawnFigure(now: now)
        #expect(daily.policy == .after(now.addingTimeInterval(DrawnFigureTimeline.renewal)))
        #expect(entries.allSatisfy { daily.entries.contains($0) }, "the scene's entries stay")
        #expect(daily.entries.map(\.date) == daily.entries.map(\.date).sorted())
        // 16:30 UTC to 01:30 crosses midnight: an anchor there, a copy of the 16:30 entry; and two after the last (11:30).
        let midnight = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / day).rounded(.down) * day + day)
        let anchor: SceneWidgetEntry? = daily.entries.first { $0.date == midnight }
        #expect(anchor != nil && anchor?.parameters == entries[1].parameters && anchor?.showsAgeLine == false)
        #expect(daily.entries.count == entries.count + 3)
    }

    @Test("the still starts a timeline only when this kind and size had no moving timeline from this build within a day and a renewal; the moving entry follows a second later unless the next entry comes sooner")
    func warmUp() {
        let timeline = DrawnFigureTimeline.self
        #expect(timeline.startsStill(lastBuild: nil, lastDate: nil, build: "2070", now: now))
        #expect(timeline.startsStill(lastBuild: "2062", lastDate: now.addingTimeInterval(-60), build: "2070", now: now), "an update")
        #expect(!timeline.startsStill(lastBuild: "2070", lastDate: now.addingTimeInterval(-3 * 3600), build: "2070", now: now), "a renewal")
        #expect(!timeline.startsStill(lastBuild: "2070", lastDate: now.addingTimeInterval(-26 * 3600), build: "2070", now: now))
        #expect(timeline.startsStill(lastBuild: "2070", lastDate: now.addingTimeInterval(-28 * 3600), build: "2070", now: now))
        #expect(timeline.startsStill(lastBuild: "2070", lastDate: now.addingTimeInterval(60), build: "2070", now: now), "a clock set back")
        #expect(timeline.movingFrom(first: now, next: nil, now: now) == now.addingTimeInterval(timeline.warmUp))
        #expect(timeline.movingFrom(first: now, next: now.addingTimeInterval(0.5), now: now) == nil)
        #expect(timeline.movingFrom(first: now.addingTimeInterval(-2), next: now.addingTimeInterval(3600), now: now)
                == now.addingTimeInterval(timeline.warmUp))
        #expect(timeline.warmUp == 1, "one second since 27 November 2026 (8 s before): the still is the clip's first frame")
        // The moving copy draws what the first entry draws, the lanes from the same reference (the same UTC day).
        let first = SceneWidgetEntry.gallery(at: now)
        let moving = first.copy(at: now.addingTimeInterval(timeline.warmUp))
        #expect(moving.parameters == first.parameters && moving.placeholder == first.placeholder)
        #expect(DrawnFigureSequenceLanes.reference(for: moving.date) == DrawnFigureSequenceLanes.reference(for: first.date))
    }

    @Test("a table's probes: the 15 fps seated loop, 30 relay lanes, its own fonts and the loops' pulse; a table without probes plays as before; a probe that cannot be read is left out and named")
    func probes() throws {
        let root: URL = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let folder: URL = root.appendingPathComponent("Widget/DrawnFigure")
        let table = try DrawnFigureLoops.decode(Data(contentsOf: folder.appendingPathComponent("drawn-loops.json")))
        let probe = try #require(table.probe(.seated15), "no usable seated15 probe")
        let seated = try #require(table.loop(.seated))
        #expect(probe.fps == 15 && probe.seconds == 2 && probe.lanes == 30 && probe.frames == 30)
        #expect(probe.fonts == (0..<30).map { "LRDrawnProbeSeated\($0)-Regular" })
        #expect(probe.pulseFont == seated.pulseFont)
        #expect(probe.widthPx == seated.widthPx && probe.heightPx == seated.heightPx && probe.originPx == seated.originPx)
        #expect(DrawnFigureSequenceLanes.isPlayable(fps: probe.fps, seconds: probe.seconds))
        #expect(abs(DrawnFigureSequenceLanes.lagTolerance(fps: probe.fps) - 1.0 / 15) < 1e-12, "67 ms")
        for file in probe.files {
            #expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent(file).path), "\(file)")
        }
        #expect(table.availability(.seated15) { _ in true } == .ready)
        #expect(table.unreadable.isEmpty)
        let json = #"{"format": "longroad-drawn-loops", "version": 2, "loops": {}, "probes": {"seated15": {"fps": 15}}}"#
        let broken = try DrawnFigureLoops.decode(Data(json.utf8))
        #expect(broken.probe(.seated15) == nil && broken.unreadable == ["probes.seated15"])
        let old = try DrawnFigureLoops.decode(Data(#"{"format": "longroad-drawn-loops", "version": 2, "loops": {}}"#.utf8))
        #expect(old.probes == nil && old.probe(.seated15) == nil && old.availability(.seated15) { _ in true } == .notInTable)
    }
}
