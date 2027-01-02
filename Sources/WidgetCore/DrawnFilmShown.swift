import Foundation
import SceneEngine
import SceneRendering
import VitalsCore

/// What one entry of the film puts on the screen (docs/plans/2027-01-01-widget-film.md, 3.2, 3.4 and 3.5): who is on the road, in whose font, which
/// lanes or which one character, and the ground under them. It is worked out here, where it is tested; the widget's view draws it and decides
/// nothing.
public struct DrawnFilmShown: Sendable, Equatable {
    public enum Play: Sendable, Equatable {
        /// The film, ten pictures a second.
        case lanes([DrawnFilmLane])
        /// One character of the channel's font: one picture all the time.
        case still(String)
        /// One picture of the font, by a timer that counts from this moment (tenths of a second since 1970): it is the right one for a second.
        case once(Int)
        /// Nothing of the person but the pool of shadow.
        case shadow
    }

    /// The pool of shadow under somebody.
    public enum Pool: Sendable, Equatable {
        /// The scene's own, at the place where its person stands.
        case scene
        /// One that goes with the picture, wherever it stands, and is seen only as long as it is.
        case own
        case none
    }

    public struct Person: Sendable, Equatable {
        public let age: FigureAgeLevel
        /// Whose tile and font it is.
        public let channel: DrawnFilm.Channel
        public let play: Play
        /// How far along the road from the place they are, in pixels of the film: behind it below 0.
        public let along: Int
        /// What the timers of the shutters over them count from (tenths of a second since 1970): each a square as long as it lets them be seen, in the
        /// font of `DrawnFilm.Once`. None: they are there as long as the entry is.
        public let shutters: [Int]
        public let pool: Pool

        init(
            _ age: FigureAgeLevel, _ channel: DrawnFilm.Channel, _ play: Play, along: Int = 0, shutters: [Int] = [], pool: Pool = .scene
        ) {
            self.age = age
            self.channel = channel
            self.play = play
            self.along = along
            self.shutters = shutters
            self.pool = pool
        }

        /// A name among those in the picture, the same in every entry that holds them.
        public var id: String {
            switch play {
            case .lanes: "film"
            case .still: age.rawValue + " stands"
            case .once(let moment): age.rawValue + " \(moment)"
            case .shadow: "shadow"
            }
        }

        /// What counts in it.
        var timers: Int {
            switch play {
            case .lanes(let lanes): lanes.count * DrawnFilmLane.timers + shutters.count
            case .once: 1 + shutters.count
            case .still, .shadow: shutters.count
            }
        }
    }

    /// The ground under them: the strip standing still, and over it, where it goes back with somebody's steps, its lanes.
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
        public let scale: Double
        /// The colours that run on under it.
        public let below: [DrawnFilm.Ground.Below]
    }

    /// From back to front; the entry's own person is the last. Empty: the road alone.
    public let people: [Person]
    /// Whether the entry's person sits by the road or sleeps there, in a film for most of it, in an answer or a moment for most of that: what is said
    /// of the picture where the day's own words may not be.
    public let sits: Bool
    /// nil: this light has no strip, and the coast's own path and grass stand still under him.
    public let ground: Ground?

    /// What counts in it: everybody's lanes, pictures and shutters, and the ground's where it is drawn and goes back.
    public func timers(withGround: Bool = true) -> Int {
        let under: Int = withGround ? ground?.lanes.count ?? 0 : 0
        return people.reduce(0) { $0 + $1.timers } + under * DrawnFilmLane.timers
    }
}

extension DrawnFilm {
    /// How many pixels a point the ground's lanes have while somebody is taken up by it, fewer than ever else: the single pictures of two people are
    /// drawn in that entry too, and the road is soft where it runs in any case (docs/plans/2027-01-01-widget-film.md, section 6).
    static let groundOfAChange = 1.5

    /// What `entry` shows. nil: nobody can be drawn.
    /// - `moves`: whether anything may move in it; nothing may with Reduce Motion, on a dimmed display, in the gallery. Then a change of the person is
    ///   the next one standing there.
    /// - `groundMoves`: whether the ground may go back under him; where it may not it is the whole strip, sharp, as the coast behind it is.
    /// - `hasPeople`: false is the road alone, for a tester (`DrawnFilmPick.Layer.people`).
    public func shown(_ entry: DrawnFilmEntry, moves: Bool, groundMoves: Bool = true, hasPeople: Bool = true) -> DrawnFilmShown? {
        guard let age = ages[entry.age] else { return nil }
        let scene: DrawnFilmLook.Scene = entry.look.scene
        func ground(_ lanes: [DrawnFilmLane], scale: Double? = nil) -> DrawnFilmShown.Ground? {
            self.ground(of: age, under: scene, lanes: groundMoves ? lanes : [], scale: moves && groundMoves ? scale : Double(self.scale))
        }
        func standing(_ posture: Posture, near channel: String?) -> DrawnFilmShown? {
            guard let (film, character) = age.still(posture, near: channel) else { return nil }
            return DrawnFilmShown(people: [.init(entry.age, film, .still(character))], sits: posture.sits, ground: ground([]))
        }
        guard hasPeople else { return DrawnFilmShown(people: [], sits: false, ground: ground([])) }
        switch entry.shows {
        case .still(let posture):
            return standing(posture, near: nil)
        case .nobody(let until):
            guard moves else { return standing(.stand, near: nil) }
            return DrawnFilmShown(people: comes(entry.age, at: until).map { [$0] } ?? [], sits: false, ground: ground([]))
        case .changes(let change):
            guard moves, let crossing = crossing(change, to: entry.age), let people = people(in: crossing, entry, change.leaves) else {
                return standing(.stand, near: Passage.channel)
            }
            let lanes: [DrawnFilmLane]? = crossing.film.flatMap { film in age.channels[film.place.channel]?.lanes(from: film.place.origin) }
            return DrawnFilmShown(people: people, sits: false, ground: lanes.map { ground($0, scale: Self.groundOfAChange) } ?? ground([]))
        case .film(let place):
            guard let film = age.channels[place.channel], !film.parts.isEmpty else { return nil }
            let tenth: Int = film.tenth(place.passed(at: entry.at))
            guard moves else { return standing(age.posture(in: place.channel, at: tenth) ?? .stand, near: place.channel) }
            let lanes: [DrawnFilmLane] = film.lanes(from: place.origin)
            let sits: Bool = age.most(of: place.channel, at: tenth)?.sits ?? false
            return DrawnFilmShown(
                people: [.init(entry.age, film, .lanes(lanes))], sits: sits, ground: ground(age.walks(place, at: entry.at, until: entry.until) ? lanes : [])
            )
        }
    }

    /// The fonts everybody in it is drawn with, theirs and those of the shutters over them. (The ground's are asked about with it: without them the
    /// coast's own stands still there.)
    public func fonts(of shown: DrawnFilmShown) -> [String] {
        var fonts: Set<String> = []
        for person in shown.people {
            if person.play != .shadow { fonts.insert(person.channel.face.font) }
            if case .lanes = person.play { fonts.insert(shutter.font) }
            if !person.shutters.isEmpty, let once { fonts.insert(once.font) }
        }
        return fonts.sorted()
    }

    /// `scale`: how many pixels a point; nil: as its lanes have it.
    private func ground(of age: Age, under scene: DrawnFilmLook.Scene, lanes: [DrawnFilmLane], scale: Double?) -> DrawnFilmShown.Ground? {
        guard let tile = age.ground, let font = tile.fonts[scene.strip] else { return nil }
        return DrawnFilmShown.Ground(
            tile: tile, font: font, still: lanes.isEmpty ? tile.full : tile.cut, lanes: lanes, scale: scale ?? Double(tile.scale),
            below: tile.below[scene.strip] ?? []
        )
    }

    /// Somebody of `age` who is there from `moment` on, standing: in the very entry in which the road is empty until then, so that it is empty for that
    /// long and no longer, however late the system is with the entry after it. (The picture is one of the font they will walk in.) nil: the film has no
    /// shutter for that.
    private func comes(_ age: FigureAgeLevel, at moment: Int) -> DrawnFilmShown.Person? {
        guard let once, let (film, character) = ages[age]?.still(.stand, near: nil) else { return nil }
        return DrawnFilmShown.Person(age, film, .still(character), shutters: [once.date(from: moment)], pool: .own)
    }

    /// Everybody in a change of the person, as far as it is still to come when `entry` begins: the one who leaves, and before that one who comes.
    /// Each picture has shutters of its own, and so has whoever stands there until the change or from its end on; the lanes of the film that goes on
    /// with somebody stay bare, as everywhere, and the pool of shadow under them is a thing of its own.
    private func people(in crossing: Crossing, _ entry: DrawnFilmEntry, _ leaves: FigureAgeLevel) -> [DrawnFilmShown.Person]? {
        guard let once, let stood = ages[leaves]?.still(.stand, near: Passage.channel), let stands = ages[entry.age]?.still(.stand, near: Passage.channel)
        else { return nil }
        var people: [DrawnFilmShown.Person] = []
        if crossing.stays > entry.at {
            people.append(.init(leaves, stood.0, .still(stood.1), shutters: [once.date(until: crossing.stays)], pool: .own))
        }
        for single in crossing.leaves + crossing.comes where single.gone > entry.at {
            guard let film = channel(single.age, Passage.channel) else { return nil }
            let picture: Int = single.due - 10 * (3_600 * film.hour + single.picture)
            people.append(.init(single.age, film, .once(picture), along: single.x, shutters: once.dates(from: single.due - 1, until: single.gone), pool: .own))
        }
        // (A tenth too soon, so that a late timer leaves no moment without anybody.)
        if let from = crossing.stands {
            people.append(.init(entry.age, stands.0, .still(stands.1), shutters: [once.date(from: from - 1)], pool: .own))
        }
        if let film = crossing.film {
            guard let playing = channel(entry.age, film.place.channel) else { return nil }
            people.append(.init(entry.age, playing, .shadow, shutters: [once.date(from: film.shows + 1)], pool: .own))
            people.append(.init(entry.age, playing, .lanes(playing.lanes(from: film.place.origin)), pool: .none))
        }
        return people
    }

    /// How many timers an entry costs in a timeline of `weight`.
    public func timers(of entry: DrawnFilmEntry, _ weight: DrawnFigureWeight = .whole) -> Int {
        shown(entry, moves: true, groundMoves: weight.groundMoves)?.timers() ?? 0
    }
}

extension DrawnFilm.Once {
    /// What a shutter's timer has to count from to be open from a moment on, or until one (all in tenths of a second since 1970).
    func date(from moment: Int) -> Int { moment - 10 * from }
    func date(until moment: Int) -> Int { moment - 10 * until }
    /// The two that are open together from one moment until another, a second later at the most: one is full for the second that begins with the first
    /// of them, the other for the second that ends with the last.
    func dates(from begin: Int, until end: Int) -> [Int] { [begin - 10 * second, end - 10 - 10 * second] }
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
    /// The posture he is in for most of the film: what stands for it where nothing may move.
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
    /// - `sits`: whether he is down by the road, for the words that say what can be seen. (His pool of shadow is the same whatever he does.)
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
