import Foundation
import Testing
import VitalsCore
@testable import WidgetCore

/// The twenty lanes of a film (1 January 2027, docs/plans/2027-01-01-widget-film.md, 3.1 and 3.2), looked at as a phone shows them
/// (`DrawnFilmSeen`): at every millisecond the picture that is due can be seen, or for the first tenth of a second the one before it, and nothing else.
@Suite("The widget's film: the lanes")
struct DrawnFilmPlaceTests {
    typealias Late = DrawnFilmSeen.Late

    private static let film: DrawnFilm = MadeUpFilm.film
    /// 1 January 2027, ten in the morning in Seattle, in tenths of a second since 1970.
    private static let ten: Int = 17_988_264_000
    private static let onTime: [Late] = [.never, .never, .never]

    /// Everything wrong with what can be seen of a channel from its film's tenth `first` on, a line for each tenth.
    private static func faults(
        _ age: FigureAgeLevel, _ name: String, from first: Int, for tenths: Int, late: [Late], seed: UInt64 = 1
    ) -> [String] {
        guard let channels = film.ages[age]?.channels, let channel = channels[name] else { return ["there is no \(name)"] }
        let origin: Int = ten - first
        let start: Int = ten * 100
        let sights: [DrawnFilmSeen.Sight] = DrawnFilmSeen.sights(
            of: channel.lanes(from: origin), in: channels, from: start, until: start + tenths * 100, late: late, seed: seed
        )
        var inTenth: [[DrawnFilmSeen.Sight]] = Array(repeating: [], count: tenths)
        for sight in sights {
            for tenth in (sight.from - start) / 100...(sight.until - 1 - start) / 100 { inTenth[tenth].append(sight) }
        }
        let isLate: Bool = late != onTime
        return inTenth.enumerated().compactMap { index, sights in
            let due: Int = channel.tenth(first + index)
            let before: Int = channel.tenth(first + index - 1)
            let begins: Int = start + index * 100
            guard sights.allSatisfy({ $0.channel == name && ($0.tenth == due || isLate && $0.tenth == before) }) else {
                return "\(name) \(first + index): \(sights.map { "\($0.channel) \($0.tenth)" }), due is \(due)"
            }
            // Somebody is there all the time, and on time it is the picture due, twice.
            var covered: Int = begins
            for sight in sights.sorted(by: { $0.from < $1.from }) where sight.from <= covered { covered = max(covered, sight.until) }
            guard covered >= begins + 100 else { return "\(name) \(first + index): nobody from \(covered - begins) ms on" }
            let isSeen: Bool = sights.contains { $0.tenth == due } || inTenth.dropFirst(index + 1).first?.contains { $0.tenth == due } == true
            guard isSeen || index + 1 == tenths else { return "\(name) \(first + index): \(due) is never seen" }
            let whole: Int = sights.count { $0.from <= begins && $0.until >= begins + 100 }
            return isLate || (sights.count == 2 && whole == 2) ? nil : "\(name) \(first + index): \(sights.count) lanes, \(whole) all the time"
        }
    }

    @Test("a text is written as the phone writes a timer's, and read as the font reads it")
    func texts() throws {
        #expect([7, 65, 3_600, 360_000, 1_234_567].map(DrawnFilmSeen.text) == ["0:07", "1:05", "1:00:00", "100:00:00", "342:56:07"])
        #expect(!DrawnFilmSeen.isFull("0:08") && DrawnFilmSeen.isFull("1:00:08") && !DrawnFilmSeen.isFull("1:00:07"))
        let channels: [String: DrawnFilm.Channel] = try #require(Self.film.ages[.child]?.channels)
        // Lane 0, the even seconds: value 0 is S[0], value 1 already what comes a second later, less a tenth.
        #expect(DrawnFilmSeen.picture("100:00:00", channels)?.tenth == 0 && DrawnFilmSeen.picture("100:00:01", channels)?.tenth == 19)
        // Lane 13 of the walk (hours 178 to 183), the odd seconds: a minute into the film's second round, and two seconds before the end of the first.
        let minutes: Int = try #require(channels["walk"]?.minutes)
        let (second, last): (String, String) = (String(format: "180:%02d:", minutes + 1), String(format: "180:%02d:58", minutes - 1))
        #expect(DrawnFilmSeen.picture(second + "01", channels)?.tenth == 613 && DrawnFilmSeen.picture(second + "02", channels)?.tenth == 632)
        #expect(DrawnFilmSeen.picture(last, channels)?.tenth == minutes * 600 - 8 && DrawnFilmSeen.picture("220:00:00", channels)?.channel == "walkTired")
        #expect(DrawnFilmSeen.picture("0:10", channels) == nil && DrawnFilmSeen.picture("99:59:59", channels) == nil)
    }

    @Test("on time: at every tenth exactly two lanes are open from its first millisecond to its last, and both show the picture that is due; in every channel of every age, as an entry begins, over the film's seam, over every hour and to the last tenth of the lanes' hours")
    func onTime() {
        for (age, all) in Self.film.ages {
            for (name, channel) in all.channels where !channel.parts.isEmpty {
                var windows: [Int] = [DrawnFilmPlace.begins, channel.length - 25, channel.life - 50]
                windows += (1..<channel.hours).map { $0 * DrawnFilm.Channel.tenthsAnHour - 25 }
                for first in windows {
                    #expect(Self.faults(age, name, from: first, for: 50, late: Self.onTime) == [], "\(age)")
                }
            }
        }
    }

    @Test("every timer up to a tenth of a second late, each change on its own: there is always somebody, and never another picture than the one due or the one before it", arguments: [
        [Late.anyTime, .anyTime, .anyTime], [.always, .always, .always], [.always, .never, .never], [.never, .always, .never],
        [.never, .never, .always], [.always, .always, .never], [.always, .never, .always], [.never, .always, .always],
    ])
    func late(late: [Late]) {
        for (age, all) in Self.film.ages {
            for (name, channel) in all.channels where !channel.parts.isEmpty {
                for (seed, first) in [DrawnFilmPlace.begins, channel.length - 25, channel.life - 50].enumerated() {
                    #expect(Self.faults(age, name, from: first, for: 50, late: late, seed: UInt64(seed)) == [], "\(age) \(late)")
                }
            }
        }
    }

    @Test("the full hour of a film, tenth by tenth, and a good way into the next one", arguments: [
        (FigureAgeLevel.child, [Late.never, .never, .never]), (.old, [.anyTime, .anyTime, .anyTime]),
    ])
    func fullHour(age: FigureAgeLevel, late: [Late]) {
        #expect(Self.faults(age, "walk", from: DrawnFilmPlace.begins, for: DrawnFilm.Channel.tenthsAnHour + 600, late: late) == [])
    }

    @Test("an entry begins where every lane is in its own hour, its timers count from the past, and the same place gives the same timers")
    func places() throws {
        for (_, all) in Self.film.ages {
            for (name, channel) in all.channels where !channel.parts.isEmpty {
                for tenth in [0, 9, 10, 11, channel.length - 1, channel.length, -1] {
                    let place = DrawnFilmPlace(channel: name, of: channel, at: tenth, now: Self.ten)
                    let passed: Int = place.passed(at: Self.ten)
                    #expect(channel.tenth(passed) == channel.tenth(tenth) && passed >= DrawnFilmPlace.begins && passed < channel.length + DrawnFilmPlace.begins)
                    #expect(place.ends(channel) == Self.ten - passed + channel.hours * 36_000)
                    let lanes: [DrawnFilmLane] = channel.lanes(from: place.origin)
                    #expect(lanes.map(\.id) == Array(0..<20) && lanes == channel.lanes(from: place.origin))
                    for lane in lanes {
                        let hour: Int = (Self.ten - lane.picture) / DrawnFilm.Channel.tenthsAnHour
                        #expect(hour == channel.firstHour(lane: lane.id) && lane.opens < Self.ten - 35_000 && lane.closes == lane.opens - 8)
                    }
                }
            }
        }
        let frames: DrawnFilm.Channel = try #require(Self.film.channel(.child, "frames"))
        #expect(frames.lanes(from: Self.ten).isEmpty)
        #expect(DrawnFilmLane.tenth(DrawnFilmLane.date(Self.ten + 7)) == Self.ten + 7)
        #expect(DrawnFilmLane.tenth(DrawnFilmLane.date(Self.ten).addingTimeInterval(0.099)) == Self.ten)
    }
}
