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
                DrawnFigureLane(font: loop.fontName(forLane: lane), blinkFont: blinkFont, lane: lane, reference: reference, edge: edge)
            }
        }
        .frame(width: edge, height: edge)
        .clipped()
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
        DrawnFigureGlyph(date: reference, font: blinkFont, edge: edge)
            .frame(width: edge, height: edge)
            .accessibilityHidden(true)
    }
}

/// One lane: its frame's picture timer, masked by its two shutters, the first counting from R + i/30 and the second from
/// R + (i + 1)/30 - 1: both show their square only during [i/30, (i + 1)/30) of every two seconds (`DrawnFigureLanes.dates`).
private struct DrawnFigureLane: View {
    let font: String
    let blinkFont: String
    let lane: Int
    let reference: Date
    let edge: CGFloat

    var body: some View {
        let dates = DrawnFigureLanes.dates(lane: lane, reference: reference)
        DrawnFigureGlyph(date: dates.picture, font: font, edge: edge)
            .mask {
                DrawnFigureGlyph(date: dates.opens, font: blinkFont, edge: edge)
                    .foregroundStyle(Color.white)
            }
            .mask {
                DrawnFigureGlyph(date: dates.closes, font: blinkFont, edge: edge)
                    .foregroundStyle(Color.white)
            }
    }
}

/// The timer's last glyph, its seconds pair (one picture glyph: the font's ligature for every pair), filling an edge-square slot:
/// the MVP's `RunnerGlyph`. The text is laid out trailing in nine edges and moved so its last glyph lands on the slot; the bank's
/// fonts have a line exactly one em high (drawn_bake.py), so the picture fills the slot from top to bottom.
private struct DrawnFigureGlyph: View {
    let date: Date
    let font: String
    let edge: CGFloat

    var body: some View {
        Text(date, style: .timer)
            .font(.custom(font, fixedSize: edge))
            .multilineTextAlignment(.trailing)
            .frame(width: edge * 9, height: edge, alignment: .trailing)
            .offset(x: -edge * 4)
            .frame(width: edge, height: edge)
            .clipped()
            .environment(\.locale, Locale(identifier: "en_US_POSIX"))
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
    }
}
#endif
