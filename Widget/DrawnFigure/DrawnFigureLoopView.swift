#if LONGROAD_FREE
import Foundation
import SwiftUI
import WidgetCore

/// A drawn clip playing on the Home Screen (18 November 2026, D-UI-21; the drawn-figure prototype only): a loop or a sequence of
/// `drawn-loops.json` (baked by tools/widget-bake/bake.sh --drawn), L seconds at F frames a second (`DrawnFigureSequenceLanes`:
/// sequence A 10 s and B 6 s at 10; every loop its drawn second twice, 2 s at 10), with the timer-font technique of
/// `examples/widget-animation-mvp/`. Relay lanes since TestFlight 1975.2 flickered on Roger's phone ("闪的很严重"; the loops since
/// 20 November 2026, the outside review's W-1, when the last of the October MVP's exclusive lanes went): one lane per frame, open
/// two frames of every L seconds through two pulse shutters (`clip.shutterFont`), its picture turning from the frame before to its
/// own in the middle of its window, so two lanes draw the frame due at every moment and every frame change is one timer's change
/// of glyph; any timer may be up to a frame late and no moment goes blank or shows a pose but the one due or the one before it
/// (tools/widget-bake/lanes.py plays the baked fonts at 1 ms steps, on time, late and a little early). iOS redraws timer text by
/// itself, so the clip plays while the widget is on screen with no timeline reload and no timer of its own. The tile is `size`, at
/// most the clip's natural size (one tile pixel on one device pixel of a 3x screen). The still is drawn instead wherever the widget
/// may not move (`DrawnFigureMotion`), so this view never checks Reduce Motion itself.
struct DrawnFigureClipView: View {
    let clip: DrawnFigureLoops.Clip
    /// Every lane counts from here (`DrawnFigureSequenceLanes.reference(for:)` of the entry's date).
    let reference: Date
    let size: CGSize

    var body: some View {
        ZStack {
            ForEach(0..<clip.lanes, id: \.self) { lane in
                DrawnFigureLane(
                    font: clip.fonts[lane], shutterFont: clip.shutterFont,
                    dates: DrawnFigureSequenceLanes.dates(lane: lane, fps: clip.fps, reference: reference),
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

/// A clip's first frame with no timer (27 November 2026, a cold start's first second; WidgetCore's `DrawnFigureStartFrame`):
/// `DrawnFigureStartFrame.text` set in the font of the lane that holds the frame as its own, in the very slot, frame and modifiers
/// `DrawnFigureClipView` gives every lane, so the glyph lands on the pixels the clip's two open lanes draw when its moving entry
/// starts, and the switch from this still to the clip shows only the next frame. Two copies, one on the other
/// (`DrawnFigureStartFrame.copies`), as the two open lanes lay their one picture, so a scaled or resampled tile composites alike
/// too. No shutter is needed: at that moment both lanes' shutters show their full square. One font, asked about once
/// (`DrawnFigureArt.firstFrame(of:at:)`); no timer, so the system redraws nothing until the moving entry comes.
struct DrawnFigureFirstFrame: View {
    let start: DrawnFigureStartFrame
    let size: CGSize

    var body: some View {
        ZStack {
            ForEach(0..<DrawnFigureStartFrame.copies, id: \.self) { _ in
                DrawnFigureGlyph(text: DrawnFigureStartFrame.text, font: start.font, width: size.width, height: size.height)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        .drawnFigureTimersHeldStill()
        .accessibilityHidden(true)
    }
}

/// The motion test's shutter probe (the night of 18 November 2026; `MotionTestWidget`, medium): a shutter font alone, unmasked,
/// counting from `reference` (the loops' pulse of period two since 20 November 2026: a square on even seconds and nothing on odd
/// ones). It blinks once a second when the system both finds the clips' fonts and redraws their timers; the clip beside it also
/// needs the sub-second lanes and their masks.
struct DrawnFigureShutterProbe: View {
    let shutterFont: String
    let reference: Date
    let edge: CGFloat

    var body: some View {
        DrawnFigureGlyph(date: reference, font: shutterFont, width: edge, height: edge)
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

/// One lane: its frame's picture timer, masked by its two shutters: both show their square only during the lane's window, two
/// frames of every L seconds (`DrawnFigureSequenceLanes.dates`).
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
/// fills the slot from top to bottom, and every glyph of a clip's font is the tile's width (its em is the tile's height). The
/// shutter's square is one em: the bake never makes a tile wider than it is high (drawn_bake.py, `sequence_geometry`), so the
/// square covers the whole slot, and its line ("1:00:00", five ems) still fits the nine. Always the regular weight (the review's
/// W-17: Bold Text may thicken text; these glyphs are pictures and their shutters' squares). A plain text (a clip's first frame,
/// `DrawnFigureFirstFrame`, 27 November 2026) is laid out the same way, so its last glyph lands where a timer's would.
private struct DrawnFigureGlyph: View {
    /// The timer (`Text(date, style: .timer)`) or the plain text whose last glyph is drawn.
    let text: Text
    let font: String
    let width: CGFloat
    let height: CGFloat

    /// A timer counting from `date`.
    init(date: Date, font: String, width: CGFloat, height: CGFloat) {
        self.text = Text(date, style: .timer)
        self.font = font
        self.width = width
        self.height = height
    }

    /// The plain text `text`, no timer.
    init(text: String, font: String, width: CGFloat, height: CGFloat) {
        self.text = Text(verbatim: text)
        self.font = font
        self.width = width
        self.height = height
    }

    var body: some View {
        let span: CGFloat = max(width, height) * 9
        text
            .font(.custom(font, fixedSize: height))
            .contentTransition(.identity)
            .multilineTextAlignment(.trailing)
            .frame(width: span, height: height, alignment: .trailing)
            .offset(x: (width - span) / 2)
            .frame(width: width, height: height)
            .clipped()
            .environment(\.locale, Locale(identifier: "en_US_POSIX"))
            .environment(\.layoutDirection, .leftToRight)
            .environment(\.legibilityWeight, .regular)
            .accessibilityHidden(true)
    }
}
#endif
