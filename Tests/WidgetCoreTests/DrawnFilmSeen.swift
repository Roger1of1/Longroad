import Foundation
@testable import WidgetCore

/// What a phone shows of a film's lanes, worked out from their timers alone as the plan has it (docs/plans/2027-01-01-widget-film.md, 3.1 and
/// 3.2): a timer writes a text, and the font makes a picture of it. Nothing here is the engine's own arithmetic.
///
/// Times are milliseconds since 1970. Between two changes of a text nothing changes on the screen, so looking at every change is looking at every
/// millisecond.
struct DrawnFilmSeen {

    /// The text of `Text(date, style: .timer)` so many seconds after its date.
    static func text(_ seconds: Int) -> String {
        func two(_ number: Int) -> String { number < 10 ? "0\(number)" : "\(number)" }
        let hours: Int = seconds / 3_600
        let minutes: Int = seconds / 60 % 60
        return hours > 0 ? "\(hours):\(two(minutes)):\(two(seconds % 60))" : "\(minutes):\(two(seconds % 60))"
    }

    /// The hours, minutes and seconds a font reads in a text; nil where there is no hour: its ligatures begin with one.
    private static func read(_ text: String) -> (hour: Int, minute: Int, second: Int)? {
        let numbers: [Int] = text.split(separator: ":").compactMap { Int($0) }
        return numbers.count == 3 ? (numbers[0], numbers[1], numbers[2]) : nil
    }

    /// A shutter's square stands in the even seconds.
    static func isFull(_ text: String) -> Bool { read(text).map { $0.second % 2 == 0 } ?? false }

    /// The picture a font shows for a text: the hour names a lane of a channel, minute and second say where in the film it is. S[10v + p] where
    /// v is as even as the lane's turn, otherwise the one before the picture it will show a second later, S[10(v + 1) + p - 1].
    static func picture(_ text: String, _ channels: [String: DrawnFilm.Channel]) -> (channel: String, tenth: Int)? {
        guard let (hour, minute, second) = read(text), hour >= 100,
              let (name, channel) = channels.first(where: { !$0.value.parts.isEmpty && $0.value.allHours.contains(hour) })
        else { return nil }
        let lane: Int = (hour - channel.hour) / channel.hours
        let tenth: Int = lane % 10
        let turn: Int = lane / 10
        let value: Int = minute % channel.minutes * 60 + second
        let shown: Int = value % 2 == turn ? 10 * value + tenth : 10 * (value + 1) + tenth - 1
        return (name, shown % (channel.minutes * 600))
    }

    /// Two rolls of a die, the same ones every time.
    struct Dice: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var mixed: UInt64 = state
            mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
            mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
            return mixed ^ (mixed >> 31)
        }
    }

    /// How late a timer's text changes, in milliseconds: never, always as late as it may be, or any time up to that, each change on its own.
    enum Late { case never, always, anyTime }

    /// A timer as the screen shows it from `from` to `until`: the milliseconds at which its text changes, and the texts.
    struct Timer {
        private(set) var changes: [Int] = []
        private(set) var texts: [String] = []

        /// `tenth`: what it counts from.
        init(_ tenth: Int, from: Int, until: Int, late: Late, dice: inout Dice) {
            let date: Int = tenth * 100
            var second: Int = (from - date) / 1_000 - 1
            while date + second * 1_000 < until {
                let delay: Int = switch late {
                case .never: 0
                case .always: 100
                case .anyTime: Int.random(in: 0...100, using: &dice)
                }
                changes.append(date + second * 1_000 + delay)
                texts.append(DrawnFilmSeen.text(second))
                second += 1
            }
        }
    }

    /// One thing that is on the screen from `from` to `until`: the picture of one lane.
    struct Sight: Equatable {
        let lane: Int
        let channel: String
        let tenth: Int
        let from: Int
        let until: Int
    }

    /// What can be seen of `lanes` between two moments (ms): every lane wherever both its shutters let it through.
    static func sights(
        of lanes: [DrawnFilmLane], in channels: [String: DrawnFilm.Channel], from: Int, until: Int, late: [Late], seed: UInt64
    ) -> [Sight] {
        var dice = Dice(state: seed)
        return lanes.flatMap { lane -> [Sight] in
            func timer(_ tenth: Int, _ which: Int) -> Timer { Timer(tenth, from: from, until: until, late: late[which], dice: &dice) }
            let picture: Timer = timer(lane.picture, 0)
            let opens: Timer = timer(lane.opens, 1)
            let closes: Timer = timer(lane.closes, 2)
            let shown: [(String, Int)?] = picture.texts.map { Self.picture($0, channels).map { ($0.channel, $0.tenth) } }
            let isFull: [[Bool]] = [opens.texts.map(Self.isFull), closes.texts.map(Self.isFull)]
            // Every moment at which one of the three changes, in order; between two of them all three stand still.
            let moments: [Int] = Set(picture.changes + opens.changes + closes.changes + [from, until]).filter { $0 >= from && $0 <= until }.sorted()
            var at: [Int] = [0, 0, 0]
            func forward(_ timer: Timer, _ which: Int, to moment: Int) {
                while at[which] + 1 < timer.changes.count, timer.changes[at[which] + 1] <= moment { at[which] += 1 }
            }
            var sights: [Sight] = []
            for (moment, next) in zip(moments, moments.dropFirst()) {
                forward(picture, 0, to: moment)
                forward(opens, 1, to: moment)
                forward(closes, 2, to: moment)
                guard isFull[0][at[1]], isFull[1][at[2]] else { continue }
                let seen: (String, Int) = shown[at[0]] ?? ("nothing", -1)
                if let last = sights.last, last.until == moment, last.channel == seen.0, last.tenth == seen.1 {
                    sights[sights.count - 1] = Sight(lane: lane.id, channel: seen.0, tenth: seen.1, from: last.from, until: next)
                } else {
                    sights.append(Sight(lane: lane.id, channel: seen.0, tenth: seen.1, from: moment, until: next))
                }
            }
            return sights
        }
    }
}
