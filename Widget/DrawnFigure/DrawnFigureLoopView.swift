#if LONGROAD_FREE
import Foundation
import SwiftUI
import WidgetCore

/// A drawn loop playing on the Home Screen (18 November 2026, D-UI-21; the drawn-figure prototype only): the exclusive lane scheme
/// of `examples/widget-animation-mvp/Shared/FigureOverlayAnimation.swift`, with the loop's own fonts (`drawn-loops.json`, baked by
/// tools/widget-bake/bake.sh --drawn). 60 lanes over two seconds; lane i draws frame i mod 30 (a transparent square tile, one
/// picture glyph in its font) through two shutters, so it is open for exactly 1/30 s of every two seconds and exactly one lane
/// shows at any moment (`DrawnFigureLanes`; tools/widget-bake/lanes.py plays the baked fonts' timers at 1 ms steps). iOS redraws
/// timer text by itself, so the loop plays while the widget is on screen with no timeline reload and no timer of its own. The
/// still is drawn instead wherever the widget may not move (`DrawnFigureMotion`), so this view never checks Reduce Motion itself.
struct DrawnFigureLoopView: View {
    let loop: DrawnFigureLoops.Loop
    let blinkFont: String
    /// Every lane counts from here (`DrawnFigureLanes.reference(for:)` of the entry's date).
    let reference: Date
    /// The tile's side (points): at most `loop.naturalEdge` (`DrawnFigureTile`: one tile pixel on one device pixel of a 3x screen),
    /// so the renderer never stretches its pixels; both callers see to it.
    let edge: CGFloat

    var body: some View {
        ZStack {
            ForEach(0..<DrawnFigureLanes.count, id: \.self) { lane in
                DrawnFigureLane(
                    font: loop.fontName(forLane: lane), shutterFont: blinkFont,
                    dates: DrawnFigureLanes.dates(lane: lane, reference: reference), width: edge, height: edge
                )
            }
        }
        .frame(width: edge, height: edge)
        .clipped()
        .drawnFigureTimersHeldStill()
        .accessibilityHidden(true)
    }
}

/// A drawn sequence playing on the Home Screen (19 November 2026; Roger, after TestFlight 1970.2: the walk loop moved but "没有动作
/// 变化"): L seconds at F frames a second (`DrawnFigureSequenceLanes`; 10 s and 6 s at 10, from `drawn-loops.json`'s
/// `sequences`), so the figure walks, stops and does something else. Relay lanes since TestFlight 1975.2 flickered on Roger's
/// phone ("闪的很严重"): one lane per frame, open two frames of every L seconds through two pulse shutters (`sequence.shutterFont`),
/// its picture turning from the frame before to its own in the middle of its window, so two lanes draw the frame due at every
/// moment and every frame change is one timer's change of glyph; any timer may be up to a frame late and no moment goes blank or
/// shows a pose but the one due or the one before it (tools/widget-bake/lanes.py plays the baked fonts at 1 ms steps, on time and
/// late). The tile is `size`, at most the sequence's natural size (one tile pixel on one device pixel of a 3x screen).
struct DrawnFigureSequenceView: View {
    let sequence: DrawnFigureLoops.Sequence
    /// Every lane counts from here (`DrawnFigureLanes.reference(for:)` of the entry's date).
    let reference: Date
    let size: CGSize

    var body: some View {
        ZStack {
            ForEach(0..<sequence.lanes, id: \.self) { lane in
                DrawnFigureLane(
                    font: sequence.fonts[lane], shutterFont: sequence.shutterFont,
                    dates: DrawnFigureSequenceLanes.dates(lane: lane, fps: sequence.fps, reference: reference),
                    width: size.width, height: size.height
                )
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .drawnFigureTimersHeldStill()
        .accessibilityHidden(true)
    }
}

/// The motion test's shutter probe (the night of 18 November 2026; `MotionTestWidget`, medium): the shutter font alone, unmasked,
/// counting from `reference`: a square on even seconds and nothing on odd ones. It blinks once a second when the system both
/// finds the loop's fonts and redraws their timers; the loop beside it also needs the sub-second lanes and their masks.
struct DrawnFigureShutterProbe: View {
    let blinkFont: String
    let reference: Date
    let edge: CGFloat

    var body: some View {
        DrawnFigureGlyph(date: reference, font: blinkFont, width: edge, height: edge)
            .frame(width: edge, height: edge)
            .drawnFigureTimersHeldStill()
            .accessibilityHidden(true)
    }
}

extension View {
    /// No animation and no content transition for the lanes' timers (19 November 2026; Roger, TestFlight 1970.2: "有时候打开widget
    /// 会闪烁"): WidgetKit may animate a widget's change from one entry to the next, and a timer's text by a content transition, so
    /// a shutter's square could fade in or out instead of switching, showing two lanes at once, or none, for a moment. Each timer
    /// switches its glyph at once (`.contentTransition(.identity)` on every timer, `DrawnFigureGlyph`), and nothing in the lanes
    /// animates (a transaction with no animation, no insertion or removal transition).
    func drawnFigureTimersHeldStill() -> some View {
        self
            .transaction { transaction in
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
            .transition(.identity)
    }
}

/// One lane: its frame's picture timer, masked by its two shutters: both show their square only during the lane's window (a loop's
/// of every two seconds through the blink, `DrawnFigureLanes.dates`; a sequence's of every L seconds through its pulse,
/// `DrawnFigureSequenceLanes.dates`).
private struct DrawnFigureLane: View {
    let font: String
    let shutterFont: String
    let dates: (picture: Date, opens: Date, closes: Date)
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        DrawnFigureGlyph(date: dates.picture, font: font, width: width, height: height)
            .mask {
                DrawnFigureGlyph(date: dates.opens, font: shutterFont, width: width, height: height)
                    .foregroundStyle(Color.white)
            }
            .mask {
                DrawnFigureGlyph(date: dates.closes, font: shutterFont, width: width, height: height)
                    .foregroundStyle(Color.white)
            }
    }
}

/// The timer's last glyph, its seconds pair (one picture glyph: the font's ligature for every pair), filling a `width` x `height`
/// slot: the MVP's `RunnerGlyph`. The text is laid out trailing in nine ems (nine of the slot's larger side) and moved so its last
/// glyph's trailing edge lands on the slot's; the bank's fonts have a line exactly one em high (drawn_bake.py), so the picture
/// fills the slot from top to bottom, and every glyph of a loop's font is one em wide, of a sequence's the tile's width (its em is
/// the tile's height). The shutter's square is one em: in a slot narrower than it is high it still covers the whole slot (the
/// slot is clipped), and its line ("1:00:00", five ems) still fits the nine. For a square slot this is the layout the loops had
/// on Roger's phone (nine slots, moved four to the left).
private struct DrawnFigureGlyph: View {
    let date: Date
    let font: String
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        let span: CGFloat = max(width, height) * 9
        Text(date, style: .timer)
            .font(.custom(font, fixedSize: height))
            .contentTransition(.identity)
            .multilineTextAlignment(.trailing)
            .frame(width: span, height: height, alignment: .trailing)
            .offset(x: (width - span) / 2)
            .frame(width: width, height: height)
            .clipped()
            .environment(\.locale, Locale(identifier: "en_US_POSIX"))
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
    }
}
#endif
