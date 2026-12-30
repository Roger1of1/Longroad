import Foundation
import Testing
@testable import SceneRendering

/// What became of the last timeline a drawn widget gave the system, and how much the next one holds (29 December 2026).
@Suite("The drawn widget's receipt: it begins with the lightest timeline there is, gets more with each that was drawn to its end, and less where one was not")
struct DrawnFigureReceiptTests {
    private static let came = Date(timeIntervalSince1970: 1_000)
    private static let made = Date(timeIntervalSince1970: 9_000)

    private static func receipt(
        _ weight: DrawnFigureWeight = .whole, build: String = "1", process: String = "a", most: DrawnFigureWeight = .whole,
        missed: [DrawnFigureWeight] = [], drawn: Range<Int> = 0..<0
    ) -> DrawnFigureReceipt {
        var receipt = DrawnFigureReceipt(
            build: build, made: made, process: process, next: DrawnFigureReceipt.Next(weight: weight, most: most, missed: missed, since: came),
            entries: 14, texts: 1_100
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

    @Test("a new widget and a new build begin with the lightest; one drawn to its end is followed by one a step heavier, whoever asks and however soon")
    func drawnToItsEnd() {
        #expect(Self.next(nil).weight == .bare && Self.next(Self.receipt(most: .light, missed: [.whole], drawn: 0..<14), build: "2")
            == DrawnFigureReceipt.Next(weight: .bare, since: Self.made.addingTimeInterval(900)))
        for process in ["a", "b"] {
            let after: [DrawnFigureWeight] = [.bare, .light, .whole].map { Self.next(Self.receipt($0, drawn: 0..<14), process: process).weight }
            #expect(after == [.light, .whole, .whole])
        }
        #expect(DrawnFigureWeight.allCases == DrawnFigureWeight.allCases.sorted() && DrawnFigureWeight.bare < .whole)
    }

    @Test("one that another process finds was not drawn to its end is followed by a lighter one; the second of that weight says how much this phone gets from then on")
    func endedOnTheWay() {
        let once = Self.next(Self.receipt(.whole, drawn: 0..<6))
        #expect(once.weight == .light && once.most == .whole && once.missed == [.whole], "one more try after the lighter one")
        let twice = Self.next(Self.receipt(.whole, missed: [.whole]))
        #expect(twice.weight == .light && twice.most == .light)
        #expect(Self.next(Self.receipt(.light, most: .light, missed: [.whole], drawn: 0..<14)).weight == .light, "no more than that")
        let light = Self.next(Self.receipt(.light, missed: [.light], drawn: 0..<13))
        #expect(light.weight == .bare && light.most == .bare)
        #expect(Self.next(Self.receipt(.bare, most: .bare, missed: [.light], drawn: 0..<14)).weight == .bare)
        // The lightest is tried again and again: there is nothing less, and once it is drawn there may be more.
        let bare = Self.next(Self.receipt(.bare, missed: [.bare]))
        #expect(bare.weight == .bare && bare.most == .whole && Self.next(Self.receipt(.bare, missed: [.bare], drawn: 0..<14)).weight == .light)
    }

    @Test("the process that made it may be drawing it yet, and says nothing")
    func tooSoonToSay() {
        for weight in DrawnFigureWeight.allCases {
            let next = Self.next(Self.receipt(weight, missed: [.light], drawn: 0..<6), process: "a")
            #expect(next.weight == weight && next.most == .whole && next.missed == [.light])
        }
    }

    @Test("whatever a phone bears, it comes to rest there within a few timelines, and nothing it did not draw comes more than twice",
          arguments: [[], [DrawnFigureWeight.bare], [.bare, .light], [.bare, .light, .whole]])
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
        let rest: DrawnFigureWeight = draws.max() ?? .bare
        #expect(given[0] == .bare && given.dropFirst(8).allSatisfy { $0 == rest }, "\(given)")
        for weight in DrawnFigureWeight.allCases where weight > .bare && !draws.contains(weight) {
            #expect(given.count { $0 == weight } <= 2, "\(weight): \(given)")
        }
    }

    @Test("while there may be more to give and the widget is new it asks again in five minutes; else its day says when")
    func asksSoon() {
        func soon(_ weight: DrawnFigureWeight, most: DrawnFigureWeight = .whole, after seconds: TimeInterval = 60) -> TimeInterval? {
            let now: Date = Self.came.addingTimeInterval(seconds)
            return DrawnFigureReceipt.Next(weight: weight, most: most, since: Self.came).soon(after: now)?.timeIntervalSince(now)
        }
        #expect(soon(.bare) == 300 && soon(.light) == 300 && soon(.whole) == nil)
        #expect(soon(.bare, most: .bare) == nil && soon(.light, most: .light) == nil && soon(.bare, most: .light) == 300)
        #expect(soon(.bare, after: 3_599) == 300 && soon(.bare, after: 3_600) == nil)
    }

    @Test("what the report says of its weight")
    func inWords() {
        #expect(Self.receipt(.light).weightInWords == "light" && Self.receipt(.whole, missed: [.whole]).weightInWords == "whole, missed whole")
        #expect(Self.receipt(.bare, most: .bare, missed: [.whole, .light]).weightInWords == "bare, missed whole and light, at most bare")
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

    @Test("it is kept as a file and read again")
    func kept() throws {
        var receipt = Self.receipt(.light, drawn: 0..<3)
        _ = receipt.drew(3, still: "fonts missing")
        #expect(try JSONDecoder().decode(DrawnFigureReceipt.self, from: JSONEncoder().encode(receipt)) == receipt)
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
