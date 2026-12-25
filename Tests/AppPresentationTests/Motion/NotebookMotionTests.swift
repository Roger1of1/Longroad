import Foundation
import Testing
@testable import AppPresentation

/// The notebook's motion numbers (docs/specs/notebook-motion.md): the timing curves and springs, the rules every token keeps
/// (no bounce, nothing longer than a second, the decided ranges), the ink's beats, the stagger and the opening's schedule.
/// Foundation only, so tools/linux-check runs them on Linux.
@Suite("Notebook motion: curves, springs and the rules the numbers keep")
struct NotebookMotionTests {

    /// Every curve the tokens name.
    static let curves: [(name: String, curve: MotionCurve)] = [
        ("Ink.stroke", NotebookMotion.Ink.stroke), ("Ink.projection", NotebookMotion.Ink.projection),
        ("Ink.marks", NotebookMotion.Ink.marks), ("Ink.noteWords", NotebookMotion.Ink.noteWords),
        ("Ink.noteArrow", NotebookMotion.Ink.noteArrow), ("Ink.mark", NotebookMotion.Ink.mark),
        ("Ink.ring", NotebookMotion.Ink.ring), ("Ink.wash", NotebookMotion.Ink.wash),
        ("Number.settle", NotebookMotion.Number.settle), ("Number.change", NotebookMotion.Number.change),
        ("Paper.fold", NotebookMotion.Paper.fold), ("Stamp.press", NotebookMotion.Stamp.press),
        ("Opening.bloom", NotebookMotion.Opening.bloom), ("Reduced.fade", NotebookMotion.Reduced.fade),
        ("Answer.words", NotebookMotion.Answer.words),
        ("Sample.dissolve", NotebookMotion.Sample.dissolve),
        ("Sample.reducedDissolve", NotebookMotion.Sample.reducedDissolve), ("Sample.ownDay", NotebookMotion.Sample.ownDay),
        ("Sample.pageChange", NotebookMotion.Sample.pageChange),
    ]

    /// Every spring the tokens name.
    static let springs: [(name: String, spring: MotionSpring)] = [
        ("Paper.settle", NotebookMotion.Paper.settle), ("Stamp.release", NotebookMotion.Stamp.release),
        ("Pull.handOff", NotebookMotion.Pull.handOff),
    ]

    @Test("A curve starts at 0, ends at 1, never goes back and never past its end")
    func curvesAreMonotonicWithoutOvershoot() {
        for (name, curve) in Self.curves {
            #expect(curve.value(at: 0) == 0 && curve.value(at: 1) == 1, "\(name)")
            #expect(curve.value(at: -0.5) == 0 && curve.value(at: 1.5) == 1 && curve.value(at: .nan) == 0, "\(name)")
            var last: Double = 0
            for step in 0...200 {
                let value: Double = curve.value(at: Double(step) / 200)
                #expect(value >= last - 1e-9 && value <= 1 + 1e-9, "\(name) at \(step)")
                last = value
            }
        }
    }

    @Test("The two ease-outs against values worked out independently (curves.py of 10 November 2026); the linear curve is the identity")
    func curveValues() {
        let easeOut = MotionCurve.easeOut(1)
        let strong = MotionCurve.strongEaseOut(1)
        let expected: [(at: Double, easeOut: Double, strong: Double)] = [
            (0.1, 0.2705, 0.4944), (0.25, 0.5943, 0.8256), (1.0 / 3, 0.7174, 0.9029), (0.5, 0.8729, 0.9718), (0.75, 0.9756, 0.9977),
        ]
        for row in expected {
            #expect(abs(easeOut.value(at: row.at) - row.easeOut) < 0.0002, "easeOut at \(row.at)")
            #expect(abs(strong.value(at: row.at) - row.strong) < 0.0002, "strongEaseOut at \(row.at)")
        }
        let linear = MotionCurve.linear(2)
        for step in 0...20 {
            let fraction: Double = Double(step) / 20
            #expect(abs(linear.value(at: fraction) - fraction) < 1e-9)
        }
        #expect(abs(linear.value(after: 0.5) - 0.25) < 1e-9, "half a second into two")
        #expect(MotionCurve.easeOut(0).value(after: 0) == 1, "a curve of no length is already over")
        #expect(MotionCurve.easeOut(0.7) == NotebookMotion.Ink.stroke)
    }

    @Test("An ease-out is ahead of an even pace all the way; the strong one is most of the way in the first third")
    func easeOutLeads() {
        for step in 1..<20 {
            let fraction: Double = Double(step) / 20
            #expect(MotionCurve.easeOut(1).value(at: fraction) > fraction)
            #expect(MotionCurve.strongEaseOut(1).value(at: fraction) > MotionCurve.easeOut(1).value(at: fraction))
        }
        #expect(MotionCurve.strongEaseOut(1).value(at: 1.0 / 3) > 0.9)
    }

    @Test("The notebook's springs are critically damped: no overshoot, never past the end, at rest within a second")
    func springsDoNotBounce() {
        for (name, spring) in Self.springs {
            #expect(spring.dampingFraction == 1 && spring.overshoot == 0, "\(name)")
            #expect(spring.value(after: 0) == 0 && spring.value(after: -1) == 0, "\(name)")
            var last: Double = 0
            for step in 0...400 {
                let value: Double = spring.value(after: Double(step) / 200)
                #expect(value >= last - 1e-12 && value <= 1, "\(name) at \(step)")
                last = value
            }
            #expect(spring.settlingTime() <= NotebookMotion.longestAnimation, "\(name)")
        }
    }

    @Test("The paper spring: about 0.38 s (half way by 0.1 s, 98.6 % at its response, at rest after 0.56 s); a spring below 1 would overshoot")
    func paperSpring() {
        let paper = NotebookMotion.Paper.settle
        #expect(paper.response == 0.38)
        #expect(abs(paper.value(after: 0.1) - 0.4922) < 0.0005)
        #expect(abs(paper.value(after: 0.19) - 0.821) < 0.0005)
        #expect(abs(paper.value(after: 0.38) - 0.9864) < 0.0005)
        #expect(abs(paper.settlingTime() - 0.5586) < 0.002)
        #expect(abs(NotebookMotion.Stamp.release.settlingTime() - 0.3675) < 0.002)
        let bouncy = MotionSpring(response: 0.38, dampingFraction: 0.5)
        #expect(abs(bouncy.overshoot - 0.16303) < 0.0001, "the formula sees a bounce where there is one")
        var peak: Double = 0
        for step in 0...400 { peak = max(peak, bouncy.value(after: Double(step) / 400)) }
        #expect(abs(peak - 1 - bouncy.overshoot) < 0.001)
        #expect(MotionSpring(response: 0.38, dampingFraction: 3).value(after: 0.1) == paper.value(after: 0.1), "above 1 reads as 1")
    }

    @Test("No single animation runs longer than a second")
    func nothingLongerThanASecond() {
        #expect(NotebookMotion.longestAnimation == 1)
        for (name, curve) in Self.curves {
            #expect(curve.duration > 0 && curve.duration <= NotebookMotion.longestAnimation, "\(name)")
        }
    }

    @Test("Ink: the decided ranges (line 0.6–0.9 s, the note 0.2–0.3 s after it and about 0.5 s long), and the beats in a hand's order")
    func inkBeats() {
        typealias Ink = NotebookMotion.Ink
        #expect((0.6...0.9).contains(Ink.stroke.duration))
        #expect((0.2...0.3).contains(Ink.noteGap))
        let stroke = Ink.beat(.stroke)
        let marks = Ink.beat(.marks)
        let projection = Ink.beat(.projection)
        let projectionMarks = Ink.beat(.projectionMarks)
        let words = Ink.beat(.noteWords)
        let arrow = Ink.beat(.noteArrow)
        #expect(stroke.delay == 0 && Ink.beat(.wash).delay == 0, "the wash is laid as the line starts")
        #expect(marks.delay == stroke.end && projection.delay == stroke.end, "dots and the dotted part after the line")
        #expect(projectionMarks.delay == projection.end)
        #expect(words.delay == stroke.end + Ink.noteGap)
        #expect(arrow.delay > words.delay && arrow.delay < words.end, "the arrow starts while the words are being written")
        #expect((0.45...0.55).contains(arrow.end - words.delay), "words and arrow take about half a second")
        #expect(arrow.end < 1.6, "a chart's ink is all there within about a second and a half")
        #expect(Ink.beat(.loneWords).delay == 0, "a note that follows no line starts at once")
        #expect(abs(Ink.beat(.loneArrow).end - (arrow.end - words.delay)) < 1e-9, "and takes as long as any note")
        // A headline's pen marks wait for its number.
        for beat in [Ink.Beat.ring, .underline] {
            #expect(Ink.beat(beat).delay == NotebookMotion.Number.settle.duration)
        }
        #expect(Ink.beat(.secondUnderline).delay > Ink.beat(.underline).delay)
        #expect(Ink.beat(.secondUnderline).delay < Ink.beat(.underline).end, "the second stroke starts before the first is done")
        #expect(Ink.Beat.allCases.allSatisfy { Ink.beat($0).end <= 1.6 })
    }

    @Test("Numbers: from 92 % over 0.45 s with a strong ease-out; a refresh is a 0.2 s cross-fade with a 4 pt slide")
    func numberTokens() {
        #expect(NotebookMotion.Number.startShare == 0.92)
        #expect(NotebookMotion.Number.settle == MotionCurve.strongEaseOut(0.45))
        #expect(NotebookMotion.Number.change.duration == 0.2 && NotebookMotion.Number.changeTravel == 4)
    }

    @Test("Paper: rows 35 ms apart with 6 pt of travel; four rows are at rest within a second; a long list waits no longer than the eighth row")
    func paperStagger() {
        typealias Paper = NotebookMotion.Paper
        #expect(Paper.travel == 6 && Paper.rowGap == 0.035 && Paper.sheetRise == 8)
        #expect(Paper.rowDelay(0) == 0 && Paper.rowDelay(1) == 0.035 && abs(Paper.rowDelay(3) - 0.105) < 1e-12)
        #expect(Paper.rowDelay(-2) == 0)
        #expect(Paper.rowDelay(7) == Paper.rowDelay(8) && Paper.rowDelay(8) == Paper.rowDelay(40))
        #expect(Paper.rowDelay(3) + Paper.settle.settlingTime() < 1)
        #expect(Paper.rowDelay(40) + Paper.settle.settlingTime() < 1)
        #expect(Paper.fold.duration == 0.2 && Paper.fold.duration < Paper.settle.response, "folding is quicker")
        #expect((0.2...0.4).contains(Paper.sheetLead))
    }

    @Test("A landing card is flicked away by a long sideways drag or a fast one, and only a sideways drag moves it")
    func flick() {
        typealias Paper = NotebookMotion.Paper
        #expect(Paper.flicksAway(translation: 96, predicted: 96, width: 370))
        #expect(Paper.flicksAway(translation: -120, predicted: -130, width: 370))
        #expect(!Paper.flicksAway(translation: 40, predicted: 60, width: 370))
        #expect(Paper.flicksAway(translation: 40, predicted: 230, width: 370), "let go fast")
        #expect(Paper.flicksAway(translation: -30, predicted: -260, width: 370))
        #expect(!Paper.flicksAway(translation: 10, predicted: 500, width: 0), "a card with no width cannot be thrown")
        #expect(Paper.dragsSideways(dx: 30, dy: 10) && Paper.dragsSideways(dx: -30, dy: -19))
        #expect(!Paper.dragsSideways(dx: 30, dy: 21) && !Paper.dragsSideways(dx: 0, dy: 0) && !Paper.dragsSideways(dx: 5, dy: 60))
    }

    @Test("The Notebook's pull: an upward drag lifts the paper as far as the finger, and it opens past 96 pt or thrown past it")
    func notebookPull() {
        typealias Pull = NotebookMotion.Pull
        // Only a drag that goes up at least as far as it goes sideways pulls; it never takes the landing card's flick.
        #expect(Pull.pulls(dx: 0, dy: -10) && Pull.pulls(dx: 20, dy: -20) && Pull.pulls(dx: -5, dy: -60))
        #expect(!Pull.pulls(dx: 21, dy: -20) && !Pull.pulls(dx: 0, dy: 10) && !Pull.pulls(dx: 0, dy: 0))
        #expect(!Pull.pulls(dx: .nan, dy: -40) && !Pull.pulls(dx: 0, dy: -.infinity))
        for dx in stride(from: -60.0, through: 60, by: 5) {
            for dy in stride(from: -60.0, through: 60, by: 5) {
                #expect(!(Pull.pulls(dx: dx, dy: dy) && NotebookMotion.Paper.dragsSideways(dx: dx, dy: dy)), "\(dx), \(dy)")
            }
        }
        // The paper follows the finger one to one, from the bottom edge to the sheet's place and no further.
        #expect(Pull.lift(dy: -73.5, highest: 800) == 73.5)
        #expect(Pull.lift(dy: 40, highest: 800) == 0, "a drag downwards leaves it at the edge")
        #expect(Pull.lift(dy: -900, highest: 800) == 800)
        #expect(Pull.lift(dy: .nan, highest: 800) == 0 && Pull.lift(dy: -50, highest: 0) == 0)
        // Let go: open once the paper stands 96 pt high, by the finger or by the throw; drawn back, it falls.
        #expect(Pull.openDistance == 96)
        #expect(Pull.opens(dy: -96, predictedDY: -96))
        #expect(!Pull.opens(dy: -95, predictedDY: -95))
        #expect(Pull.opens(dy: -24, predictedDY: -180), "a quick flick")
        #expect(!Pull.opens(dy: -160, predictedDY: -40), "pulled up, then drawn back down as it is let go")
        #expect(!Pull.opens(dy: 30, predictedDY: -200), "it never went up")
        #expect(!Pull.opens(dy: .nan, predictedDY: -200) && !Pull.opens(dy: -100, predictedDY: .infinity))
        // The paper is taken away only once the hand-off is at rest under the sheet, and within the longest animation.
        #expect(Pull.paperStays > Pull.handOff.settlingTime())
        #expect(Pull.paperStays <= NotebookMotion.longestAnimation)
    }

    @Test("Stamps: 0.97 within 80 ms; a row is scaled less, for the same travel at its edges")
    func stampTokens() {
        typealias Stamp = NotebookMotion.Stamp
        #expect(Stamp.pressedScale == 0.97 && Stamp.press.duration == 0.08)
        #expect(Stamp.rowPressedScale > Stamp.pressedScale && Stamp.rowPressedScale < 1)
        // A 120-pt button and a 370-pt row: within a point of each other at the edge.
        let button: Double = 120 * (1 - Stamp.pressedScale) / 2
        let row: Double = 370 * (1 - Stamp.rowPressedScale) / 2
        #expect(abs(button - row) < 1.2)
        #expect(Stamp.pressedShade > 0 && Stamp.pressedShade <= 0.1, "a shade, not another colour")
    }

    @Test("The opening: the picture first, the verdict card 0.25 s later, then the summary and the two actions 35 ms apart, all at rest under 1.3 s")
    func openingSchedule() {
        typealias Opening = NotebookMotion.Opening
        #expect(Opening.bloom.duration == 0.7 && Opening.bloomScale == 0.985)
        #expect(Opening.lead(.picture) == 0 && Opening.lead(.verdict) == 0.25)
        #expect(abs(Opening.lead(.summary) - 0.285) < 1e-12 && abs(Opening.lead(.firstAction) - 0.32) < 1e-12)
        #expect(abs(Opening.lead(.secondAction) - 0.355) < 1e-12)
        let leads: [TimeInterval] = Opening.Part.allCases.map(Opening.lead)
        #expect(leads == leads.sorted() && Set(leads).count == leads.count, "each part after the one before")
        #expect(abs(Opening.length - 0.9136) < 0.003)
        #expect(Opening.length < Opening.budget && Opening.longestWait + Opening.length < Opening.budget)
    }

    /// Since 1 December 2026 the scene Home has no notes (D-UI-23): its strip, with the Notebook's handle, follows the verdict and
    /// the summary's place (the first run's links) with nothing between them. Until then its four notes arrived 35 ms apart
    /// before it (0.39 to 0.495 s) and the strip at 0.53 s.
    @Test("The scene Home's opening: the summary's place (the first run's links), then the strip one gap after the classic Home's last part, all at rest under 0.95 s")
    func sceneOpeningSchedule() {
        typealias Opening = NotebookMotion.Opening
        #expect(Opening.Part.allCases.last == .sceneStrip)
        #expect(abs(Opening.lead(.sceneStrip) - 0.39) < 1e-12)
        #expect(abs(Opening.lead(.sceneStrip) - Opening.lead(.secondAction) - Opening.partGap) < 1e-12)
        // One part after the classic Home's: its length is the classic one's and one gap more.
        #expect(abs(Opening.sceneLength - Opening.length - Opening.partGap) < 1e-12)
        #expect(abs(Opening.sceneLength - 0.9486) < 0.003)
        #expect(Opening.sceneLength < 0.95 && Opening.longestWait + Opening.sceneLength < 1.3)
    }

    @Test("Reduce Motion: a 0.15 s fade stands in for a movement")
    func reducedFade() {
        #expect(NotebookMotion.Reduced.fade.duration == 0.15)
    }
}
