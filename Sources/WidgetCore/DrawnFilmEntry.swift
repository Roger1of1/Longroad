import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

/// How old he looks and what the day has him do on the whole.
public struct DrawnFilmMood: Sendable, Equatable, Hashable {
    public let age: FigureAgeLevel
    public let doing: DrawnFilmDoing

    public init(age: FigureAgeLevel, doing: DrawnFilmDoing) {
        self.age = age
        self.doing = doing
    }
}

/// The picture round him: the road and the sky of the day, its light, and what VoiceOver says over it all. Two that are drawn and spoken the same
/// are equal, whatever else the day says; none of the day's words and numbers is in it but the spoken ones.
public struct DrawnFilmLook: Sendable, Equatable {
    /// What of the day is painted, and nothing more of it: the widget keeps this (`DrawnFilmRecord`).
    public struct Scene: Sendable, Equatable, Codable {
        public let slope: SlopeTier
        /// nil: an empty sky.
        public let weather: Weather?
        public let sketch: SketchFlags
        /// The local half hour whose light it is, in minutes after midnight. The light changes with these (`SceneDaylight.moments`), so an entry
        /// that comes up some minutes later is the same picture to the pixel.
        public let minute: Int
        /// The picture waits for the app, or is locked.
        public let placeholder: SceneWidgetPlaceholder?

        public init(slope: SlopeTier, weather: Weather?, sketch: SketchFlags, minute: Int, placeholder: SceneWidgetPlaceholder?) {
            self.slope = slope
            self.weather = weather
            self.sketch = sketch
            self.minute = minute
            self.placeholder = placeholder
        }

        public var light: SceneDaylight { SceneDaylight(minuteOfDay: Double(minute)) }

        /// By day every half hour has the same light.
        public static func == (one: Scene, other: Scene) -> Bool {
            one.slope == other.slope && one.weather == other.weather && one.sketch == other.sketch && one.placeholder == other.placeholder
                && one.light == other.light
        }
    }

    public let scene: Scene
    public let spoken: String

    public init(scene: Scene, spoken: String) {
        self.scene = scene
        self.spoken = spoken
    }

    /// Whether the other one, which is on the screen, may not stay for another moment: where the trial has ended or everything was deleted, nothing
    /// of the last day is shown any more.
    func ends(_ other: DrawnFilmLook.Scene) -> Bool {
        (scene.placeholder == .locked || scene.placeholder == .noScene) && other.placeholder != scene.placeholder
    }
}

extension SceneWidgetPlaceholder: Codable {}

/// One entry of the widget's timeline: from when on, who is there, what plays, and the picture round it. What plays is nothing but a place in a
/// film (`DrawnFilmPlace`), and now and then, for some seconds, a change of the person.
public struct DrawnFilmEntry: Sendable, Equatable {
    public enum Shows: Sendable, Equatable, Hashable, Codable {
        /// A film, from this place on.
        case film(DrawnFilmPlace)
        /// One picture all the time. Nothing counts in it, so it may stay for days.
        case still(DrawnFilm.Posture)
        /// Somebody goes, and who the entry is of comes.
        case changes(DrawnFilmChange)
        /// The road alone, until the moment at which who the entry is of stands there (tenths of a second since 1970): the change of the person on a
        /// phone that does not draw what it is played with. Nothing counts in it.
        case nobody(until: Int)
    }

    /// When it comes up, in tenths of a second since 1970.
    public let at: Int
    public let age: FigureAgeLevel
    public let shows: Shows
    public let look: DrawnFilmLook
    /// When the next entry of its timeline takes over; nil: none does, or nobody knows of it.
    public let until: Int?

    public init(at: Int, age: FigureAgeLevel, shows: Shows, look: DrawnFilmLook, until: Int? = nil) {
        self.at = at
        self.age = age
        self.shows = shows
        self.look = look
        self.until = until
    }

    /// `entries` of one timeline, each with the moment at which the next one takes over.
    static func inOrder(_ entries: [DrawnFilmEntry]) -> [DrawnFilmEntry] {
        entries.indices.map { index in
            let entry: DrawnFilmEntry = entries[index]
            let until: Int? = index + 1 < entries.count ? entries[index + 1].at : nil
            return DrawnFilmEntry(at: entry.at, age: entry.age, shows: entry.shows, look: entry.look, until: until)
        }
    }

    public var date: Date { DrawnFilmLane.date(at) }

    /// Its picture without anybody: the road alone, which stands still (`DrawnFilmPick.Layer.people`).
    public var withNobody: DrawnFilmEntry { DrawnFilmEntry(at: at, age: age, shows: .nobody(until: until ?? at), look: look, until: until) }

    /// Its place in a film; nil where he stands still, or where the person changes.
    public var place: DrawnFilmPlace? {
        if case .film(let place) = shows { return place }
        return nil
    }
}

extension DrawnFilmEntry {
    /// What a timeline gives the system, a line an entry, for the log of the Internal build: its number, since when, whether the picture round them is
    /// the one of the entry before it, who is there, and where in the film. Whoever has the table knows every picture of it, at every tenth of a second
    /// (tools/widget-sim-check/recording.py, which reads these lines).
    ///
    /// "3 17988012345 same old film seat 17988000000"
    public static func lines(_ entries: [DrawnFilmEntry]) -> [String] {
        entries.indices.map { index in
            let entry: DrawnFilmEntry = entries[index]
            let isTheSame: Bool = index > 0 && entries[index - 1].look.scene == entry.look.scene
            return "\(index) \(entry.at) \(isTheSame ? "same" : "other") \(entry.age.rawValue) \(entry.words)"
        }
    }

    private var words: String {
        switch shows {
        case .film(let place): "film \(place.channel) \(place.origin)"
        case .still(let posture): "still \(posture.rawValue)"
        case .changes(let change): "change \(change.leaves.rawValue) \(change.begins) \(change.edges.behind) \(change.edges.before)"
        case .nobody(let until): "nobody \(until)"
        }
    }
}
