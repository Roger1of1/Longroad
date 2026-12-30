import Foundation
import Testing
@testable import SceneRendering

/// What became of the last timeline a drawn widget gave the system, and how much the next one holds (29 December 2026).
@Suite("The drawn widget's receipt: it begins with a light timeline, and a phone that did not draw a whole one to its end gets light ones")
struct DrawnFigureReceiptTests {
    private static let came = Date(timeIntervalSince1970: 1_000)
    private static let made = Date(timeIntervalSince1970: 9_000)

    private static func receipt(
        _ weight: DrawnFigureWeight = .whole, build: String = "1", process: String = "a", isFirm: Bool = false, drawn: Range<Int> = 0..<0
    ) -> DrawnFigureReceipt {
        var receipt = DrawnFigureReceipt(
            build: build, made: made, process: process, next: DrawnFigureReceipt.Next(weight: weight, isFirm: isFirm, since: came),
            entries: 14, texts: 1_100
        )
        for place in drawn { _ = receipt.drew(place, still: nil) }
        return receipt
    }

    private static func next(_ last: DrawnFigureReceipt?, build: String = "1", process: String = "b", after seconds: TimeInterval = 900) -> String {
        let next = DrawnFigureReceipt.next(after: last, build: build, process: process, now: made.addingTimeInterval(seconds))
        return next.weight.rawValue + (next.isFirm ? ", firm" : "")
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

    @Test("a new widget and a new build begin light; once a light one was drawn to its end the whole day follows, and stays")
    func drawnToItsEnd() {
        #expect(Self.next(nil) == "light" && Self.next(Self.receipt(drawn: 0..<14), build: "2") == "light")
        for weight in DrawnFigureWeight.allCases {
            #expect(Self.next(Self.receipt(weight, drawn: 0..<14)) == "whole")
            #expect(Self.next(Self.receipt(weight, drawn: 0..<14), process: "a", after: 1) == "whole")
        }
    }

    @Test("a process that ended before the last entry of a whole one was drawn: light ones from there on, for this build")
    func endedOnTheWay() {
        #expect(Self.next(Self.receipt(drawn: 0..<6)) == "light, firm" && Self.next(Self.receipt()) == "light, firm")
        #expect(Self.next(Self.receipt(.light, isFirm: true, drawn: 0..<14)) == "light, firm")
        #expect(Self.next(Self.receipt(.light, isFirm: true), build: "2") == "light")
    }

    @Test("nothing is judged too soon: the same process may be drawing it yet, one overtaken within a minute had no time, and a light one is tried again")
    func tooSoonToSay() {
        #expect(Self.next(Self.receipt(drawn: 0..<6), process: "a") == "whole")
        #expect(Self.next(Self.receipt(drawn: 0..<6), after: 59) == "whole" && Self.next(Self.receipt(drawn: 0..<6), after: -5) == "whole")
        #expect(Self.next(Self.receipt(.light, drawn: 0..<2)) == "light" && Self.next(Self.receipt(.light, drawn: 0..<2), process: "a") == "light")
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
}
