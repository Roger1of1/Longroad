import Foundation
import Testing
@testable import AppPresentation

/// Where a projection's end value goes (U-8): beside the line's end while the line keeps half the width, else over the end; the
/// label always inside the frame, never cut. Widths are the Mac's at the default text size and larger, rounded (the hub's road
/// card is about 329 pt inside on a 393-pt phone; "~25,000" in Reddit Mono 19 is about 80 pt, "约 25,000" about 100 pt). Pure
/// types only: also built and run on Linux.
@Suite("ProjectionLabelFit: beside or over the line's end, always inside")
struct ProjectionLabelFitTests {

    /// The hub's gap and end allowance.
    private static let gap: Double = 10
    private static let allowance: Double = 6

    private static func fit(_ width: Double, label: Double, reference: Double) -> ProjectionLabelFit.Fit {
        ProjectionLabelFit.fit(width: width, labelWidth: label, referenceWidth: reference, gap: gap, endAllowance: allowance)
    }

    @Test("Beside at the default size in both languages: the label ends at the frame's edge, 10 pt after the line")
    func besideByDefault() {
        for (label, reference) in [(68.0, 80.0), (88.0, 100.0)] {
            let fit = Self.fit(329, label: label, reference: reference)
            #expect(fit.placement == .beside)
            #expect(fit.plotWidth == 329 - 10 - reference)
            let leading: Double = fit.labelLeading(width: label, frameWidth: 329, gap: Self.gap)
            #expect(leading == fit.plotWidth + 10)
            #expect(leading + label <= 329, "the label ends inside the frame")
        }
    }

    @Test("The room is the wider of the label and the five-digit reference: 9,100 and 25,000 leave the plot the same width")
    func calmAcrossDigitCounts() {
        let four = Self.fit(329, label: 88, reference: 100)
        let five = Self.fit(329, label: 100, reference: 100)
        #expect(four.plotWidth == five.plotWidth)
        #expect(four.labelRoom == 100 && five.labelRoom == 100)
        // A six-digit projection is wider than the reference and takes its own room.
        let six = Self.fit(329, label: 112, reference: 100)
        #expect(six.plotWidth == 329 - 10 - 112)
    }

    @Test("Over the end when the line would keep less than half the width: the plot takes the frame less the ring")
    func aboveAtLargeSizes() {
        // About AX1 in Chinese: "约 25,000" near 160 pt.
        let fit = Self.fit(329, label: 150, reference: 160)
        #expect(fit.placement == .above)
        #expect(fit.plotWidth == 329 - 6)
        let leading: Double = fit.labelLeading(width: 150, frameWidth: 329, gap: Self.gap)
        #expect(leading == 329 - 150, "the label's trailing edge is the frame's")
    }

    @Test("Exactly half the width still fits beside; a point less goes over the end")
    func threshold() {
        // 200 wide, gap 10: a 90-pt label leaves exactly 100.
        #expect(Self.fit(200, label: 90, reference: 0).placement == .beside)
        #expect(Self.fit(200, label: 90, reference: 0).plotWidth == 100)
        #expect(Self.fit(200, label: 91, reference: 0).placement == .above)
    }

    @Test("A label wider than the frame starts at the frame's leading edge and is not cut")
    func widerThanTheFrame() {
        let fit = Self.fit(120, label: 150, reference: 150)
        #expect(fit.placement == .above)
        #expect(fit.labelLeading(width: 150, frameWidth: 120, gap: Self.gap) == 0)
        #expect(fit.labelRoom == 150)
    }

    @Test("Nothing measured yet, or not finite: no width for the plot, the label over the end")
    func degenerate() {
        let empty = Self.fit(0, label: 80, reference: 80)
        #expect(empty.placement == .above && empty.plotWidth == 0)
        let infinite = ProjectionLabelFit.fit(
            width: .infinity, labelWidth: .nan, referenceWidth: -4, gap: Self.gap, endAllowance: Self.allowance
        )
        #expect(infinite.placement == .above && infinite.plotWidth == 0 && infinite.labelRoom == 0)
    }

    @Test("A value beside the end near the plot's top grows the frame by what reaches over it; one in the middle does not")
    func overhang() {
        // The hub's plot at the default size: 64 pt, the value 25 pt tall, the end 5% down a 42-pt line area (centre about 7).
        let high = ProjectionLabelFit.overhang(valueHeight: 25, centreY: 7, plotHeight: 64)
        #expect(high.top == 5.5 && high.bottom == 0)
        let middle = ProjectionLabelFit.overhang(valueHeight: 25, centreY: 30, plotHeight: 64)
        #expect(middle.top == 0 && middle.bottom == 0)
        let low = ProjectionLabelFit.overhang(valueHeight: 25, centreY: 60, plotHeight: 64)
        #expect(low.top == 0 && low.bottom == 8.5)
        let nothing = ProjectionLabelFit.overhang(valueHeight: .nan, centreY: .infinity, plotHeight: 64)
        #expect(nothing.top == 0 && nothing.bottom == 0)
    }

    @Test("The reference number has five digits")
    func reference() {
        #expect(String(ProjectionLabelFit.referenceSteps).count == 5)
    }
}
