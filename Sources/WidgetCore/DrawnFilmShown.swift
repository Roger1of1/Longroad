import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

/// What one entry of the film puts on the screen (docs/plans/2027-01-01-widget-film.md, 3.2 and 3.4): whose font, which lanes or which one
/// character, and the ground under him. It is worked out here, where it is tested; the widget's view draws it and decides nothing.
public struct DrawnFilmShown: Sendable, Equatable {
    public enum Play: Sendable, Equatable {
        /// The film, ten pictures a second.
        case lanes([DrawnFilmLane])
        /// One character of the channel's font: one picture all the time.
        case still(String)
    }

    /// The ground under him: the strip standing still, and over it, where it goes back with his steps, its lanes.
    public struct Ground: Sendable, Equatable {
        /// The strip's tile; the same in every light.
        public let tile: DrawnFilm.Ground
        /// The strip's font in this light.
        public let font: String
        /// The character that is the strip standing still: cut low where the lanes lie over it, whole where it is alone.
        public let still: String
        /// Empty: it only stands still.
        public let lanes: [DrawnFilmLane]
        /// How many pixels a point it is drawn with: what its lanes have wherever anything moves in the timeline, so that no blade of grass turns
        /// sharp or soft where an entry changes, and what the whole picture has where nothing does.
        public let scale: Int
        /// The colours that run on under it.
        public let below: [DrawnFilm.Ground.Below]
    }

    /// Whose tile and font it is.
    public let channel: DrawnFilm.Channel
    public let play: Play
    /// Whether he sits by the road or sleeps there: his pool of shadow is a longer one then. In a film it stays what it is for most of it, in an answer
    /// or a moment for most of that, whatever he does for a while.
    public let sits: Bool
    /// nil: this light has no strip, and the coast's own path and grass stand still under him.
    public let ground: Ground?

    /// What counts in it: his lanes, and the ground's where it is drawn and goes back under him.
    public func timers(withGround: Bool = true) -> Int {
        guard case .lanes(let lanes) = play else { return 0 }
        let under: Int = withGround ? ground?.lanes.count ?? 0 : 0
        return (lanes.count + under) * DrawnFilmLane.timers
    }
}

extension DrawnFilm {
    /// What `entry` shows. nil: nobody can be drawn.
    /// - `moves`: whether anything may move in it; nothing may with Reduce Motion, on a dimmed display, in the gallery.
    /// - `groundMoves`: whether the ground may go back under him; where it may not it is the whole strip, sharp, as the coast behind it is.
    public func shown(_ entry: DrawnFilmEntry, moves: Bool, groundMoves: Bool = true) -> DrawnFilmShown? {
        guard let age = ages[entry.age] else { return nil }
        let scene: DrawnFilmLook.Scene = entry.look.scene
        func standing(_ posture: Posture, near channel: String?) -> DrawnFilmShown? {
            guard let (film, character) = age.still(posture, near: channel) else { return nil }
            return DrawnFilmShown(
                channel: film, play: .still(character), sits: posture.sits,
                ground: ground(of: age, under: scene, lanes: [], moves: moves && groundMoves)
            )
        }
        switch entry.shows {
        case .still(let posture): return standing(posture, near: nil)
        case .film(let place):
            guard let film = age.channels[place.channel], !film.parts.isEmpty else { return nil }
            let tenth: Int = film.tenth(place.passed(at: entry.at))
            guard moves else { return standing(age.posture(in: place.channel, at: tenth) ?? .stand, near: place.channel) }
            let lanes: [DrawnFilmLane] = film.lanes(from: place.origin)
            let goesBack: Bool = groundMoves && age.walks(place, at: entry.at)
            let ground: DrawnFilmShown.Ground? = ground(of: age, under: scene, lanes: goesBack ? lanes : [], moves: groundMoves)
            let sits: Bool = age.most(of: place.channel, at: tenth)?.sits ?? false
            return DrawnFilmShown(channel: film, play: .lanes(lanes), sits: sits, ground: ground)
        }
    }

    /// `moves`: whether the ground moves anywhere in the timeline.
    private func ground(of age: Age, under scene: DrawnFilmLook.Scene, lanes: [DrawnFilmLane], moves: Bool) -> DrawnFilmShown.Ground? {
        guard let tile = age.ground, let font = tile.fonts[scene.strip] else { return nil }
        return DrawnFilmShown.Ground(
            tile: tile, font: font, still: lanes.isEmpty ? tile.full : tile.cut, lanes: lanes, scale: moves ? tile.scale : scale,
            below: tile.below[scene.strip] ?? []
        )
    }

    /// How many timers an entry costs in a timeline of `weight`.
    public func timers(of entry: DrawnFilmEntry, _ weight: DrawnFigureWeight = .whole) -> Int {
        shown(entry, moves: true, groundMoves: weight.groundMoves)?.timers() ?? 0
    }
}

// MARK: - One picture of him

extension DrawnFilm.Posture {
    /// He is down by the road.
    var sits: Bool { self == .seat || self == .sleep }

    /// What may stand in for a picture there is none of, the nearest first.
    fileprivate var others: [Self] {
        switch self {
        case .run: [.walk, .stand]
        case .walk: [.stand]
        case .sleep: [.seat]
        case .stand, .seat: []
        }
    }
}

extension DrawnFilm.Channel {
    /// The posture he is in for most of the film: what stands for it where nothing may move, and what his pool of shadow is of.
    /// (The answers and the day's moments have scenes of every kind in one film: `DrawnFilm.Age.most`.)
    public var posture: DrawnFilm.Posture { posture(during: 0..<length) }

    /// The posture he is in for most of `tenths` of the film.
    func posture(during tenths: Range<Int>) -> DrawnFilm.Posture {
        var time: [DrawnFilm.Posture: Int] = [:]
        for part in parts where part.tenths.overlaps(tenths) {
            if let posture = part.posture { time[posture, default: 0] += part.length }
        }
        var most: DrawnFilm.Posture = .stand
        for posture in DrawnFilm.Posture.allCases where time[posture] ?? 0 > time[most] ?? 0 { most = posture }
        return most
    }
}

extension DrawnFilm.Part {
    /// The posture he is in all through the part; nil on the way from one to another, and in an act, of which the table does not say it.
    fileprivate var posture: DrawnFilm.Posture? {
        guard goesRound else { return rest }
        return name == Self.run ? .run : .walk
    }
}

extension DrawnFilm.Age {
    /// The posture that stands for the film of `channel` at one of its tenths: the one he is in for most of it, in a workout the run, and in a moment
    /// of the day the one it ends in, which is his until something else happens.
    func posture(in channel: String, at tenth: Int) -> DrawnFilm.Posture? {
        let moment: DrawnFilm.Moment? = moments.first { $0.channel == channel && ($0.begin..<$0.calm).contains(tenth) }
        if channel == DrawnFilmDoing.run.rawValue, channels[channel] != nil { return .run }
        return moment?.to ?? most(of: channel, at: tenth)
    }

    /// The posture he is in for most of the film of `channel`, or of the answer or the moment in it that goes on at `tenth`. nil: there is no such film.
    func most(of channel: String, at tenth: Int) -> DrawnFilm.Posture? {
        let stretch: Range<Int>? = stretches(in: channel).first { $0.contains(tenth) }
        return channels[channel].map { $0.posture(during: stretch ?? 0..<$0.length) }
    }

    /// The character that is him standing still in `posture`, and the channel whose font has it: the one he is in, if it does, then those of his
    /// day. nil: neither there is one nor anything like it.
    func still(_ posture: DrawnFilm.Posture, near channel: String?) -> (DrawnFilm.Channel, String)? {
        let names: [String] = [channel].compactMap { $0 } + DrawnFilmDoing.allCases.map(\.rawValue) + channels.keys.sorted()
        for posture in [posture] + posture.others {
            for name in names {
                if let film = channels[name], let character = film.stills[posture] { return (film, character) }
            }
        }
        return nil
    }
}

// MARK: - The picture round him

extension DrawnFilmLook.Scene {
    /// What the scene draws round him. The road, the sky and the light are the day's; the rest is the same in every picture: he always stands at one
    /// place (`SceneLivingStand`), and how the day makes him feel is in what he does.
    ///
    /// - `position`: where he stands on the road.
    /// - `sits`: whether his pool of shadow is that of somebody by the road.
    public func parameters(at position: Double = 0, sits: Bool = false, age: FigureAgeLevel? = nil) -> SceneParameters {
        SceneParameters(
            slopeTier: slope, position: position, projectedPosition: nil, weather: weather, body: .level,
            spirit: SceneConstants.Scene.SpiritByTier.steady, posture: sits ? .resting : .walking, keyframePhase: 0, sketch: sketch, figureOpacity: 1,
            subtitle: "", ageLine: "", sceneVersion: SceneEngine.version, figureAge: age
        )
    }

    /// The name of the strip that goes with the coast behind him in this light.
    var strip: String { SceneGroundStrip.light(of: parameters(), daylight: light) }
}

extension SceneWidgetTimeline {
    /// The day's own pictures under `entries` of the film, one for each: what the Smart Stack is told of them, and what is painted in their place on a
    /// widget that cannot draw him.
    public func pictures(under entries: [DrawnFilmEntry]) -> SceneWidgetTimeline {
        let pictures: [SceneWidgetEntry] = entries.compactMap { entry in
            picture(at: entry.date).map { day in
                SceneWidgetEntry(
                    date: entry.date, parameters: day.parameters, showsAgeLine: false, focusActive: day.focusActive, focusTimer: day.focusTimer,
                    session: day.session, placeholder: day.placeholder, spoken: entry.look.spoken
                )
            }
        }
        return SceneWidgetTimeline(entries: pictures, policy: policy, freshPicture: freshPicture)
    }
}

// MARK: - Where he is for a finger, and the ground's shutter

extension DrawnFilm {
    /// How high he comes over the point he stands on in the film of `channel`, column by column, as the scene measures him.
    public func outline(of channel: Channel) -> [SceneTouchPlace.Column] {
        let tops: Tops = channel.tops
        return tops.heights.enumerated().map { index, height in
            let left: Int = tops.from + index * tops.column
            let right: Int = left + tops.column
            return SceneTouchPlace.Column(left: Double(left) / pxPerUnit, right: Double(right) / pxPerUnit, top: Double(height) / pxPerUnit)
        }
    }
}

extension DrawnFilm.Ground {
    /// The narrowest shutter that covers the strip's first `seen` pixels: a square of a widget's width has fewer pixels than one of them all.
    public func shutter(covering seen: Double) -> Shutter? {
        shutters.first { Double($0.widthPx) >= seen } ?? shutters.last
    }
}
