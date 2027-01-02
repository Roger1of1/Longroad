import Foundation
import VitalsCore

/// The film of the person on the Home Screen: the table between the bake and the widget (1 January 2027, D-UI-35;
/// docs/plans/2027-01-01-widget-film.md, sections 3 and 5). The bake (tools/widget-film) writes it as `drawn-film.json` beside the fonts it
/// names, and the widget plays from it.
///
/// **A film, not clips.** Each age has a few channels, one for each thing a day can ask (out walking, seated, asleep ...), and a channel is one
/// long film, ten pictures a second, that closes on itself. What he does is in the film; an entry of a timeline is nothing but a place in it
/// (`DrawnFilmPlace`). The table says where in the film he walks, where he does something, and above all where he **rests**: an entry changes
/// only there, because the system holds the picture for some tenths of a second at every change, and a held picture is seen only where
/// something should have moved.
///
/// **Where the numbers come from.** Times are tenths of a second from the channel's first picture, lengths of road pixels of a widget 170 pt
/// high at three pixels a point.
///
/// A table that does not add up is refused as a whole, and says why (`problems`): a film with a gap would stand still, and two lanes that
/// share an hour would show two people.
public struct DrawnFilm: Sendable, Equatable {
    public static let format = "longroad-drawn-film"
    public static let version = 1
    public static let fileName = "drawn-film"
    /// The rate every film plays at: a timer may be a tenth of a second late, what the phone needs (TestFlight 1975.2).
    public static let framesPerSecond = 10

    /// A font of the widget's, by its PostScript name and its file's.
    public struct Face: Sendable, Equatable, Hashable, Decodable {
        public let font: String
        public let file: String

        public init(font: String, file: String) {
            self.font = font
            self.file = file
        }
    }

    /// The shutter for what is seen once (`Passage`): full in one second of its timer, and full from one second on or up to another. For as long as
    /// an entry may live it does nothing else.
    public struct Once: Sendable, Equatable, Decodable {
        public let font: String
        public let file: String
        /// The timer's value, in seconds, at which it is full, that one second.
        public let second: Int
        /// From this value on it is full and stays so; up to this one it is, and is empty from then on.
        public let from: Int
        public let until: Int

        public init(font: String, file: String, second: Int, from: Int, until: Int) {
            self.font = font
            self.file = file
            self.second = second
            self.from = from
            self.until = until
        }
    }

    /// Tile pixels a figure unit, and a point of a widget 170 pt high.
    public let pxPerUnit: Double
    public let scale: Int
    /// The square that is full in a timer's even seconds and empty in its odd ones.
    public let shutter: Face
    /// nil: nobody can be seen to go or to come, and the person changes at a rest.
    public let once: Once?
    public let ages: [FigureAgeLevel: Age]
    public let day: DrawnFigureDay
    public let touch: DrawnFigureTouchRule

    public init(
        pxPerUnit: Double, scale: Int, shutter: Face, once: Once?, ages: [FigureAgeLevel: Age],
        day: DrawnFigureDay = DrawnFigureDay(), touch: DrawnFigureTouchRule = DrawnFigureTouchRule()
    ) {
        self.pxPerUnit = pxPerUnit
        self.scale = scale
        self.shutter = shutter
        self.once = once
        self.ages = ages
        self.day = day
        self.touch = touch
    }

    /// The table in `data`; throws for one of another format or version, and for one that does not add up, with what is wrong in words.
    public init(json data: Data) throws {
        self = try JSONDecoder().decode(DrawnFilm.self, from: data)
    }

    public func channel(_ age: FigureAgeLevel, _ name: String) -> Channel? { ages[age]?.channels[name] }

    /// Every font file the film is played from, sorted: what the widget's bundle has to hold.
    public var files: [String] {
        var files: Set<String> = [shutter.file]
        if let once { files.insert(once.file) }
        for age in ages.values {
            files.formUnion(age.channels.values.map(\.face.file))
            guard let ground = age.ground else { continue }
            files.formUnion(ground.shutters.map(\.face.file))
            files.formUnion(ground.fonts.values.map { "\($0).ttf" })
        }
        return files.sorted()
    }
}

// MARK: - One age

extension DrawnFilm {

    /// The picture that stands where nothing moves, and the two in which he is under way.
    public enum Posture: String, Sendable, Codable, CaseIterable, Hashable {
        case walk, run
        /// He stands.
        case stand
        /// He sits by the road.
        case seat
        /// Seated, his head sunk. (Nobody would see closed eyes at this size.)
        case sleep
    }

    public struct Age: Sendable, Equatable {
        /// How high he stands, from the ground to his hair, in figure units.
        public let tall: Double
        /// By name: what the day asks for (`DrawnFilmDoing`), the answers to a finger, the day's moments, and the single pictures of a walk out or in
        /// (`frames`).
        public let channels: [String: Channel]
        public let answers: [Answer]
        public let moments: [Moment]
        /// nil: the ground under him stands still, whatever he does.
        public let ground: Ground?
        public let passage: Passage?

        public init(
            tall: Double, channels: [String: Channel], answers: [Answer] = [], moments: [Moment] = [], ground: Ground? = nil, passage: Passage? = nil
        ) {
            self.tall = tall
            self.channels = channels
            self.answers = answers
            self.moments = moments
            self.ground = ground
            self.passage = passage
        }
    }

    /// What he does in one stretch of a film.
    public struct Part: Sendable, Equatable {
        public enum Kind: String, Sendable, Codable {
            /// Steady walking, whole rounds from the round's first picture, so that another film can go on in the same step. (A run may be one by its
            /// name, `Part.run`, or an act.)
            case walk
            /// Something he does once; `walks`: as he walks on, its rounds in step with the walk's. (One that walks is also how the ground takes up
            /// somebody who comes: `Passage.Arrive`.)
            case act
            /// From one posture to another: he stops, sets off, sits down.
            case way
            /// One picture all the time. (A blink is an act.)
            case rest
            /// Nobody is in the picture: the next one has not come into it yet.
            case nobody
        }

        public let at: Int
        public let length: Int
        public let kind: Kind
        /// The act, the way, or the posture of a rest; empty for the walk.
        public let name: String
        public let walks: Bool
        /// How many pictures a round of the walk has, 0 where he does not walk; and which of them the part begins with: the first, but where the ground
        /// has taken up somebody in the middle of a round.
        public let round: Int
        public let first: Int
        /// Where the strip of the ground lies at the part's first tenth, and how far it goes back in the part. At a rest it lies at 0, but for one
        /// inside an answer that came when it lay elsewhere, or inside a moment.
        public let place: Int
        public let road: Int

        public init(
            at: Int, length: Int, kind: Kind, name: String = "", walks: Bool = false, round: Int = 0, first: Int = 0, place: Int = 0,
            road: Int = 0
        ) {
            self.at = at
            self.length = length
            self.kind = kind
            self.name = name
            self.walks = walks
            self.round = round
            self.first = first
            self.place = place
            self.road = road
        }

        public var end: Int { at + length }
        public var tenths: Range<Int> { at..<end }
        static let run = "run"
        /// The name of the act in which the ground takes up somebody who comes.
        static let comes = "comes"
        /// Whether he goes on in rounds, so that the table says how far the ground goes back in it.
        public var goesRound: Bool { kind == .walk || walks }
        /// Whether he only walks, in the walk's own steps, so that another film can go on in the same one.
        public var isSteady: Bool { kind == .walk && name != Self.run }
        /// The posture of a rest; nil for anything else.
        public var rest: Posture? { kind == .rest ? Posture(rawValue: name) : nil }

        /// Which picture of his round he is in at `tenth` of the film; nil where he does not go in rounds.
        public func step(at tenth: Int) -> Int? {
            guard goesRound, round > 0, tenths.contains(tenth) else { return nil }
            return (first + tenth - at) % round
        }

        /// Where the ground lies at `tenth` of the film, on a strip `strip` long; the same line of arithmetic as the bake's. nil where the table
        /// does not say it: on the ways, whose steps are not even, and inside an act, in which he may run a few.
        public func ground(at tenth: Int, strip: Int) -> Int? {
            if kind == .rest { return place }
            guard goesRound, strip > 0, length > 0, tenths.contains(tenth) else { return nil }
            guard kind == .walk else { return tenth == at ? place : nil }
            return (place + (2 * road * (tenth - at) + length) / (2 * length)) % strip
        }
    }

    /// One film and how it is read from its font.
    ///
    /// **Hours are lanes.** `Text(date, style: .timer)` writes "H:MM:SS", and the font reads all of it: lane j of a channel has the `hours` hours
    /// from `hour + hours * j` on, and minutes and seconds say where in the film it is. So the font needs no hour twice (`problems`), and an entry
    /// may live until its first lane leaves its hours (`life`).
    public struct Channel: Sendable, Equatable {
        /// Ten for the ten tenths of a second a timer can begin at, twice because each is open for two tenths of every two seconds.
        public static let lanesOfAFilm = 20
        public static let tenthsAnHour = 36_000

        public let face: Face
        /// The characters of that font that show one picture standing still, in this channel's tile.
        public let stills: [Posture: String]
        public let hour: Int
        public let hours: Int
        /// The film repeats after so many minutes.
        public let minutes: Int
        /// Its tile, in pixels: one for the whole channel, every picture at the same place in it.
        public let widthPx: Int
        public let heightPx: Int
        /// The point he stands on, whole pixels from the tile's upper left corner.
        public let originPx: [Int]
        public let tops: Tops
        /// Whether the ground goes back under him in it.
        public let moves: Bool
        /// Empty: no film but single pictures, a seconds value each (`Passage`).
        public let parts: [Part]

        public init(
            face: Face, stills: [Posture: String], hour: Int, hours: Int, minutes: Int, widthPx: Int, heightPx: Int, originPx: [Int],
            tops: Tops = .none, moves: Bool = false, parts: [Part]
        ) {
            self.face = face
            self.stills = stills
            self.hour = hour
            self.hours = hours
            self.minutes = minutes
            self.widthPx = widthPx
            self.heightPx = heightPx
            self.originPx = originPx
            self.tops = tops
            self.moves = moves
            self.parts = parts
        }

        /// The film's length in tenths.
        public var length: Int { minutes * 600 }
        public var lanes: Int { parts.isEmpty ? 1 : Self.lanesOfAFilm }
        /// The hours its lanes read, one after the other.
        public var allHours: Range<Int> { hour..<(hour + hours * lanes) }
        /// How many tenths an entry may be past the film's first picture before its first lane would read the next lane's hours.
        public var life: Int { hours * Self.tenthsAnHour }
        /// The bytes one layer of its tile takes on a 3x screen (four a pixel).
        public var layerBytes: Int { widthPx * heightPx * 4 }

        public func firstHour(lane: Int) -> Int { hour + hours * lane }

        /// The film's tenth for any tenth since its first picture: it goes round.
        public func tenth(_ tenth: Int) -> Int {
            guard length > 0 else { return 0 }
            let rest: Int = tenth % length
            return rest < 0 ? rest + length : rest
        }

        /// The index of the part that holds `tenth` of the film; nil in a channel without one.
        public func part(at tenth: Int) -> Int? {
            guard !parts.isEmpty else { return nil }
            let tenth: Int = self.tenth(tenth)
            var low: Int = 0
            var high: Int = parts.count - 1
            while low < high {
                let middle: Int = (low + high + 1) / 2
                if parts[middle].at <= tenth { low = middle } else { high = middle - 1 }
            }
            return low
        }
    }

    /// How high his ink comes over the ground, in columns `column` pixels wide, the first beginning `from` pixels from the ground point (negative:
    /// behind him): walking and standing where he walks, seated where he sits or sleeps, in the day's moments both, and never in an act, so that a
    /// raised arm is not in it. Here a finger finds him, and the strokes that answer it stand over his hair.
    public struct Tops: Sendable, Equatable, Decodable {
        public let from: Int
        public let column: Int
        public let heights: [Int]

        public init(from: Int, column: Int, heights: [Int]) {
            self.from = from
            self.column = column
            self.heights = heights
        }

        public static let none = Tops(from: 0, column: 1, heights: [])
    }
}

// MARK: - The answers, the ground, the change of the person

extension DrawnFilm {

    /// What he does when he is touched: a stretch of a channel. The same answer may stand in the table several times, with the ground at another
    /// place in its lead-in.
    public struct Answer: Sendable, Equatable, Decodable {
        public let name: String
        /// Its place in a row of touches, from the friendliest to enough (`DrawnFigureTouchRule.orders` mixes them).
        public let order: Int
        /// The posture he is found in.
        public let from: Posture
        public let channel: String
        /// From here he walks, or rests, steadily until the answer begins.
        public let lead: Int
        /// The answer's first picture.
        public let act: Int
        /// The first tenth of the rest at which the day takes over again.
        public let calm: Int

        public init(name: String, order: Int, from: Posture, channel: String, lead: Int, act: Int, calm: Int) {
            self.name = name
            self.order = order
            self.from = from
            self.channel = channel
            self.lead = lead
            self.act = act
            self.calm = calm
        }
    }

    /// What he does once when something happens in the owner's day (docs/plans/2027-01-01-widget-film.md, 3.7): an answer without a finger, a
    /// stretch of a channel from a rest to a rest. There may be one of a name for each posture he can be found in.
    public struct Moment: Sendable, Equatable, Decodable {
        /// What has happened. No other name is read: a word that is mistyped would be a scene nobody ever sees.
        public enum Name: String, Sendable, Codable, CaseIterable, Hashable {
            /// The owner is up: he wakes, gets up and sets off; after a short night in another way.
            case up, upShort
            /// Bedtime: his head sinks, and stays down.
            case asleep
            case workoutOver, energyDrops
            /// How the owner feels, said in the app.
            case saidGood, saidTired
        }

        public let name: Name
        /// The posture he is found in.
        public let from: DrawnFilm.Posture
        public let channel: String
        /// From here he rests in it; an entry may begin here.
        public let begin: Int
        /// The first tenth of the rest at which the day takes over again, and his posture there.
        public let calm: Int
        public let to: DrawnFilm.Posture

        public init(name: Name, from: DrawnFilm.Posture, channel: String, begin: Int, calm: Int, to: DrawnFilm.Posture) {
            self.name = name
            self.from = from
            self.channel = channel
            self.begin = begin
            self.calm = calm
            self.to = to
        }
    }

    /// The ground that goes back under him: one strip, the path with its grass, in lanes of its own that have the same dates as his.
    public struct Ground: Sendable, Equatable {
        /// A shutter as wide as a widget and as high as the strip: full in even seconds, empty in odd ones.
        public struct Shutter: Sendable, Equatable {
            public let face: Face
            public let widthPx: Int

            public init(face: Face, widthPx: Int) {
                self.face = face
                self.widthPx = widthPx
            }
        }

        /// A colour of the still ground under the strip's end, from that row of the strip on.
        public struct Below: Sendable, Equatable {
            public let row: Int
            public let colour: UInt32

            public init(row: Int, colour: UInt32) {
                self.row = row
                self.colour = colour
            }
        }

        /// How long the strip is before it begins again.
        public let strip: Int
        public let widthPx: Int
        public let heightPx: Int
        /// The widget's left edge and the line he walks on, from the tile's upper left corner.
        public let originPx: [Int]
        /// How many pixels a point the moving lanes are drawn with (the picture's own is `DrawnFilm.scale`).
        public let scale: Int
        /// The characters that are the strip standing still, from its place 0 on: the one that lies under the lanes, cut so low that the moving
        /// strip covers it, and the whole one, with its bank and blades, for a picture without lanes.
        public let cut: String
        public let full: String
        /// The narrowest first.
        public let shutters: [Shutter]
        /// The font of each light the strip is painted in, by the names of `SceneCoastLight`'s strips.
        public let fonts: [String: String]
        public let below: [String: [Below]]

        public init(
            strip: Int, widthPx: Int, heightPx: Int, originPx: [Int], scale: Int = 3, cut: String, full: String, shutters: [Shutter],
            fonts: [String: String], below: [String: [Below]] = [:]
        ) {
            self.strip = strip
            self.widthPx = widthPx
            self.heightPx = heightPx
            self.originPx = originPx
            self.scale = scale
            self.cut = cut
            self.full = full
            self.shutters = shutters.sorted { $0.widthPx < $1.widthPx }
            self.fonts = fonts
            self.below = below
        }
    }

    /// How one goes and another comes (docs/plans/2027-01-01-widget-film.md, 3.5). What is seen of it only once are single pictures: of somebody who
    /// walks out of the picture or into it, and of somebody who stands on a ground that goes. They are read from the channel `frames`, two values a
    /// picture: at `first + 2i` the picture before picture i, where it stood, and a second later picture i.
    public struct Passage: Sendable, Equatable {
        public static let channel = "frames"

        /// A whole way: from the place until he is out of the widest widget, or from outside of it to the place. The widget takes of it what it shows.
        public struct Pictures: Sendable, Equatable, Decodable {
            public let first: Int
            /// Where each picture stands on the screen, in pixels from the place along the road; and when it is due, in tenths from the first one.
            public let x: [Int]
            public let at: [Int]
            /// How many tenths the way takes: its last picture stands until then.
            public let length: Int

            /// `at`: nil where one picture comes each tenth.
            public init(first: Int, x: [Int], at: [Int]? = nil, length: Int) {
                self.first = first
                self.x = x
                self.at = at ?? Array(x.indices)
                self.length = length
            }

            private enum CodingKeys: String, CodingKey {
                case first, x, at
                case length = "for"
            }

            public init(from decoder: any Decoder) throws {
                let table = try decoder.container(keyedBy: CodingKeys.self)
                self.init(
                    first: try table.decode(Int.self, forKey: .first), x: try table.decode([Int].self, forKey: .x),
                    at: try table.decodeIfPresent([Int].self, forKey: .at), length: try table.decode(Int.self, forKey: .length)
                )
            }
        }

        /// The stretch of a film in which the next one comes up from behind and the ground takes that one up. Nobody is in the picture from `from` on;
        /// at `comes` the ground begins to gather speed; from `film` on the font shows the next one, some pixels before the place; at `level` that one
        /// is there, and the ground runs at the walk's own pace; at `calm`, in the stand, the day takes over.
        public struct Arrive: Sendable, Equatable, Decodable {
            public let channel: String
            public let from: Int
            public let comes: Int
            public let film: Int
            public let level: Int
            public let calm: Int

            public init(channel: String, from: Int, comes: Int, film: Int, level: Int, calm: Int) {
                self.channel = channel
                self.from = from
                self.comes = comes
                self.film = film
                self.level = level
                self.calm = calm
            }
        }

        /// He sets off from the place and walks out of the picture over a ground at rest. nil: nobody is younger than he is, or the film has it not.
        public let walkOut: Pictures?
        /// He walks in over a ground at rest and stops at the place.
        public let walkIn: Pictures?
        /// He comes up from behind, until the film of `arrive` shows him: its last picture is the first one there.
        public let comeUp: Pictures?
        /// He stands, and the ground goes with the one who comes: by that one's age. The first picture is due a tenth after `Arrive.comes`.
        public let behind: [FigureAgeLevel: Pictures]
        public let arrive: Arrive?

        public init(
            walkOut: Pictures? = nil, walkIn: Pictures? = nil, comeUp: Pictures? = nil, behind: [FigureAgeLevel: Pictures] = [:], arrive: Arrive? = nil
        ) {
            self.walkOut = walkOut
            self.walkIn = walkIn
            self.comeUp = comeUp
            self.behind = behind
            self.arrive = arrive
        }
    }
}
