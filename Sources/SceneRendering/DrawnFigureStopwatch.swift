import Foundation

/// The drawn widgets' stopwatch (27 November 2026; Roger, TestFlight 2171.2 on his iPhone 17 Pro: after he added the two drawn
/// widgets both stood still for a long, unpredictable while before they moved, and nobody had measured why on a phone). The
/// Internal build's widget extension keeps a short record of its first moments in each launch: when its code first ran, each
/// placeholder, snapshot and timeline a drawn widget was asked for (with how long the provider took), and each entry it drew
/// (once per entry), whether the still-first entry or a moving one and how late against the entry's date. That app's Settings
/// show each drawn widget's latest start from it ("Widget start times (beta)"): every step's time since the
/// first, in milliseconds, and the build. No cable, no Console.
///
/// Only event kinds, the widget's kind and size, the build and times: never health data, nothing the person entered, no state
/// word (the diagnostic line, which names the day's state, is not in it). Since 28 November 2026 a drawn entry also names its
/// clip where the person picked it in the beta Settings' clip preview (a drawn pack, `middle.walk`; `Event.clip`): a setting of
/// the beta build's, never the day's own choice, which would name the day's age and state. Times are the process's own clock
/// (`Date()`), stored in the record; no file date is read (a required-reason API, the privacy manifests). Pure: the record's
/// model, its encoding, its trimming and how a start is read out of it. The file is the targets' (`DrawnFigureStopwatchLog` in
/// Widget/DrawnFigure/DrawnFigureWidget.swift writes it into the App Group container, App/Home/DrawnFigure.swift reads and
/// deletes it): the writer and the page are the Internal build's alone since 25 December 2026, every build deletes the file, and this
/// arithmetic is in every build, elsewhere unreachable. Here, not in WidgetCore, because the app links SceneRendering and not WidgetCore
/// (docs/architecture.md), as `FigureAgeOverride` is. Foundation only, built and tested on Linux.
public enum DrawnFigureStopwatch {
    public static let format = "longroad-widget-start-times"
    public static let version = 1
    /// The most events the record keeps; the oldest go first (two widgets in two sizes, each a placeholder, a timeline and a
    /// few entries drawn, fit a few times over).
    public static let limit = 60
    /// A request (placeholder, snapshot, timeline) that comes more than this after the widget's previous event starts a new
    /// sequence: the gallery browsed a while before Add Widget, a renewal hours later. A drawn entry never starts one, however
    /// late it comes: a moving entry drawn late is what the stopwatch is for.
    public static let sequenceGap: TimeInterval = 10
    /// An entry drawn more than this before its date is left out of the record (WidgetKit making a timeline's later entries
    /// ahead: the next UTC day's anchors, the day's light moments), so they do not push the start out of it.
    public static let earliestRecordedRender: TimeInterval = 60

    /// What happened.
    public enum Kind: String, Codable, Sendable, CaseIterable {
        /// The extension's code first ran in this process (the widget bundle was made): written with the process's first
        /// drawn-widget event, so a launch for another widget alone leaves nothing.
        case launch
        case placeholder
        case snapshot
        case timeline
        /// An entry's view was made: WidgetKit runs it in the extension when it archives the entry, once per entry recorded.
        case rendered
        /// A finger touched him (26 December 2026): the touch's intent ran. The timeline that answers it and its first drawn entry follow.
        case touch
    }

    /// What a drawn entry showed.
    public enum Picture: String, Codable, Sendable, CaseIterable {
        /// The picture he then goes on from, a plain text and no timers (WidgetCore's `DrawnFigureMotion.Still.startingUp`).
        case firstFrame
        /// A still: the drawing's still where the first frame could not be drawn, or the still the environment asks for (the
        /// kill switch, Reduce Motion, Always-On).
        case still
        /// The clip, moving.
        case moving
    }

    /// One thing the extension did.
    public struct Event: Codable, Sendable, Equatable {
        public var kind: Kind
        /// The widget's kind (WidgetKit's); nil for a launch.
        public var widget: String?
        /// The widget's size: "small", "medium" or "other"; nil for a launch.
        public var size: String?
        /// The extension's build (`CFBundleVersion`).
        public var build: String
        /// When, seconds since 1970 (`Date().timeIntervalSince1970`): a request when the provider answered, an entry when its
        /// view was made, a launch when the widget bundle was made.
        public var at: Double
        /// A request: how long the provider took (ms).
        public var tookMs: Int?
        /// A timeline: how many entries it has.
        public var entries: Int?
        /// A timeline: whether it starts with the still. A drawn entry: whether it was a still-first entry (a cold timeline's
        /// first, the placeholder, a snapshot).
        public var startsStill: Bool?
        /// A snapshot: the gallery's preview.
        public var gallery: Bool?
        /// A drawn entry: what it showed.
        public var picture: Picture?
        /// A drawn entry: how long after its entry's date its view was made (ms; negative: before).
        public var lateMs: Int?
        /// A drawn entry (28 November 2026): the drawn pack it showed (`middle.walk`), only where that pack was picked in the beta
        /// Settings' clip preview; nil for the day's own choice (its name would say the day's age and state) and in a record
        /// written before. Its first frame and its moving entry both name it, so a start of each picked pack can be read apart.
        /// An optional field the same version reads with or without (`version` unchanged).
        public var clip: String?

        public init(
            kind: Kind, widget: String? = nil, size: String? = nil, build: String, at date: Date, tookMs: Int? = nil,
            entries: Int? = nil, startsStill: Bool? = nil, gallery: Bool? = nil, picture: Picture? = nil, lateMs: Int? = nil,
            clip: String? = nil
        ) {
            self.kind = kind
            self.widget = widget
            self.size = size
            self.build = build
            self.at = date.timeIntervalSince1970
            self.tookMs = tookMs
            self.entries = entries
            self.startsStill = startsStill
            self.gallery = gallery
            self.picture = picture
            self.lateMs = lateMs
            self.clip = clip
        }

        /// The extension's code first ran at `date`.
        public static func launch(build: String, at date: Date) -> Event {
            Event(kind: .launch, build: build, at: date)
        }

        /// A placeholder asked for at `started`, answered at `date`.
        public static func placeholder(widget: String, size: String, build: String, started: Date, at date: Date) -> Event {
            Event(kind: .placeholder, widget: widget, size: size, build: build, at: date, tookMs: milliseconds(date.timeIntervalSince(started)))
        }

        /// A snapshot (`gallery`: the gallery's preview) asked for at `started`, answered at `date`.
        public static func snapshot(widget: String, size: String, gallery: Bool, build: String, started: Date, at date: Date) -> Event {
            Event(
                kind: .snapshot, widget: widget, size: size, build: build, at: date, tookMs: milliseconds(date.timeIntervalSince(started)),
                gallery: gallery
            )
        }

        /// A timeline of `entries` entries, starting with the still or not, asked for at `started`, answered at `date`.
        public static func timeline(
            widget: String, size: String, entries: Int, startsStill: Bool, build: String, started: Date, at date: Date
        ) -> Event {
            Event(
                kind: .timeline, widget: widget, size: size, build: build, at: date, tookMs: milliseconds(date.timeIntervalSince(started)),
                entries: entries, startsStill: startsStill
            )
        }

        /// The entry dated `entry` drawn at `date`, showing `picture` (of the pack `clip` where it was picked in the beta
        /// Settings).
        public static func touch(widget: String, size: String, build: String, at date: Date) -> Event {
            Event(kind: .touch, widget: widget, size: size, build: build, at: date)
        }

        public static func rendered(
            widget: String, size: String, picture: Picture, startsStill: Bool, build: String, entry: Date, at date: Date,
            clip: String? = nil
        ) -> Event {
            Event(
                kind: .rendered, widget: widget, size: size, build: build, at: date, startsStill: startsStill, picture: picture,
                lateMs: milliseconds(date.timeIntervalSince(entry)), clip: clip
            )
        }
    }

    /// The record: its format, version and events, oldest first.
    public struct Record: Codable, Sendable, Equatable {
        public var format: String
        public var version: Int
        public var events: [Event]

        public init(events: [Event] = []) {
            self.format = DrawnFigureStopwatch.format
            self.version = DrawnFigureStopwatch.version
            self.events = events
        }

        private enum CodingKeys: String, CodingKey {
            case format, version, events
        }

        /// One event, nil where it cannot be read (a kind a later build adds): left out, the others kept.
        private struct Lenient: Decodable {
            let event: Event?

            init(from decoder: any Decoder) throws {
                event = try? Event(from: decoder)
            }
        }

        public init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            self.format = try container.decode(String.self, forKey: .format)
            self.version = try container.decode(Int.self, forKey: .version)
            self.events = (try container.decodeIfPresent([Lenient].self, forKey: .events) ?? []).compactMap(\.event)
        }

        /// The record in `data` (the file's bytes); an empty record for no data, another format, a later version or bytes that
        /// cannot be read: a stopwatch, not a store, so nothing is lost but old times.
        public static func decoded(_ data: Data?) -> Record {
            guard let data, let record = try? JSONDecoder().decode(Record.self, from: data),
                  record.format == DrawnFigureStopwatch.format, record.version >= 1, record.version <= DrawnFigureStopwatch.version
            else { return Record() }
            return record
        }

        /// The file's bytes.
        public func encoded() -> Data? {
            try? JSONEncoder().encode(self)
        }

        /// This record with `added` at its end, keeping the latest `limit` events (at least one).
        public func appending(_ added: [Event], limit: Int = DrawnFigureStopwatch.limit) -> Record {
            var record = self
            record.format = DrawnFigureStopwatch.format
            record.version = DrawnFigureStopwatch.version
            record.events = Array((events + added).suffix(max(limit, 1)))
            return record
        }
    }

    /// Whether an entry drawn `late` seconds after its date (negative: before) is recorded: not when it is drawn more than
    /// `earliestRecordedRender` ahead.
    public static func recordsRender(late: TimeInterval) -> Bool {
        !late.isNaN && late >= -earliestRecordedRender
    }

    /// `seconds` in whole milliseconds, rounded; 0 for a value that is not a number, and within ±10^12 ms (some 31 years).
    public static func milliseconds(_ seconds: TimeInterval) -> Int {
        guard seconds.isFinite else { return 0 }
        let bound: Double = 1e12
        return Int(min(max((seconds * 1000).rounded(), -bound), bound))
    }

    // MARK: - Reading a start out of the record

    /// One step of a sequence: the event and its time since the sequence's first event (ms).
    public struct Step: Sendable, Equatable {
        public let event: Event
        public let sinceStart: Int
    }

    /// One widget's run of events (and the launch before them, when it is its own), from its first.
    public struct Sequence: Sendable, Equatable {
        /// The widget's kind.
        public let widget: String
        public let steps: [Step]

        /// The build of the widget's last event in it.
        public var build: String {
            steps.last { $0.event.widget == widget }?.event.build ?? steps.last?.event.build ?? ""
        }

        /// Whether it is the answer to a touch on him: it begins with the touch, or with the launch the touch caused.
        public var isTouch: Bool {
            steps.first { $0.event.kind != .launch }?.event.kind == .touch
        }

        /// Whether it is a start, not a renewal and not a touch: it begins with the extension's launch (a restart, a new build, the system
        /// starting the extension again) or with a placeholder (just added), or it holds a timeline that starts with the still
        /// (just added, a new build, or nothing moving for a day).
        public var isStart: Bool {
            guard let first = steps.first?.event, !isTouch else { return false }
            if first.kind == .launch || first.kind == .placeholder { return true }
            return steps.contains { $0.event.kind == .timeline && $0.event.startsStill == true }
        }
    }

    /// Every sequence of `widget`'s events in `events`, oldest first. The widget's events and every launch, in time order (the
    /// record's order where two share a time), are cut where a launch or a touch comes (a touch that started the extension stays with that
    /// launch) or where a request comes more than `gap` after the event before it; a sequence with no event of the widget's (a launch for
    /// another widget) is left out. Each step's time is from the sequence's first event.
    public static func sequences(of widget: String, in events: [Event], gap: TimeInterval = sequenceGap) -> [Sequence] {
        let ordered: [Event] = events.enumerated()
            .filter { $0.element.kind == .launch || $0.element.widget == widget }
            .sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }
            .map(\.element)
        var groups: [[Event]] = []
        var last: Double?
        for event in ordered {
            let isRequest: Bool = event.kind == .placeholder || event.kind == .snapshot || event.kind == .timeline
            let afterGap: Bool = last.map { event.at - $0 > gap } ?? true
            let onlyLaunched: Bool = groups.last?.allSatisfy { $0.kind == .launch } ?? false
            let isNewTouch: Bool = event.kind == .touch && !onlyLaunched
            if groups.isEmpty || event.kind == .launch || isNewTouch || (isRequest && afterGap) {
                groups.append([event])
            } else {
                groups[groups.count - 1].append(event)
            }
            last = event.at
        }
        return groups.filter { group in group.contains { $0.widget == widget } }.map { group in
            let start: Double = group[0].at
            let steps: [Step] = group.map { Step(event: $0, sinceStart: milliseconds($0.at - start)) }
            return Sequence(widget: widget, steps: steps)
        }
    }

    /// `widget`'s latest start (`Sequence.isStart`), else its latest sequence; nil when the record holds none of its events.
    public static func latestStart(of widget: String, in events: [Event], gap: TimeInterval = sequenceGap) -> Sequence? {
        let all: [Sequence] = sequences(of: widget, in: events, gap: gap)
        return all.last(where: \.isStart) ?? all.last
    }

    /// `widget`'s latest touch (`Sequence.isTouch`): from the finger to the first picture that answers it; nil when none is kept.
    public static func latestTouch(of widget: String, in events: [Event], gap: TimeInterval = sequenceGap) -> Sequence? {
        sequences(of: widget, in: events, gap: gap).last(where: \.isTouch)
    }

    /// The widget kinds the record names, in the order they first appear.
    public static func widgets(in events: [Event]) -> [String] {
        var found: [String] = []
        for event in events {
            if let widget = event.widget, !found.contains(widget) { found.append(widget) }
        }
        return found
    }
}
