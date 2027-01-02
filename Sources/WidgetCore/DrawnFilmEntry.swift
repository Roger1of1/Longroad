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
/// film (`DrawnFilmPlace`).
public struct DrawnFilmEntry: Sendable, Equatable {
    public enum Shows: Sendable, Equatable, Hashable, Codable {
        /// A film, from this place on.
        case film(DrawnFilmPlace)
        /// One picture all the time. Nothing counts in it, so it may stay for days.
        case still(DrawnFilm.Posture)
    }

    /// When it comes up, in tenths of a second since 1970.
    public let at: Int
    public let age: FigureAgeLevel
    public let shows: Shows
    public let look: DrawnFilmLook

    public init(at: Int, age: FigureAgeLevel, shows: Shows, look: DrawnFilmLook) {
        self.at = at
        self.age = age
        self.shows = shows
        self.look = look
    }

    public var date: Date { DrawnFilmLane.date(at) }

    /// Its place in a film; nil where he stands still.
    public var place: DrawnFilmPlace? {
        if case .film(let place) = shows { return place }
        return nil
    }
}

extension DrawnFilm {
    /// How many timers an entry costs: his lanes, and the ground's where it goes back under him.
    func timers(of entry: DrawnFilmEntry) -> Int {
        guard let place = entry.place, let film = channel(entry.age, place.channel), !film.parts.isEmpty else { return 0 }
        let his: Int = film.lanes * DrawnFilmLane.timers
        return film.moves && ages[entry.age]?.ground != nil ? 2 * his : his
    }
}
