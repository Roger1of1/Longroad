import AppPresentation
import SwiftUI

// Ink writes (docs/specs/notebook-motion.md, rule 1): what the pen draws appears as if written, once. A card says where its ink
// is and what data it shows (`inkWritesOnce(at:data:)`); the parts on it say how they are made: a stroke draws from its start to
// its end (`inkStroke`), a mark that is set down fades in (`inkSetDown`), handwriting and hand-made marks are revealed along the
// way they were written (`inkRevealed`). Outside such a card, with Reduce Motion and in the UI tests' still mode, every part is
// simply there, drawn by the same views as before there was motion.

/// What the ink on one card reads to draw itself (`EnvironmentValues.notebookInk`).
struct InkState: Sendable, Equatable {
    /// The card's ink is there. False: not yet written, its parts stay unseen.
    var isWritten: Bool
    /// The parts draw themselves (a card writes its ink in full motion). False: they are plainly there.
    var draws: Bool
    /// The ink is being written now: the parts animate when `isWritten` turns true.
    var isRunning: Bool
    /// How long the first beat waits (paper that is still arriving).
    var lead: TimeInterval

    /// Ink that is simply there: no card writes it.
    static let atRest = InkState(isWritten: true, draws: false, isRunning: false, lead: 0)

    init(isWritten: Bool, draws: Bool, isRunning: Bool, lead: TimeInterval) {
        self.isWritten = isWritten
        self.draws = draws
        self.isRunning = isRunning
        self.lead = lead
    }

    /// The ink of a card at `phase` of its once-only writing.
    init(phase: MotionOncePhase, lead: TimeInterval) {
        self.init(isWritten: phase != .armed, draws: true, isRunning: phase == .running, lead: lead)
    }

    /// The animation a part runs on when the ink is written: its beat, or none while nothing is being written.
    func animation(_ beat: NotebookMotion.Ink.Beat, tallyMarks: Int = 3) -> Animation? {
        guard isRunning else { return nil }
        return NotebookMotion.Ink.beat(beat, tallyMarks: tallyMarks).animation(after: lead)
    }
}

private struct InkStateKey: EnvironmentKey {
    static let defaultValue: InkState = .atRest
}

extension EnvironmentValues {
    /// The ink of the card the views here are on (`inkWritesOnce(at:data:)`); at rest outside one.
    var notebookInk: InkState {
        get { self[InkStateKey.self] }
        set { self[InkStateKey.self] = newValue }
    }
}

extension View {
    /// The ink on this view writes once, when the view first comes into view: its strokes draw, its marks are set down, its
    /// notes are written, each on its beat (`NotebookMotion.Ink.Beat`). `place` names the spot in the notebook
    /// ("detail.slope.chart"), `data` is a fingerprint of what the ink shows (`MotionFingerprint`): the same data is never
    /// written twice in one run of the app, on scrolling back or on opening the page again, and other data writes anew.
    func inkWritesOnce(at place: String, data fingerprint: Int) -> some View {
        modifier(InkOnce(place: place, fingerprint: fingerprint))
    }

    /// Set down with the card's ink rather than drawn: fades in on `beat` (an end dot and its value after the stroke that
    /// carries them; a wash or hatching, which is laid and never drawn).
    func inkSetDown(_ beat: NotebookMotion.Ink.Beat = .marks) -> some View {
        modifier(InkSetDown(beat: beat))
    }

    /// Made by hand with the card's ink: revealed along `path` on `beat`, as it was written (a margin note left to right, an
    /// underline, a ring swept once round). `edge` is the soft edge of the reveal in points: a few points for a small mark, the
    /// default for a line of handwriting. `tallyMarks`: how many marks a `.tally` beat draws.
    func inkRevealed(
        _ path: InkRevealPath = .leadingToTrailing, beat: NotebookMotion.Ink.Beat,
        edge: CGFloat = CGFloat(NotebookMotion.Ink.revealEdge), tallyMarks: Int = 3
    ) -> some View {
        modifier(InkReveal(path: path, beat: beat, edge: edge, tallyMarks: tallyMarks))
    }
}

extension Shape {
    /// Stroked by the pen: the stroke draws from the shape's start to its end on `beat` when its card's ink is written, and is
    /// plainly stroked otherwise. Dashes keep their places while the stroke grows.
    @MainActor
    func inkStroke<S: ShapeStyle>(_ content: S, style: StrokeStyle, beat: NotebookMotion.Ink.Beat = .stroke) -> some View {
        InkStroke(shape: self, content: content, style: style, beat: beat)
    }

    /// `inkStroke(_:style:beat:)` with a plain line of `lineWidth`.
    @MainActor
    func inkStroke<S: ShapeStyle>(_ content: S, lineWidth: CGFloat = 1, beat: NotebookMotion.Ink.Beat = .stroke) -> some View {
        InkStroke(shape: self, content: content, style: StrokeStyle(lineWidth: lineWidth), beat: beat)
    }
}

/// The card whose ink writes once (`inkWritesOnce`). New data is a new page of ink: the views are made anew for it, unwritten.
private struct InkOnce: ViewModifier {
    let place: String
    let fingerprint: Int

    @Environment(\.notebookMotion) private var motion

    @ViewBuilder
    func body(content: Content) -> some View {
        if motion == .full {
            content
                .modifier(MotionOnceHost(place: place, fingerprint: fingerprint, rule: .newContent) { phase, lead in
                    MotionEnvironment(keyPath: \.notebookInk, value: InkState(phase: phase, lead: lead))
                })
                .id(fingerprint)
        } else {
            content
        }
    }
}

private struct InkStroke<S: Shape, Content: ShapeStyle>: View {
    let shape: S
    let content: Content
    let style: StrokeStyle
    let beat: NotebookMotion.Ink.Beat

    @Environment(\.notebookInk) private var ink

    var body: some View {
        if ink.draws {
            shape
                .trim(from: 0, to: ink.isWritten ? 1 : 0)
                .stroke(content, style: style)
                .animation(ink.animation(beat), value: ink.isWritten)
        } else {
            shape.stroke(content, style: style)
        }
    }
}

private struct InkSetDown: ViewModifier {
    let beat: NotebookMotion.Ink.Beat

    @Environment(\.notebookInk) private var ink

    @ViewBuilder
    func body(content: Content) -> some View {
        if ink.draws {
            content
                .opacity(ink.isWritten ? 1 : 0)
                .animation(ink.animation(beat), value: ink.isWritten)
        } else {
            content
        }
    }
}

private struct InkReveal: ViewModifier {
    let path: InkRevealPath
    let beat: NotebookMotion.Ink.Beat
    let edge: CGFloat
    let tallyMarks: Int

    @Environment(\.notebookInk) private var ink

    @ViewBuilder
    func body(content: Content) -> some View {
        if ink.draws {
            content
                .mask {
                    InkRevealMask(progress: ink.isWritten ? 1 : 0, path: path, edge: edge)
                }
                .animation(ink.animation(beat, tallyMarks: tallyMarks), value: ink.isWritten)
        } else {
            content
        }
    }
}

/// The way a hand-made mark is revealed as it is written.
enum InkRevealPath: Sendable, Equatable {
    /// Left to right: handwriting, an underline, a brace, a check, a row of tally marks.
    case leadingToTrailing
    /// Top to bottom: a bracket.
    case topToBottom
    /// From the top leading corner to the bottom trailing one: the margin note's curved arrow.
    case diagonal
    /// Once round, clockwise, from where the pen sets down, given as a point of the mark's box (0…1 each way).
    case sweep(fromX: Double, fromY: Double)

    /// The pencil ring (`ring`, 96 × 60): its stroke starts at the left, a little above the middle (5.9, 21.3), and goes over
    /// the top.
    static let ring: InkRevealPath = .sweep(fromX: 5.9 / 96, fromY: 21.3 / 60)
    /// The tall ring around a rating figure (`ring-tall`, 60 × 92): from the upper left (6, 24), over the top.
    static let ringTall: InkRevealPath = .sweep(fromX: 6.0 / 60, fromY: 24.0 / 92)
}

/// The mask that reveals a mark along its path: everything shown at `progress` 1, nothing at 0, with a soft edge between, and
/// `NotebookMotion.Ink.revealBleed` beyond the frame on every side, so tilted handwriting and overshooting strokes stay whole.
/// Only its position or its trim changes with `progress`, so SwiftUI animates it like any other view.
private struct InkRevealMask: View {
    let progress: CGFloat
    let path: InkRevealPath
    let edge: CGFloat

    private static var bleed: CGFloat { CGFloat(NotebookMotion.Ink.revealBleed) }

    var body: some View {
        GeometryReader { proxy in
            let size: CGSize = proxy.size
            switch path {
            case .leadingToTrailing:
                band(covering: size.width + 2 * Self.bleed, across: size.height + 2 * Self.bleed)
                    .position(x: size.width / 2, y: size.height / 2)
            case .topToBottom:
                band(covering: size.height + 2 * Self.bleed, across: size.width + 2 * Self.bleed)
                    .rotationEffect(.degrees(90))
                    .position(x: size.width / 2, y: size.height / 2)
            case .diagonal:
                let diagonal: CGFloat = hypot(size.width, size.height)
                band(covering: diagonal + 2 * Self.bleed, across: diagonal + 2 * Self.bleed)
                    .rotationEffect(.radians(Double(atan2(size.height, size.width))))
                    .position(x: size.width / 2, y: size.height / 2)
            case .sweep(let fromX, let fromY):
                sweep(in: size, fromX: CGFloat(fromX), fromY: CGFloat(fromY))
                    .position(x: size.width / 2, y: size.height / 2)
            }
        }
    }

    /// A band opaque over `length` points and fading out over `edge` more, moved along its own length: at `progress` 1 the
    /// opaque part lies centred on the band's frame, at 0 the whole band lies before it. Rotated by the caller, it moves along
    /// the rotated direction.
    private func band(covering length: CGFloat, across breadth: CGFloat) -> some View {
        let total: CGFloat = length + edge
        let stops: [Gradient.Stop] = [
            Gradient.Stop(color: .black, location: 0),
            Gradient.Stop(color: .black, location: total > 0 ? length / total : 1),
            Gradient.Stop(color: .clear, location: 1),
        ]
        return LinearGradient(stops: stops, startPoint: .leading, endPoint: .trailing)
            .frame(width: total, height: breadth)
            .offset(x: edge / 2 - (1 - progress) * total)
    }

    /// A pie that opens clockwise from the direction of the point (`fromX`, `fromY`) of the box, seen from its centre: a circle
    /// trimmed to `progress` and stroked as wide as its diameter covers the disc out to the box's corners.
    private func sweep(in size: CGSize, fromX: CGFloat, fromY: CGFloat) -> some View {
        let reach: CGFloat = hypot(size.width, size.height) / 2 + Self.bleed
        let start: Double = Double(atan2((fromY - 0.5) * size.height, (fromX - 0.5) * size.width))
        return Circle()
            .trim(from: 0, to: progress)
            .stroke(Color.black, style: StrokeStyle(lineWidth: reach, lineCap: .butt))
            .frame(width: reach, height: reach)
            .rotationEffect(.radians(start))
    }
}
