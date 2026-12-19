import Testing
@testable import AppPresentation

/// The tour's picture gives way so the page fits one screen (U-10). Pure: also built and run on Linux.
@Suite("TourExampleSize: the tour's picture gives way so the page fits")
struct TourExampleSizeTests {

    @Test("Not measured yet: the natural height, 386 : 204")
    func natural() {
        let layout = TourExampleSize.layout(width: 386, visible: 0, rest: 0, lead: 0)
        #expect(abs(layout.height - 204) < 1e-9)
        #expect(layout.showsLead)
    }

    @Test("Room enough: the natural height; less room: what is left")
    func room() {
        #expect(TourExampleSize.layout(width: 386, visible: 650, rest: 420, lead: 58).height == 204)
        let tight = TourExampleSize.layout(width: 359, visible: 529, rest: 380, lead: 58)
        #expect(tight.height == 149)
        #expect(tight.showsLead)
    }

    @Test("Too little room for the least height: the lead gives way first")
    func leadGivesWay() {
        let layout = TourExampleSize.layout(width: 359, visible: 529, rest: 430, lead: 58)
        #expect(!layout.showsLead)
        #expect(layout.height == 157)
    }

    @Test("Not even then: the least height with the lead, and the page scrolls")
    func scrolls() {
        let layout = TourExampleSize.layout(width: 359, visible: 529, rest: 600, lead: 58)
        #expect(layout.showsLead)
        #expect(layout.height == TourExampleSize.minimumHeight)
    }
}
