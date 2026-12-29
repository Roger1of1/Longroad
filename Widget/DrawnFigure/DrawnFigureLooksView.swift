#if LONGROAD_FREE
import SwiftUI
import WidgetCore

/// Him looking at us, what a finger on him brings in the same moment (26 December 2026; WidgetCore's `DrawnFigureLooks`,
/// docs/handoffs/living-widget.md, "The touch"): a piece of the backdrop over the place where he walks, stands or sits, and on it he in the
/// same step or the same seat, his head turned to us.
///
/// On the widget it is not drawn at present: in the control it kept the finger out (29 December 2026, `DrawnFigureTouch`), and he looks at
/// us with the new timeline. The touch test draws it, to find what may stay.
///
/// Drawn in the picture's own coordinates by the views that draw the picture: the piece is the backdrop itself, cut to `frame`, so every
/// pixel of it is the one that lies there already, but where he stood; and he is laid on the road as the picture lays him, so that of all of
/// him only the head is another.
///
/// The lanes' rule holds here too (`DrawnFigureMinuteView`): no opacity, blend mode or group round a timer, no animation, and no mask but a
/// piece's own two shutters.
struct DrawnFigureLooksView<Backdrop: View, Figure: View>: View {
    /// The shutters of each piece (`DrawnFigureLooks.covers`).
    let covers: [[DrawnFigureMinute.Layer.Mask]]
    /// Where the pieces lie in the picture. No wider than high: a shutter's square is as wide as it is high.
    let frame: CGRect
    /// How large the whole picture is.
    let size: CGSize
    /// What every timer counts from, as the minute's.
    let reference: Date
    /// What is behind him, and he looking at us; each as large as the whole picture.
    @ViewBuilder let backdrop: Backdrop
    @ViewBuilder let figure: Figure

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<covers.count, id: \.self) { index in
                DrawnFigurePiece(masks: covers[index], reference: reference, size: frame.size) {
                    backdrop
                        .frame(width: size.width, height: size.height)
                        .offset(x: -frame.minX, y: -frame.minY)
                }
                .offset(x: frame.minX, y: frame.minY)
            }
            figure
                .frame(width: size.width, height: size.height)
        }
        .drawnFigureBox(size)
    }
}

/// A piece of the backdrop `size` large, there while both its shutters show their square; one that lies there all minute long has none.
private struct DrawnFigurePiece<Backdrop: View>: View {
    let masks: [DrawnFigureMinute.Layer.Mask]
    let reference: Date
    let size: CGSize
    @ViewBuilder let backdrop: Backdrop

    var body: some View {
        if masks.count == 2 {
            piece
                .mask { shutter(masks[0]) }
                .mask { shutter(masks[1]) }
        } else {
            piece
        }
    }

    private var piece: some View {
        backdrop
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .clipped()
    }

    private func shutter(_ mask: DrawnFigureMinute.Layer.Mask) -> some View {
        DrawnFigureGlyph(date: reference.addingTimeInterval(Double(mask.from) / 10), font: mask.font, size: size)
            .foregroundStyle(Color.white)
    }
}
#endif
