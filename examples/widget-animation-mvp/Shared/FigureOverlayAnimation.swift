import SwiftUI

/// Research test (2 November 2026, docs/research/2026-11-02-widget-animation-limits.md): the exclusive lane scheme.
///
/// `RunnerAnimation` stacks opaque pictures and lets the top-most open lane cover the rest, so its pictures must carry the
/// backdrop. Here each of 60 lanes has two shutters on opposite parities (the blink font at `R + i/30` and at
/// `R + (i + 1)/30 - 1`), so it is open for exactly 1/30 s in every two seconds and exactly one lane is open at any moment
/// (Tools/watercolor/simulate_lanes.py checks the arithmetic). The pictures can then be transparent: the figure alone over a
/// backdrop drawn separately. What this widget tests is whether iOS updates all 180 timers in the same render pass: if not, a
/// frame shows two figures or none (a double image or a blink).
struct FigureOverlayAnimation: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let referenceDate: Date
    let edge: CGFloat

    var body: some View {
        ZStack {
            if reduceMotion {
                // Every seconds pair maps to the one picture, so a single lane is a still.
                RunnerGlyph(date: referenceDate, fontName: FigureOverlayTile.fontName(0), edge: edge)
            } else {
                ForEach(0..<RunnerTiming.laneCount, id: \.self) { index in
                    FigureOverlayLane(index: index, referenceDate: referenceDate, edge: edge)
                }
            }
        }
        .frame(width: edge, height: edge)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// One lane: open while its first shutter shows an even second and its second shutter, one lane later and a second earlier,
/// shows an odd one: the 1/30 s from `R + i/30` in every two seconds.
struct FigureOverlayLane: View {
    let index: Int
    let referenceDate: Date
    let edge: CGFloat

    var body: some View {
        let step: TimeInterval = RunnerTiming.frameDuration
        let opens: TimeInterval = Double(index) * step
        let closes: TimeInterval = Double(index + 1) * step
        RunnerGlyph(date: referenceDate + 1 + opens, fontName: FigureOverlayTile.fontName(index % 30), edge: edge)
            .mask {
                RunnerBlink(referenceDate: referenceDate, offset: -opens, edge: edge)
            }
            .mask {
                RunnerBlink(referenceDate: referenceDate, offset: 1 - closes, edge: edge)
            }
    }
}

/// Where the figure's square tile sits in the systemSmall picture, as fractions of the widget's side: `x`, `y` and `edge` are in
/// FigureOverlayTile+Bank.swift, which Tools/watercolor/use_bank.sh rewrites for the tile bank it installs (the checked-in values
/// are the 2 November prototype's: 205 px at (182, 216) in the 510 px picture, round the 113 x 205 px box the walk sweeps).
enum FigureOverlayTile {
    static let widgetKind = "LongroadFigureOverlay30"

    static func fontName(_ frame: Int) -> String {
        "LRFigure\(frame)-Regular"
    }
}
