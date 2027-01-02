import Foundation
import Testing
@testable import SceneRendering

/// What became of the last timeline a drawn widget gave the system, and how much the next one holds (29 December 2026; from the whole down since
/// 1 January 2027).
@Suite("The drawn widget's receipt: it begins with the whole, gets less where a timeline was not drawn to its end, and is given more again where it was")
struct DrawnFigureReceiptTests {
    private static let came = Date(timeIntervalSince1970: 1_000)
    private static let made = Date(timeIntervalSince1970: 9_000)

    private static func receipt(
        _ weight: DrawnFigureWeight = .whole, build: String = "1", process: String = "a", most: DrawnFigureWeight = .whole,
        missed: [DrawnFigureWeight] = [], drawn: Range<Int> = 0..<0
    ) -> DrawnFigureReceipt {
        var receipt = DrawnFigureReceipt(
            build: build, made: made, process: process,
            next: DrawnFigureReceipt.Next(weight: weight, most: most, missed: missed, since: came, hasDrawn: false), entries: 14, texts: 1_100
        )
        for place in drawn { _ = receipt.drew(place, still: nil) }
        return receipt
    }

    private static func next(_ last: DrawnFigureReceipt?, build: String = "1", process: String = "b") -> DrawnFigureReceipt.Next {
        DrawnFigureReceipt.next(after: last, build: build, process: process, now: made.addingTimeInterval(900))
    }

    @Test("an entry counts once, whatever light and ink it is drawn in; the last one says that the system came to its end")
    func entriesDrawn() {
        var receipt = Self.receipt()
        #expect(receipt.drew(0, still: "starting up") && !receipt.drew(0, still: nil) && receipt.still == "starting up")
        #expect(receipt.drew(1, still: nil) && receipt.still == nil && receipt.drawn == [0, 1] && !receipt.isDrawnWhole)
        #expect(!receipt.drew(14, still: nil) && !receipt.drew(-1, still: nil), "no entry of this timeline")
        #expect(receipt.drew(13, still: nil) && receipt.isDrawnWhole)
        #expect(Self.receipt(drawn: 0..<14).isDrawnWhole && !Self.receipt(drawn: 0..<13).isDrawnWhole)
    }

    @Test("a new widget and a new build begin with the whole; one drawn to its end is followed by one a step heavier, whoever asks and however soon")
    func drawnToItsEnd() {
        #expect(Self.next(nil).weight == .whole && Self.next(Self.receipt(.oneEntry, most: .oneEntry, missed: [.whole], drawn: 0..<14), build: "2")
            == DrawnFigureReceipt.Next(weight: .whole, since: Self.made.addingTimeInterval(900), pace: .first, hasDrawn: false))
        for process in ["a", "b"] {
            let after: [DrawnFigureWeight] = DrawnFigureWeight.allCases.map { Self.next(Self.receipt($0, drawn: 0..<14), process: process).weight }
            #expect(after == [.stillGround, .whole, .whole])
        }
        #expect(DrawnFigureWeight.allCases == DrawnFigureWeight.allCases.sorted() && DrawnFigureWeight.oneEntry < .whole)
        #expect(DrawnFigureWeight.allCases.map(\.groundMoves) == [false, false, true])
    }

    @Test("one that another process finds was not drawn to its end is followed by a lighter one; the second of that weight, one after the other, says how much this phone gets from then on")
    func endedOnTheWay() {
        let once = Self.next(Self.receipt(.whole, drawn: 0..<6))
        #expect(once.weight == .stillGround && once.most == .whole && once.missed == [.whole], "one more try after the lighter one")
        let again = Self.next(Self.receipt(.stillGround, missed: [.whole], drawn: 0..<14))
        #expect(again.weight == .whole && again.missed == [.whole])
        let twice = Self.next(Self.receipt(.whole, missed: [.whole]))
        #expect(twice.weight == .stillGround && twice.most == .stillGround)
        #expect(Self.next(Self.receipt(.stillGround, most: .stillGround, missed: [.whole], drawn: 0..<14)).weight == .stillGround, "no more than that")
        let still = Self.next(Self.receipt(.stillGround, missed: [.stillGround], drawn: 0..<13))
        #expect(still.weight == .oneEntry && still.most == .oneEntry)
        #expect(Self.next(Self.receipt(.oneEntry, most: .oneEntry, missed: [.stillGround], drawn: 0..<14)).weight == .oneEntry)
        // The lightest is tried again and again: there is nothing less, and once it is drawn there may be more.
        let one = Self.next(Self.receipt(.oneEntry, missed: [.oneEntry]))
        #expect(one.weight == .oneEntry && one.most == .whole)
        #expect(Self.next(Self.receipt(.oneEntry, missed: [.oneEntry], drawn: 0..<14)).weight == .stillGround)
    }

    @Test("a process that ended for another reason costs the widget nothing for long: what is drawn the next time is not held against it any more")
    func anAccident() {
        var receipt: DrawnFigureReceipt?
        var given: [DrawnFigureWeight] = []
        for number in 0..<60 {
            let next = DrawnFigureReceipt.next(after: receipt, build: "1", process: "\(number)", now: Self.made)
            given.append(next.weight)
            var made = DrawnFigureReceipt(build: "1", made: Self.made, process: "\(number)", next: next, entries: 4, texts: 240)
            // Every fifth one is not drawn to its end, whatever it holds.
            if number % 5 != 4 { _ = made.drew(3, still: nil) }
            receipt = made
        }
        #expect(given.count { $0 == .whole } == 49 && given.count { $0 == .stillGround } == 11 && receipt?.most == .whole, "\(given)")
    }

    @Test("the first ones of a widget or a build come quickly after each other and are short, until one is drawn to its end or the hour is over; after that only the one after a timeline that was not drawn comes soon")
    func howSoon() {
        typealias Pace = DrawnFigureReceipt.Next.Pace
        /// The pace of every timeline of a widget that asks when it is told to: after five minutes, or after two hours. `draws`: whether the phone does.
        func paces(_ count: Int, draws: (Int) -> Bool) -> [Pace] {
            var (receipt, now): (DrawnFigureReceipt?, Date) = (nil, Self.came)
            return (0..<count).map { number in
                let next = DrawnFigureReceipt.next(after: receipt, build: "1", process: "\(number)", now: now)
                var made = DrawnFigureReceipt(build: "1", made: now, process: "\(number)", next: next, entries: 2, texts: 240)
                if draws(number) { _ = made.drew(1, still: nil) }
                receipt = made
                now += next.pace == .usual ? 7_200 : 300
                return next.pace
            }
        }
        #expect(paces(5) { _ in true } == [.first, .usual, .usual, .usual, .usual])
        #expect(paces(6) { $0 > 1 } == [.first, .first, .first, .usual, .usual, .usual], "the third one was drawn")
        #expect(paces(6) { $0 != 3 } == [.first, .usual, .usual, .usual, .soon, .usual], "one in between was not")
        // Nothing is ever drawn: short ones for an hour, and after that the day's, as light as they are by then.
        let none: [Pace] = paces(20) { _ in false }
        #expect(none == Array(repeating: .first, count: 12) + Array(repeating: .usual, count: 8))
        // None any more: each lighter one comes soon, and where there is nothing lighter the next one comes as on any day.
        #expect(paces(6) { $0 < 1 } == [.first, .usual, .soon, .soon, .usual, .usual])
        // Another build has just come, however much was drawn of the last one; and a receipt that says so goes through the file.
        #expect(Self.next(Self.receipt(drawn: 0..<14), build: "2").pace == .first)
    }

    @Test("the process that made the last one may be drawing it for a minute yet; after that it was not drawn, and the next one comes soon")
    func stillDrawing() throws {
        let given = DrawnFigureReceipt.Next(weight: .whole, since: Self.came, hasDrawn: true)
        let last = DrawnFigureReceipt(build: "1", made: Self.made, process: "a", next: given, entries: 4, texts: 400)
        func pace(_ seconds: TimeInterval, _ process: String) -> DrawnFigureReceipt.Next.Pace {
            DrawnFigureReceipt.next(after: last, build: "1", process: process, now: Self.made.addingTimeInterval(seconds)).pace
        }
        #expect(pace(0.4, "a") == .usual && pace(59, "a") == .usual && pace(61, "a") == .soon && pace(0.4, "b") == .soon)
        let lightest: DrawnFigureReceipt.Next = Self.next(Self.receipt(.oneEntry, missed: [.whole, .stillGround]))
        #expect(lightest.pace == .usual && lightest.weight == .oneEntry, "there is nothing lighter to hurry to")
        let data: Data = try JSONEncoder().encode(last)
        let kept: DrawnFigureReceipt = try JSONDecoder().decode(DrawnFigureReceipt.self, from: data)
        #expect(DrawnFigureReceipt.next(after: kept, build: "1", process: "b", now: Self.came.addingTimeInterval(600)).hasDrawn)
    }

    @Test("twenty-four hours in which nothing is ever said to be drawn use up no more than the day's allowance, whoever asks and whether anything can be kept")
    func nobodyEverSays() {
        func timelines(process: (Int) -> String, keeps: Bool = true) -> Int {
            var (receipt, now, count): (DrawnFigureReceipt?, Date, Int) = (nil, Self.came, 0)
            while now < Self.came.addingTimeInterval(86_400) {
                let next = DrawnFigureReceipt.next(after: receipt, build: "1", process: process(count), keeps: keeps, now: now)
                receipt = keeps ? DrawnFigureReceipt(build: "1", made: now, process: process(count), next: next, entries: 2, texts: 240) : nil
                count += 1
                // (As soon as a day ever asks: after an hour.)
                now += next.pace == .usual ? 3_600 : 300
            }
            return count
        }
        let most = 12 + 3 + 24
        #expect(timelines { "\($0)" } <= most && timelines { _ in "a" } <= most)
        #expect(timelines(process: { "\($0)" }, keeps: false) == 24, "no file can be written: nobody will ever say it")
    }

    @Test("the process that made it may be drawing it yet, and says nothing for a minute; after that it was not drawn, whoever asks")
    func tooSoonToSay() {
        for weight in DrawnFigureWeight.allCases {
            let last: DrawnFigureReceipt = Self.receipt(weight, drawn: 0..<6)
            let soon = DrawnFigureReceipt.next(after: last, build: "1", process: "a", now: Self.made.addingTimeInterval(40))
            #expect(soon.weight == weight && soon.most == .whole && soon.missed == [])
            let later: [DrawnFigureReceipt.Next] = ["a", "b"].map { Self.next(last, process: $0) }
            #expect(later[0] == later[1] && later[0].weight == weight.less && later[0].missed == [weight])
        }
    }

    @Test("whatever a phone bears, it comes to rest there within a few timelines, and nothing it did not draw comes more than twice",
          arguments: [[], [DrawnFigureWeight.oneEntry], [.oneEntry, .stillGround], [.oneEntry, .stillGround, .whole]])
    func comesToRest(draws: [DrawnFigureWeight]) {
        var receipt: DrawnFigureReceipt?
        var given: [DrawnFigureWeight] = []
        for number in 0..<40 {
            let next = DrawnFigureReceipt.next(after: receipt, build: "1", process: "\(number)", now: Self.made)
            given.append(next.weight)
            var made = DrawnFigureReceipt(build: "1", made: Self.made, process: "\(number)", next: next, entries: 4, texts: 240)
            if draws.contains(next.weight) { _ = made.drew(3, still: nil) }
            receipt = made
        }
        let rest: DrawnFigureWeight = draws.max() ?? .oneEntry
        #expect(given[0] == .whole && given.dropFirst(5).allSatisfy { $0 == rest }, "\(given)")
        for weight in DrawnFigureWeight.allCases where weight > .oneEntry && !draws.contains(weight) {
            #expect(given.count { $0 == weight } <= 2, "\(weight): \(given)")
        }
    }

    @Test("what the report says of its weight")
    func inWords() {
        #expect(Self.receipt(.stillGround).weightInWords == "still ground" && Self.receipt(.whole, missed: [.whole]).weightInWords == "whole, missed whole")
        #expect(Self.receipt(.oneEntry, most: .oneEntry, missed: [.whole, .stillGround]).weightInWords
            == "one entry, missed whole and still ground, at most one entry")
    }

    @Test("since when the widget has been here goes from timeline to timeline; a new build has just come, and no clock puts it into the future")
    func since() {
        let now: Date = Self.made.addingTimeInterval(900)
        #expect(DrawnFigureReceipt.next(after: Self.receipt(), build: "1", process: "b", now: now).since == Self.came)
        #expect(DrawnFigureReceipt.next(after: Self.receipt(), build: "2", process: "b", now: now).since == now)
        #expect(DrawnFigureReceipt.next(after: nil, build: "1", process: "b", now: now).since == now)
        let back: Date = Self.came.addingTimeInterval(-60)
        #expect(DrawnFigureReceipt.next(after: Self.receipt(), build: "1", process: "b", now: back).since == back)
    }

    @Test("it is kept as a file and read again, one of before the first short timelines too; one of the clips' days, whose weights were others, is none")
    func kept() throws {
        var receipt = Self.receipt(.stillGround, drawn: 0..<3)
        _ = receipt.drew(3, still: "fonts missing")
        let data: Data = try JSONEncoder().encode(receipt)
        #expect(try JSONDecoder().decode(DrawnFigureReceipt.self, from: data) == receipt)
        let old: String = String(decoding: data, as: UTF8.self).replacingOccurrences(of: "still ground", with: "light")
        #expect((try? JSONDecoder().decode(DrawnFigureReceipt.self, from: Data(old.utf8))) == nil && old.contains("light"))
        // (The app lists it in its report. It does not say whether one before it was drawn.)
        var fields: [String: Any] = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(fields.removeValue(forKey: "hadDrawn") != nil)
        let before: DrawnFigureReceipt = try JSONDecoder().decode(DrawnFigureReceipt.self, from: JSONSerialization.data(withJSONObject: fields))
        #expect(before.drawn == receipt.drawn && before.since == receipt.since && !Self.next(before).hasDrawn)
    }

    @Test("he is given without his day where two processes in a row did not come back with it, and the day is read again after that")
    func aDayThatCannotBeRead() {
        let first = DrawnFigureReading(after: nil, build: "7", process: "a")
        #expect(first.lost == 0 && !first.isWithoutDay)
        // Asked twice at once: the same process has not died.
        #expect(DrawnFigureReading(after: first, build: "7", process: "a") == first)
        let second = DrawnFigureReading(after: first, build: "7", process: "b")
        #expect(second.lost == 1 && !second.isWithoutDay, "one may have been ended for any reason")
        let third = DrawnFigureReading(after: second, build: "7", process: "c")
        #expect(third.lost == 2 && third.isWithoutDay)
        // (The mark goes with every answer, this one's too: the next one reads the day.)
        #expect(!DrawnFigureReading(after: nil, build: "7", process: "c").isWithoutDay)
        #expect(!DrawnFigureReading(after: third, build: "8", process: "d").isWithoutDay, "another build may be able to")
    }
}
