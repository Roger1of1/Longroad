#if LONGROAD_FREE
import SwiftUI
import WidgetCore

/// A minute of his life on the Home Screen (26 December 2026; WidgetCore's `DrawnFigureMinute`, docs/handoffs/living-widget.md): every
/// layer a text in a font whose glyphs are pictures of him, under two shutters, themselves timers in a font that draws a square at some
/// seconds and nothing at the others. The system counts the timers; nothing of ours runs.
///
/// **Nothing may hold the lanes together**, no mask, opacity, blend mode, drawing group or animation: over live timers it cost the widget its
/// picture on a phone (20 November 2026). Each lane has its own two masks, and the scene bends the whole to the slope, a transform.
struct DrawnFigureMinuteView: View {
    /// From the back to the front: a minute's, or those of him looking at us (`DrawnFigureLooks`), which count the same clock in the same
    /// box.
    let layers: [DrawnFigureMinute.Layer]
    /// The clip a layer's tile is of.
    let clip: (DrawnFigureMinute.Layer) -> DrawnFigureClip?
    let box: DrawnFigureClips.Box
    /// What every timer counts from (`DrawnFigureMinute.reference(for:)` of the entry's date).
    let reference: Date
    let size: CGSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<layers.count, id: \.self) { index in
                let layer: DrawnFigureMinute.Layer = layers[index]
                if let clip = clip(layer) {
                    let tile: CGRect = box.tile(of: clip, size: size)
                    DrawnFigureLane(layer: layer, reference: reference, size: tile.size)
                        .offset(x: tile.minX, y: tile.minY)
                }
            }
        }
        .drawnFigureBox(size)
    }
}

/// One picture of him that stands still, at the very pixels his lanes draw it at (`DrawnFigureMinute.Still`): a cold start's first second,
/// Reduce Motion, Always-On.
struct DrawnFigureStillView: View {
    let still: DrawnFigureMinute.Still
    let clip: DrawnFigureClip
    let box: DrawnFigureClips.Box
    let size: CGSize

    var body: some View {
        let tile: CGRect = box.tile(of: clip, size: size)
        ZStack(alignment: .topLeading) {
            ForEach(0..<still.copies, id: \.self) { _ in
                DrawnFigureGlyph(text: DrawnFigureMinute.text(at: still.value), font: still.font, size: tile.size)
                    .offset(x: tile.minX, y: tile.minY)
            }
        }
        .drawnFigureBox(size)
    }
}

private extension DrawnFigureClips.Box {
    /// Where the tile of `clip` lies in the box drawn `size` large. On a picture 170 pt high one pixel of the drawing is one of the screen.
    func tile(of clip: DrawnFigureClip, size: CGSize) -> CGRect {
        let scale: CGFloat = min(size.width / CGFloat(widthPx), size.height / CGFloat(heightPx))
        let place: (x: Int, y: Int) = self.place(of: clip)
        return CGRect(
            x: CGFloat(place.x) * scale, y: CGFloat(place.y) * scale, width: CGFloat(clip.widthPx) * scale, height: CGFloat(clip.heightPx) * scale
        )
    }
}

extension View {
    /// The box round his tiles: its size, and no animation and no content transition for what is in it (19 November 2026; Roger, TestFlight
    /// 1970.2: "有时候打开widget会闪烁"). WidgetKit may animate a widget's change from one entry to the next; a shutter's square would then
    /// fade in or out, and for a moment two lanes would draw, or none.
    func drawnFigureBox(_ size: CGSize) -> some View {
        self
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .clipped()
            .transaction { transaction in
                transaction.animation = nil
                transaction.disablesAnimations = true
            }
            .transition(.identity)
            .accessibilityHidden(true)
    }
}

/// One lane: its picture under its two shutters, both of which show their square only while the picture is due. A picture held all minute long
/// has none.
private struct DrawnFigureLane: View {
    let layer: DrawnFigureMinute.Layer
    let reference: Date
    let size: CGSize

    var body: some View {
        if layer.masks.count == 2 {
            picture
                .mask { shutter(layer.masks[0]) }
                .mask { shutter(layer.masks[1]) }
        } else {
            picture
        }
    }

    private var picture: DrawnFigureGlyph {
        switch layer.picture {
        case .timer(let from): DrawnFigureGlyph(date: date(from), font: layer.font, size: size)
        case .held(let value): DrawnFigureGlyph(text: DrawnFigureMinute.text(at: value), font: layer.font, size: size)
        }
    }

    private func shutter(_ mask: DrawnFigureMinute.Layer.Mask) -> some View {
        DrawnFigureGlyph(date: date(mask.from), font: mask.font, size: size)
            .foregroundStyle(Color.white)
    }

    /// The date a timer counts from: so many tenths of a second from the reference.
    private func date(_ from: Int) -> Date {
        reference.addingTimeInterval(Double(from) / 10)
    }
}

/// A text's last glyph, its seconds pair (one picture: the font's ligature for every pair), filling the slot `size`. The text is laid out
/// trailing in nine ems and moved so that its last glyph's edge lands on the slot's; the fonts have a line exactly one em high, so the picture
/// fills the slot from top to bottom, and every glyph is the tile's width (its em is the tile's height). The shutter's square is one em, and
/// no tile is wider than it is high (tools/widget-bake/clip_bake.py), so it covers the slot; its line ("1:00:00", five ems) still fits the
/// nine. Always the regular weight: Bold Text may thicken text, and these glyphs are pictures and squares (the outside review's W-17).
struct DrawnFigureGlyph: View {
    /// A timer, or a plain text that stands for one.
    let text: Text
    let font: String
    let size: CGSize

    /// A timer counting from `date`.
    init(date: Date, font: String, size: CGSize) {
        self.text = Text(date, style: .timer)
        self.font = font
        self.size = size
    }

    init(text: String, font: String, size: CGSize) {
        self.text = Text(verbatim: text)
        self.font = font
        self.size = size
    }

    var body: some View {
        let span: CGFloat = max(size.width, size.height) * 9
        text
            .font(.custom(font, fixedSize: size.height))
            .contentTransition(.identity)
            .multilineTextAlignment(.trailing)
            .frame(width: span, height: size.height, alignment: .trailing)
            .offset(x: (size.width - span) / 2)
            .frame(width: size.width, height: size.height)
            .clipped()
            .environment(\.locale, Locale(identifier: "en_US_POSIX"))
            .environment(\.layoutDirection, .leftToRight)
            .environment(\.legibilityWeight, .regular)
            .accessibilityHidden(true)
    }
}
#endif
