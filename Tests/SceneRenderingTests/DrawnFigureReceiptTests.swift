import Foundation
import Testing
@testable import SceneRendering

/// What became of the last timeline a drawn widget gave the system, and how much the next one holds (29 December 2026).
@Suite("The drawn widget's receipt: a timeline the phone did not draw to its end is followed by a lighter one")
struct DrawnFigureReceiptTests {
    private static func receipt(
        _ weight: DrawnFigureWeight = .whole, build: String = "1", process: String = "a", isFirm: Bool = false, drawn: Range<Int> = 0..<0
    ) -> DrawnFigureReceipt {
        var receipt = DrawnFigureReceipt(
            build: build, made: Date(timeIntervalSince1970: 0), process: process, weight: weight, isFirm: isFirm, entries: 14, texts: 1_100
        )
        for place in drawn { _ = receipt.drew(place, still: nil) }
        return receipt
    }

    private static func next(_ last: DrawnFigureReceipt?, build: String = "1", process: String = "b") -> String {
        let next = DrawnFigureReceipt.next(after: last, build: build, process: process)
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

    @Test("a new widget and a new build begin with the whole day; what was drawn to its end stays as it is")
    func drawnToItsEnd() {
        #expect(Self.next(nil) == "whole" && Self.next(Self.receipt(.light, build: "0")) == "whole")
        for weight in DrawnFigureWeight.allCases {
            #expect(Self.next(Self.receipt(weight, drawn: 0..<14)) == weight.rawValue)
        }
    }

    @Test("a process that ended before the last entry was drawn: about half as much next; the one that is still there may be drawing it yet")
    func endedOnTheWay() {
        #expect(Self.next(Self.receipt(drawn: 0..<6)) == "light" && Self.next(Self.receipt()) == "light")
        #expect(Self.next(Self.receipt(drawn: 0..<6), process: "a") == "whole")
        #expect(Self.next(Self.receipt(.light, drawn: 0..<2), process: "a") == "light")
    }

    @Test("where the light one is not drawn to its end either it is not the weight: the whole day again, and nothing else is tried with this build")
    func notTheWeight() {
        #expect(Self.next(Self.receipt(.light, drawn: 0..<2)) == "whole, firm")
        #expect(Self.next(Self.receipt(.whole, isFirm: true, drawn: 0..<2)) == "whole, firm")
        #expect(Self.next(Self.receipt(.whole, isFirm: true), build: "2") == "whole")
    }

    @Test("it is kept as a file and read again")
    func kept() throws {
        var receipt = Self.receipt(.light, drawn: 0..<3)
        _ = receipt.drew(3, still: "fonts missing")
        #expect(try JSONDecoder().decode(DrawnFigureReceipt.self, from: JSONEncoder().encode(receipt)) == receipt)
    }
}
