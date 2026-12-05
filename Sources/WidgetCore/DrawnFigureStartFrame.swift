import Foundation

/// The picture a drawn widget's cold start shows before its clip moves (27 November 2026; Roger, TestFlight 2171.2 on his iPhone
/// 17 Pro: both drawn widgets showed their picture at once but stood still for a long, unpredictable while, and when the moving
/// entry came the figure jumped to another pose and place; "要保证这个打开的体验要丝滑"). A timeline the widget has not drawn
/// moving lately starts with a still entry for `DrawnFigureTimeline.warmUp`, so the system has one cheap, finished picture while
/// it renders the heavy moving entry. Until this date that still was another drawing: the illustrator's still of the drawing
/// (the prototype) or the walking still at the clip's tile (the motion test). Now it is the frame the clip shows when its moving
/// entry starts, at the clip's own place, size and scale, as one glyph of one lane's font set as plain text: no timer, no shutter,
/// one font asked about.
///
/// **Which frame and which font.** The moving entry's lanes count from `DrawnFigureSequenceLanes.reference(for:)` of its date d,
/// so at d the frame due is k = `frameDue(fps:seconds:at: d, reference:)`. The lanes open at d are k and k + 1 (`isOpen`):
/// - lane k's picture timer, dated R + k/F, shows a seconds value 0 mod L at d, which its font draws as frame k, its own
///   (`DrawnFigureSequenceLanes.picture(forSecondsValue:seconds:)` is 1);
/// - lane k + 1's, dated R + (k + 1)/F, shows L - 1 mod L, which its font draws as frame k, the one before its own (0);
/// - both lanes' shutters show their square, which covers the whole slot.
///
/// So the moving entry starts on frame k drawn twice, and a plain text whose last glyph is lane k's ligature for a seconds pair
/// 0 mod L draws frame k: `text`, "0:00", whose "00" the font's `liga` turns into frame k's glyph (tools/widget-bake/
/// drawn_bake.py, `build_sequence_font`). Its "0" and ":" are glyphs with no picture, and every glyph is one tile wide, so only
/// the last one lands in the slot, as only a timer's seconds pair does (`DrawnFigureClipView` lays both out the same way). The
/// bake crops each frame once, so lane k's frame k and lane k + 1's are the same PNG, and since 23 November 2026 every
/// picture's alpha is binary. The still draws the glyph `copies` times, one on the other, as the two open lanes do, so even
/// where the tile is scaled or off the pixel grid (a smaller widget) and its edges are resampled, the still and the moving
/// entry's first frame composite alike. tools/widget-bake/tests/test_widget_bake.py checks the fonts' side on every baked clip
/// and frame. The switch is then the next frame due, nothing else, when the system shows the moving entry on time; shown late,
/// the clip starts where it is due then, as any dropped frames would.
public struct DrawnFigureStartFrame: Sendable, Equatable {
    /// The text the still sets in a clip's `font`: its last glyph, the seconds pair "00" (0 mod every clip's L), is lane `frame`'s
    /// picture of its own frame; the rest lies left of the slot and draws nothing. A cycle's still (2 December 2026,
    /// `DrawnFigureCycle.startFrame(at:)`) sets "0:" and its lane's `value` instead (`text`).
    public static let text = "0:00"
    /// How many copies of the glyph the still lays on each other: as many as the lanes open when the moving entry starts, two
    /// (`DrawnFigureSequenceLanes`: exactly two lanes are open at every moment, both drawing the frame due).
    public static let copies = 2

    /// The frame due at the moving entry's date (0 ..< the clip's lanes); lane `frame` holds it as its own.
    public let frame: Int
    /// That lane's font (PostScript name): the only font the still asks for.
    public let font: String
    /// The seconds value whose pair the font draws as that frame: 0 for a clip's lane (its own frame), a cycle's lane's value
    /// (2 December 2026: its chain font draws frame after frame at successive values).
    public let value: Int

    public init(frame: Int, font: String, value: Int = 0) {
        self.frame = frame
        self.font = font
        self.value = value
    }

    /// The text the still sets: "0:" and the value's two digits ("0:00" for a clip, `Self.text`; "0:41" for a cycle's lane
    /// whose value is 41). Only the last glyph, the pair's ligature, lands in the slot.
    public var text: String {
        let pair: Int = min(max(value, 0), 59)
        return "0:" + (pair < 10 ? "0" : "") + String(pair)
    }
}

extension DrawnFigureLoops.Clip {
    /// The frame this clip shows at `date` (its moving entry's date), drawn without timers; nil for a clip that cannot be played.
    public func startFrame(at date: Date) -> DrawnFigureStartFrame? {
        guard isUsable else { return nil }
        let reference: Date = DrawnFigureSequenceLanes.reference(for: date)
        let frame: Int = DrawnFigureSequenceLanes.frameDue(fps: fps, seconds: seconds, at: date, reference: reference)
        guard fonts.indices.contains(frame) else { return nil }
        return DrawnFigureStartFrame(frame: frame, font: fonts[frame])
    }
}

extension DrawnFigureLoops {
    /// The clip `drawing` would play, from this table alone, no font asked about (27 November 2026, a cold start's first frame):
    /// its sequence where the table has a usable one, else its loop, as `DrawnFigureMotion.resolve(_:drawing:sequence:loop:)`
    /// decides when every font is registered (the release harness checks that the Internal and Beta widget registers them all);
    /// nil when the table has neither. The motion test's is `motionTestTile`.
    public func startClip(for drawing: DrawnFigureDrawing) -> Clip? {
        if let name = drawing.sequence, let sequence = sequence(name) { return sequence }
        return loop(drawing.loop)
    }
}
