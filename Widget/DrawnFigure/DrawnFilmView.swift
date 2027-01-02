import SwiftUI
import WidgetCore

/// The film as the system plays it (1 January 2027, D-UI-35; docs/plans/2027-01-01-widget-film.md, 3.2; docs/handoffs/widget-film-engine.md):
/// twenty lanes, each a text in a font whose glyphs are pictures, under two shutters, themselves texts of a square or of nothing. The system counts
/// the timers; nothing of ours runs. He and the ground under him are drawn by the same views.
///
/// **Nothing may hold the lanes together**, no mask, opacity, blend mode, drawing group or animation: over live timers it cost the widget its
/// picture on a phone (20 November 2026). Each lane has its own two masks and is cut at its own edge, and the scene leans the whole with the road, a
/// transform.
struct DrawnFilmLanes: View {
    let lanes: [DrawnFilmLane]
    let picture: DrawnFilmFace
    let shutter: DrawnFilmFace
    /// How much of the picture is seen from its left edge on (points): the strip of the ground is longer than the widget is wide.
    let seen: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(lanes) { lane in
                DrawnFilmGlyph(date: DrawnFilmLane.date(lane.picture), face: picture, seen: seen)
                    .mask { square(lane.opens) }
                    .mask { square(lane.closes) }
            }
        }
        // WidgetKit may animate a widget's change from one entry to the next (19 November 2026; Roger, TestFlight 1970.2: "有时候打开widget会闪烁"):
        // a shutter's square would fade in or out then, and for a moment two lanes would draw, or none.
        .transaction { transaction in
            transaction.animation = nil
            transaction.disablesAnimations = true
        }
        .transition(.identity)
        .accessibilityHidden(true)
    }

    private func square(_ from: Int) -> some View {
        DrawnFilmGlyph(date: DrawnFilmLane.date(from), face: shutter, seen: seen)
            .foregroundStyle(Color.white)
    }
}

/// Somebody who is there for a while only, in one picture with the pool of shadow under it, while the person of the widget changes (the plan's 3.5):
/// a step of theirs, by a timer that shows the right picture for a second, or the picture in which they stand. One shutter or two let it be seen in
/// its time, each a text of a square or of nothing; a tenth later the next step is another view, somewhere else on the road.
struct DrawnFilmPasser: View {
    let person: AnyView
    /// What the shutters' timers count from, in tenths of a second since 1970.
    let shutters: [Int]
    let shutter: DrawnFilmFace
    /// How wide they are (points).
    let seen: CGFloat

    var body: some View {
        if let first = shutters.first {
            if let second = shutters.dropFirst().first {
                person
                    .mask(alignment: .topLeading) { square(first) }
                    .mask(alignment: .topLeading) { square(second) }
            } else {
                person
                    .mask(alignment: .topLeading) { square(first) }
            }
        } else {
            person
        }
    }

    private func square(_ from: Int) -> some View {
        DrawnFilmGlyph(date: DrawnFilmLane.date(from), face: shutter, seen: seen)
            .foregroundStyle(Color.white)
    }
}

/// A font of the widget's, and how large its picture is drawn: the em is the picture's height, its width the tile's.
struct DrawnFilmFace {
    let font: String
    let size: CGSize
}

/// The picture at the end of a text's line: a timer's, the one its font makes of the hours, minutes and seconds; or the one character that is a
/// picture standing still. The text is laid out trailing in the picture's width and nine ems, room for whatever its line has before that, and moved
/// so that the picture begins on the left; the fonts have a line exactly one em high, so it fills the slot from top to bottom. Always the regular
/// weight: Bold Text may thicken text, and these glyphs are pictures and squares (the outside review's W-17).
struct DrawnFilmGlyph: View {
    private let text: Text
    private let face: DrawnFilmFace
    private let seen: CGFloat

    /// A timer counting from `date`.
    init(date: Date, face: DrawnFilmFace, seen: CGFloat) {
        self.text = Text(date, style: .timer)
        self.face = face
        self.seen = seen
    }

    init(text: String, face: DrawnFilmFace, seen: CGFloat) {
        self.text = Text(verbatim: text)
        self.face = face
        self.seen = seen
    }

    var body: some View {
        let size: CGSize = face.size
        let span: CGFloat = size.width + 9 * size.height
        text
            .font(.custom(face.font, fixedSize: size.height))
            .contentTransition(.identity)
            .multilineTextAlignment(.trailing)
            .frame(width: span, height: size.height, alignment: .trailing)
            .offset(x: size.width - span)
            .frame(width: seen, height: size.height, alignment: .topLeading)
            .clipped()
            .environment(\.locale, Locale(identifier: "en_US_POSIX"))
            .environment(\.layoutDirection, .leftToRight)
            .environment(\.legibilityWeight, .regular)
            .accessibilityHidden(true)
    }
}
