import Foundation

/// A place in a film: which channel plays, and when its first picture was due. Everything an entry of the timeline says about what he does is in
/// these two (docs/plans/2027-01-01-widget-film.md, 3.2): the same place gives the same timers, so an entry that goes on with the film of the one
/// before it asks for the very texts that are on the screen already, and a touch in the middle of a step jumps to another place in the same step.
///
/// Moments are whole tenths of a second since 1970, as everywhere in the film.
public struct DrawnFilmPlace: Sendable, Equatable, Hashable, Codable {
    public let channel: String
    /// The moment the film's tenth 0 was due. It goes round, so this may be any round of it that began early enough (`begins`).
    public let origin: Int

    public init(channel: String, origin: Int) {
        self.channel = channel
        self.origin = origin
    }

    /// How far into the film an entry has to be when it begins: before that some of the lanes' timers have not begun their hour and would read the
    /// hour of the lane before them.
    static let begins = 10

    /// The place at which `film` is at its tenth `tenth` at the moment `now`. The youngest there is: its lanes have the longest to live.
    public init(channel: String, of film: DrawnFilm.Channel, at tenth: Int, now: Int) {
        let inside: Int = film.tenth(tenth)
        let passed: Int = inside < Self.begins ? inside + film.length : inside
        self.init(channel: channel, origin: now - passed)
    }

    /// How many tenths the film has run at `now`; `DrawnFilm.Channel.tenth` and `part(at:)` take it as it is.
    public func passed(at now: Int) -> Int { now - origin }

    /// The moment from which its lanes no longer read their own hours: an entry has to be gone before it.
    public func ends(_ film: DrawnFilm.Channel) -> Int { origin + film.life }
}

/// One of a film's twenty lanes: a timer whose text is a picture, under two timers whose text is a square or nothing.
///
/// **How twenty lanes show ten pictures a second.** A timer changes once a second. Ten of them, a tenth of a second apart, change ten times a
/// second, each just as its picture is due. So that a picture is on the screen before it is due and after it, each lane is open for two tenths,
/// and for a lane to be closed again in time there are two sets of ten that take turns, the even seconds and the odd ones. In the font a lane
/// shows, a second before its own picture, the one that comes before that: so at every moment two lanes show the same picture, and a timer that
/// comes up to a tenth late uncovers nothing.
///
/// **Two shutters.** One text can only be full for a whole second. The first is full from the lane's opening on, the second until its closing,
/// both for a second in every two, and what both let through are the two tenths.
public struct DrawnFilmLane: Sendable, Equatable, Identifiable {
    /// The lane's number in the font, 0 ..< 20.
    public let id: Int
    /// What the three timers count from, in tenths since 1970: the picture's, and the two shutters'.
    public let picture: Int
    public let opens: Int
    public let closes: Int

    public init(id: Int, picture: Int, opens: Int, closes: Int) {
        self.id = id
        self.picture = picture
        self.opens = opens
        self.closes = closes
    }

    /// What a lane costs: a timer and its two shutters.
    public static let timers = 3

    /// The moment as the date a timer counts from.
    public static func date(_ tenth: Int) -> Date { Date(timeIntervalSince1970: Double(tenth) / 10) }
    /// The tenth a date lies in. (A date made from a tenth is that tenth, whatever the last bit of the number says.)
    public static func tenth(_ date: Date) -> Int { Int((date.timeIntervalSince1970 * 10 + 0.001).rounded(.down)) }
    /// The first tenth that is not before a date: what changes between two of them is there from the next one on.
    static func due(_ date: Date) -> Int { Int((date.timeIntervalSince1970 * 10 - 0.001).rounded(.up)) }
}

extension DrawnFilm.Channel {
    /// The film's lanes when its first picture was due at `origin`. The ground's are the same: its font reads the same hours.
    ///
    /// A shutter's timer begins an hour before it is needed, an even number of seconds, so that its text always has its hours ("1:00:07") and is
    /// read like every other.
    public func lanes(from origin: Int) -> [DrawnFilmLane] {
        guard !parts.isEmpty else { return [] }
        return (0..<Self.lanesOfAFilm).map { number in
            let tenth: Int = number % 10
            let turn: Int = number / 10 * 10
            let opens: Int = origin + turn + tenth - 1 - Self.tenthsAnHour
            return DrawnFilmLane(
                id: number, picture: origin + tenth - Self.tenthsAnHour * firstHour(lane: number), opens: opens, closes: opens - 8
            )
        }
    }
}
