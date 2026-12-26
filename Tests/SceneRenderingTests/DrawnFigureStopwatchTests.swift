import Foundation
import Testing
@testable import SceneRendering

/// The drawn widgets' stopwatch (27 November 2026, `DrawnFigureStopwatch`; Roger, TestFlight 2171.2: the drawn widgets stood
/// still a long, unpredictable while after he added them, and nobody had measured why on a phone): the record's encoding, what
/// it refuses and keeps, its trimming, the milliseconds, and how a widget's latest start is read out of it (its steps' times
/// from the first, the gallery left out when it was browsed a while, a late moving entry kept, another widget's events apart);
/// since 28 November 2026 a drawn entry's pack where it was picked in the beta Settings (`Event.clip`). Foundation only, so it
/// runs on Linux (tools/linux-check/Package.swift.linux).
@Suite("Drawn widgets' stopwatch: the record and a start read out of it")
struct DrawnFigureStopwatchTests {

    typealias Stopwatch = DrawnFigureStopwatch
    typealias Event = DrawnFigureStopwatch.Event

    /// 03:40 UTC on 28 November 2026 (19:40 on the 27th in Seattle).
    private let t0 = Date(timeIntervalSince1970: 1_795_838_400)
    private let prototype = "com.example.widget.drawn"
    private let motionTest = "com.example.widget.test"

    private func at(_ milliseconds: Double) -> Date {
        t0.addingTimeInterval(milliseconds / 1000)
    }

    @Test("the record round-trips through its bytes, every field; nothing, garbage, another format or a later version read as an empty record; an event a later build adds is left out, the others kept")
    func encoding() throws {
        let events: [Event] = [
            .launch(build: "2171", at: t0),
            .placeholder(widget: prototype, size: "small", build: "2171", started: at(10), at: at(12.4)),
            .snapshot(widget: prototype, size: "medium", gallery: true, build: "2171", started: at(20), at: at(45)),
            .timeline(widget: prototype, size: "small", entries: 4, startsStill: true, build: "2171", started: at(50), at: at(53)),
            .rendered(widget: prototype, size: "small", picture: .firstFrame, startsStill: true, build: "2171", entry: at(53), at: at(70)),
            .rendered(widget: prototype, size: "small", picture: .moving, startsStill: false, build: "2171", entry: at(1053), at: at(800)),
        ]
        let record = Stopwatch.Record(events: events)
        let data = try #require(record.encoded())
        let read = Stopwatch.Record.decoded(data)
        #expect(read == record)
        #expect(read.format == "longroad-widget-start-times" && read.version == 1)
        #expect(read.events[1].tookMs == 2 && read.events[2].tookMs == 25 && read.events[2].gallery == true)
        #expect(read.events[3].entries == 4 && read.events[3].startsStill == true && read.events[3].tookMs == 3)
        #expect(read.events[4].lateMs == 17 && read.events[4].picture == .firstFrame)
        #expect(read.events[5].lateMs == -253, "drawn before its date")
        #expect(read.events[0].widget == nil && read.events[0].size == nil && read.events[0].tookMs == nil)
        // Only what the stopwatch is: the keys of the file, nothing else.
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(object.keys) == ["format", "version", "events"])
        let keys: Set<String> = Set(try #require(object["events"] as? [[String: Any]]).flatMap(\.keys))
        #expect(keys.isSubset(of: [
            "kind", "widget", "size", "build", "at", "tookMs", "entries", "startsStill", "gallery", "picture", "lateMs", "clip",
        ]), "\(keys.sorted())")
        #expect(!keys.contains("clip"), "no event here was a pack picked in Settings")

        #expect(Stopwatch.Record.decoded(nil) == Stopwatch.Record())
        #expect(Stopwatch.Record.decoded(Data("not json".utf8)).events.isEmpty)
        #expect(Stopwatch.Record.decoded(Data(#"{"format": "other", "version": 1, "events": []}"#.utf8)) == Stopwatch.Record())
        let later = #"{"format": "longroad-widget-start-times", "version": 2, "events": [{"kind": "launch", "build": "1", "at": 1}]}"#
        #expect(Stopwatch.Record.decoded(Data(later.utf8)).events.isEmpty)
        let mixed = #"{"format": "longroad-widget-start-times", "version": 1, "events": [{"kind": "launch", "build": "1", "at": 1}, {"kind": "teleport", "build": "1", "at": 2}, {"kind": "placeholder", "widget": "w", "size": "small", "build": "1", "at": 3}]}"#
        let lenient = Stopwatch.Record.decoded(Data(mixed.utf8))
        #expect(lenient.events.map(\.kind) == [.launch, .placeholder])
    }

    @Test("a drawn entry names its clip only where it was a pack picked in the beta Settings (28 November 2026): kept through the bytes, the first frame's and the moving entry's alike, no key at all for the day's own choice; a record written before, with no clip, reads as none")
    func pickedClip() throws {
        let events: [Event] = [
            .rendered(
                widget: prototype, size: "small", picture: .firstFrame, startsStill: true, build: "2172", entry: at(0), at: at(9),
                clip: "middle.walk"
            ),
            .rendered(
                widget: prototype, size: "small", picture: .moving, startsStill: false, build: "2172", entry: at(1000), at: at(1400),
                clip: "middle.walk"
            ),
            .rendered(widget: prototype, size: "small", picture: .moving, startsStill: false, build: "2172", entry: at(2000), at: at(2100)),
        ]
        let record = Stopwatch.Record(events: events)
        let data = try #require(record.encoded())
        let read = Stopwatch.Record.decoded(data)
        #expect(read == record)
        #expect(read.events.map(\.clip) == ["middle.walk", "middle.walk", nil])
        #expect(read.events.map(\.picture) == [.firstFrame, .moving, .moving])
        // The day's own choice writes no key at all: the file holds `clip` only where a pack was picked.
        let written = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let rows = try #require(written["events"] as? [[String: Any]])
        #expect(rows.map { $0["clip"] as? String } == ["middle.walk", "middle.walk", nil])
        #expect(!rows[2].keys.contains("clip"))
        for kind in [Event.launch(build: "1", at: t0), .placeholder(widget: prototype, size: "small", build: "1", started: t0, at: at(1))] {
            #expect(kind.clip == nil)
        }
        let before = #"{"format": "longroad-widget-start-times", "version": 1, "events": [{"kind": "rendered", "widget": "w", "size": "small", "build": "2171", "at": 5, "startsStill": true, "picture": "firstFrame", "lateMs": 3}]}"#
        let old = Stopwatch.Record.decoded(Data(before.utf8))
        #expect(old.events.count == 1 && old.events[0].clip == nil && old.events[0].picture == .firstFrame)
        #expect(Stopwatch.version == 1, "an optional field added: the same version reads both")
        // A picked pack's entries are read into the widget's start like any other.
        let timeline: Event = .timeline(
            widget: prototype, size: "small", entries: 4, startsStill: true, build: "2172", started: at(-5), at: at(-1)
        )
        let start = try #require(Stopwatch.latestStart(of: prototype, in: [timeline] + events))
        #expect(start.steps.compactMap(\.event.clip) == ["middle.walk", "middle.walk"])
    }

    @Test("the record keeps the latest sixty events, oldest first, the added ones at the end")
    func trimming() {
        var record = Stopwatch.Record()
        for index in 0..<75 {
            record = record.appending([.launch(build: "\(index)", at: at(Double(index)))])
        }
        #expect(record.events.count == Stopwatch.limit && Stopwatch.limit == 60)
        #expect(record.events.first?.build == "15" && record.events.last?.build == "74")
        let two = record.appending([.launch(build: "a", at: at(100)), .launch(build: "b", at: at(101))], limit: 3)
        #expect(two.events.map(\.build) == ["74", "a", "b"])
        #expect(Stopwatch.Record().appending([.launch(build: "x", at: t0)], limit: 0).events.count == 1, "at least one")
    }

    @Test("milliseconds round, and a time that is not a number is none; an entry drawn more than a minute ahead of its date is not recorded")
    func milliseconds() {
        #expect(Stopwatch.milliseconds(0.0124) == 12 && Stopwatch.milliseconds(0.0125) == 13 && Stopwatch.milliseconds(-0.0016) == -2)
        #expect(Stopwatch.milliseconds(.nan) == 0 && Stopwatch.milliseconds(.infinity) == 0)
        #expect(Stopwatch.milliseconds(1e20) == 1_000_000_000_000)
        #expect(Stopwatch.recordsRender(late: 0) && Stopwatch.recordsRender(late: 30) && Stopwatch.recordsRender(late: -60))
        #expect(!Stopwatch.recordsRender(late: -61) && !Stopwatch.recordsRender(late: -86_400) && !Stopwatch.recordsRender(late: .nan))
    }

    @Test("an add right after the gallery opened: one sequence from the extension's launch, each step's time from it, the build its own")
    func addSoonAfterLaunch() throws {
        let events: [Event] = [
            .launch(build: "2171", at: t0),
            .snapshot(widget: prototype, size: "small", gallery: true, build: "2171", started: at(300), at: at(340)),
            .placeholder(widget: prototype, size: "small", build: "2171", started: at(4000), at: at(4003)),
            .timeline(widget: prototype, size: "small", entries: 5, startsStill: true, build: "2171", started: at(4005), at: at(4060)),
            .rendered(widget: prototype, size: "small", picture: .firstFrame, startsStill: true, build: "2171", entry: at(4005), at: at(4100)),
            .rendered(widget: prototype, size: "small", picture: .moving, startsStill: false, build: "2171", entry: at(5005), at: at(5030)),
        ]
        let start = try #require(Stopwatch.latestStart(of: prototype, in: events))
        #expect(start.steps.map(\.sinceStart) == [0, 340, 4003, 4060, 4100, 5030])
        #expect(start.steps.map(\.event.kind) == [.launch, .snapshot, .placeholder, .timeline, .rendered, .rendered])
        #expect(start.build == "2171" && start.isStart && start.widget == prototype)
        #expect(Stopwatch.sequences(of: prototype, in: events).count == 1)
    }

    @Test("an add after the gallery was browsed a while: the add is its own sequence from its first request; a moving entry drawn half a minute late stays in it")
    func addAfterBrowsing() throws {
        let events: [Event] = [
            .launch(build: "2171", at: t0),
            .snapshot(widget: prototype, size: "small", gallery: true, build: "2171", started: at(300), at: at(340)),
            .placeholder(widget: prototype, size: "small", build: "2171", started: at(25_000), at: at(25_002)),
            .timeline(widget: prototype, size: "small", entries: 5, startsStill: true, build: "2171", started: at(25_004), at: at(25_050)),
            .rendered(widget: prototype, size: "small", picture: .firstFrame, startsStill: true, build: "2171", entry: at(25_004), at: at(25_080)),
            .rendered(widget: prototype, size: "small", picture: .moving, startsStill: false, build: "2171", entry: at(26_004), at: at(56_004)),
        ]
        let all = Stopwatch.sequences(of: prototype, in: events)
        #expect(all.count == 2)
        #expect(all[0].steps.map(\.event.kind) == [.launch, .snapshot])
        let start = try #require(Stopwatch.latestStart(of: prototype, in: events))
        #expect(start.steps.map(\.sinceStart) == [0, 48, 78, 31_002])
        #expect(start.steps.last?.event.lateMs == 30_000)
    }

    @Test("two widgets apart: each its own steps with the launch they share; a launch for another widget alone is no sequence of this one's; the widgets in the order they first came")
    func twoWidgets() throws {
        let events: [Event] = [
            .launch(build: "2171", at: t0),
            .placeholder(widget: motionTest, size: "medium", build: "2171", started: at(10), at: at(11)),
            .placeholder(widget: prototype, size: "small", build: "2171", started: at(12), at: at(13)),
            .timeline(widget: motionTest, size: "medium", entries: 4, startsStill: true, build: "2171", started: at(14), at: at(20)),
            .timeline(widget: prototype, size: "small", entries: 6, startsStill: true, build: "2171", started: at(15), at: at(90)),
            .launch(build: "2171", at: at(600_000)),
            .timeline(widget: motionTest, size: "medium", entries: 3, startsStill: false, build: "2171", started: at(600_010), at: at(600_015)),
        ]
        #expect(Stopwatch.widgets(in: events) == [motionTest, prototype])
        let proto = try #require(Stopwatch.latestStart(of: prototype, in: events))
        #expect(proto.steps.map(\.event.kind) == [.launch, .placeholder, .timeline])
        #expect(proto.steps.map(\.sinceStart) == [0, 13, 90])
        #expect(Stopwatch.sequences(of: prototype, in: events).count == 1, "the second launch was the motion test's alone")
        let test = try #require(Stopwatch.latestStart(of: motionTest, in: events))
        #expect(test.steps.map(\.sinceStart) == [0, 15], "a restart: the launch, then a timeline that moves at once")
        #expect(test.isStart)
        #expect(Stopwatch.latestStart(of: "com.example.none", in: events) == nil)
    }

    @Test("a renewal hours later in the same process is a sequence of its own and no start: the latest start stays the add; a record of renewals alone shows the latest of them")
    func renewalIsNoStart() throws {
        let add: [Event] = [
            .placeholder(widget: prototype, size: "small", build: "2171", started: at(0), at: at(2)),
            .timeline(widget: prototype, size: "small", entries: 5, startsStill: true, build: "2171", started: at(3), at: at(40)),
            .rendered(widget: prototype, size: "small", picture: .moving, startsStill: false, build: "2171", entry: at(1003), at: at(1100)),
        ]
        let renewal: [Event] = [
            .timeline(widget: prototype, size: "small", entries: 3, startsStill: false, build: "2171", started: at(10_800_000), at: at(10_800_030)),
            .rendered(widget: prototype, size: "small", picture: .moving, startsStill: false, build: "2171", entry: at(10_800_000), at: at(10_800_050)),
        ]
        let start = try #require(Stopwatch.latestStart(of: prototype, in: add + renewal))
        #expect(start.steps.first?.event.kind == .placeholder && start.steps.count == 3)
        #expect(Stopwatch.sequences(of: prototype, in: add + renewal).count == 2)
        let alone = try #require(Stopwatch.latestStart(of: prototype, in: renewal))
        #expect(!alone.isStart && alone.steps.map(\.sinceStart) == [0, 20])
    }

    @Test("a touch on him is a sequence of its own, from the finger to the first picture that answers it, with the launch it caused, and never a start; the next touch begins the next one")
    func touches() throws {
        let add: [Event] = [
            .placeholder(widget: prototype, size: "small", build: "2171", started: at(0), at: at(2)),
            .timeline(widget: prototype, size: "small", entries: 5, startsStill: true, build: "2171", started: at(3), at: at(40)),
        ]
        // Half a second and three seconds after the last event, so within the gap that parts a renewal from what was before it.
        let first: [Event] = [
            .touch(widget: prototype, size: "small", build: "2171", at: at(500)),
            .timeline(widget: prototype, size: "small", entries: 3, startsStill: false, build: "2171", started: at(520), at: at(560)),
            .rendered(widget: prototype, size: "small", picture: .moving, startsStill: false, build: "2171", entry: at(560), at: at(640)),
        ]
        let second: [Event] = [
            .touch(widget: prototype, size: "small", build: "2171", at: at(3_640)),
            .timeline(widget: prototype, size: "small", entries: 3, startsStill: false, build: "2171", started: at(3_650), at: at(3_700)),
        ]
        let touches = Stopwatch.sequences(of: prototype, in: add + first + second).filter(\.isTouch)
        #expect(touches.map { $0.steps.map(\.sinceStart) } == [[0, 60, 140], [0, 60]])
        #expect(touches.allSatisfy { !$0.isStart })
        #expect(Stopwatch.latestTouch(of: prototype, in: add + first + second) == touches.last)
        #expect(Stopwatch.latestStart(of: prototype, in: add + first + second)?.steps.first?.event.kind == .placeholder)
        #expect(Stopwatch.latestTouch(of: prototype, in: add) == nil && Stopwatch.latestTouch(of: motionTest, in: first) == nil)
        // The system had ended the extension: the touch started it.
        let cold = try #require(Stopwatch.latestTouch(of: prototype, in: [.launch(build: "2171", at: at(300))] + first))
        #expect(cold.steps.map(\.event.kind) == [.launch, .touch, .timeline, .rendered] && !cold.isStart)
        let data = try #require(Stopwatch.Record(events: first).encoded())
        #expect(Stopwatch.Record.decoded(data).events == first)
    }

    @Test("an event recorded a moment out of order (two threads) is read in time order; two at the same time keep the record's order")
    func timeOrder() throws {
        let events: [Event] = [
            .launch(build: "2171", at: t0),
            .timeline(widget: prototype, size: "small", entries: 5, startsStill: true, build: "2171", started: at(5), at: at(30)),
            .placeholder(widget: prototype, size: "small", build: "2171", started: at(20), at: at(21)),
            .placeholder(widget: prototype, size: "medium", build: "2171", started: at(20), at: at(21)),
        ]
        let start = try #require(Stopwatch.latestStart(of: prototype, in: events))
        #expect(start.steps.map(\.event.kind) == [.launch, .placeholder, .placeholder, .timeline])
        #expect(start.steps.map(\.event.size) == [nil, "small", "medium", "small"])
    }
}
