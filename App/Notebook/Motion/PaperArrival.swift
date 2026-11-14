import AppPresentation
import SwiftUI

// Paper settles (docs/specs/notebook-motion.md, rule 3): cards and sheets move like paper laid down, a short way with
// opacity on a critically damped spring, and nothing bounces. Rows of an unfold arrive in order (`paperRow`), a sheet's content
// rises as the sheet arrives (`sheetPaper`), words that replace others come in with a small slide while the old ones fade
// (`changesAsPaper`), and a piece can arrive once and then simply be there (`arrivesOnce`, the cold-launch opening). With Reduce
// Motion an unfold is a plain fade and the rest does not move; in the UI tests' still mode every view is as it was drawn before
// there was motion.

/// How a piece of paper arrives.
enum PaperArrivalStyle: Sendable, Equatable {
    /// A card or a line laid down: `Paper.travel` up into place with opacity, on the paper spring.
    case card
    /// Words that take others' place: a smaller slide (`Paper.changeTravel`).
    case words
    /// The picture at the opening: opacity with a slight growth (`Opening.bloom`, `Opening.bloomScale`), a wash laid on paper.
    case bloom
    /// A landing card that is put on Home's page: it comes down `Paper.landingTravel` from above.
    case landing

    /// How far below its place the piece starts, in points.
    var travel: CGFloat {
        switch self {
        case .card: CGFloat(NotebookMotion.Paper.travel)
        case .words: CGFloat(NotebookMotion.Paper.changeTravel)
        case .landing: -CGFloat(NotebookMotion.Paper.landingTravel)
        case .bloom: 0
        }
    }

    /// The scale the piece starts at.
    var scale: CGFloat {
        self == .bloom ? CGFloat(NotebookMotion.Opening.bloomScale) : 1
    }

    var animation: Animation {
        self == .bloom ? NotebookMotion.Opening.bloom.animation : NotebookMotion.Paper.settle.animation
    }
}

extension View {
    /// Arrives once: the first time `place` shows anything (`rule: .firstOnly`), or when it shows other content than before
    /// (`.changeOnly`, `.newContent`), the view comes in as `style` says when it is in view; afterwards, and when it is rebuilt,
    /// it is simply there. `isReleased` false holds it at its start; `notBefore` is the earliest moment it starts.
    func arrivesOnce(
        at place: String, content fingerprint: Int = 0, rule: MotionOnceRule = .firstOnly, style: PaperArrivalStyle = .card,
        isReleased: Bool = true, notBefore: Date? = nil
    ) -> some View {
        modifier(PaperArrivalOnce(
            place: place, fingerprint: fingerprint, rule: rule, style: style, isReleased: isReleased, notBefore: notBefore
        ))
    }

    /// Words that give way to others (Home's verdict): when `fingerprint` changes, the old words fade out (`Paper.fold`) and
    /// the new ones arrive with a small slide; the first words a place shows are simply there, and so are words rebuilt
    /// unchanged. `place` names the spot in the notebook.
    func changesAsPaper(at place: String, content fingerprint: Int) -> some View {
        modifier(PaperChange(place: place, fingerprint: fingerprint))
    }

    /// One row of an unfold (Home's Notes): it waits a little below its place, unseen, until `arrived` turns true, then is laid
    /// down in its turn (`Paper.rowDelay`). What is written on it waits until it can be read. With Reduce Motion the row fades
    /// in where it is.
    func paperRow(_ index: Int, arrived: Bool) -> some View {
        modifier(PaperRow(index: index, arrived: arrived))
    }

    /// A sheet's content: it rises `Paper.sheetRise` into place as the sheet arrives, each time the sheet opens, and what is
    /// written on it waits for the sheet (`Paper.sheetLead`).
    func sheetPaper() -> some View {
        modifier(SheetPaper())
    }
}

/// A piece at one phase of its arrival: at its start it is unseen, a little below (or smaller than) its place.
struct PaperArrivalEffect: ViewModifier {
    let phase: MotionOncePhase
    let lead: TimeInterval
    let style: PaperArrivalStyle

    func body(content: Content) -> some View {
        let waits: Bool = phase == .armed
        content
            .opacity(waits ? 0 : 1)
            .offset(y: waits ? style.travel : 0)
            .scaleEffect(waits ? style.scale : 1)
            .animation(phase == .running ? style.animation.delay(lead) : nil, value: phase)
    }
}

private struct PaperArrivalOnce: ViewModifier {
    let place: String
    let fingerprint: Int
    let rule: MotionOnceRule
    let style: PaperArrivalStyle
    let isReleased: Bool
    let notBefore: Date?

    @Environment(\.notebookMotion) private var motion

    @ViewBuilder
    func body(content: Content) -> some View {
        if motion == .full {
            content
                .modifier(MotionOnceHost(
                    place: place, fingerprint: fingerprint, rule: rule, isReleased: isReleased, notBefore: notBefore
                ) { phase, lead in
                    PaperArrivalEffect(phase: phase, lead: lead, style: style)
                })
        } else {
            content
        }
    }
}

private struct PaperChange: ViewModifier {
    let place: String
    let fingerprint: Int

    @Environment(\.notebookMotion) private var motion

    @ViewBuilder
    func body(content: Content) -> some View {
        if motion == .full {
            // New words are a new view: the old one leaves on its removal, the new one arrives by its own once-only host.
            ZStack(alignment: .topLeading) {
                content
                    .arrivesOnce(at: place, content: fingerprint, rule: .changeOnly, style: .words)
                    .id(fingerprint)
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
            .animation(NotebookMotion.Paper.fold.animation, value: fingerprint)
        } else {
            content
        }
    }
}

private struct PaperRow: ViewModifier {
    let index: Int
    let arrived: Bool

    @Environment(\.notebookMotion) private var motion

    @ViewBuilder
    func body(content: Content) -> some View {
        switch motion {
        case .full:
            let delay: TimeInterval = NotebookMotion.Paper.rowDelay(index)
            content
                .notebookArrives(after: delay + NotebookMotion.Paper.rowReadable)
                .opacity(arrived ? 1 : 0)
                .offset(y: arrived ? 0 : CGFloat(NotebookMotion.Paper.travel))
                .animation(arrived ? NotebookMotion.Paper.settle.animation.delay(delay) : nil, value: arrived)
        case .reduced:
            content
                .opacity(arrived ? 1 : 0)
                .animation(arrived ? NotebookMotion.Reduced.fade.animation : nil, value: arrived)
        case .still:
            content
        }
    }
}

private struct SheetPaper: ViewModifier {
    @Environment(\.notebookMotion) private var motion
    @State private var settled = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if motion == .full {
            content
                .notebookArrives(after: NotebookMotion.Paper.sheetLead)
                .offset(y: settled ? 0 : CGFloat(NotebookMotion.Paper.sheetRise))
                .animation(NotebookMotion.Paper.settle.animation, value: settled)
                .onAppear {
                    settled = true
                }
        } else {
            content
        }
    }
}

/// Home's cold-launch opening (docs/specs/notebook-motion.md, "The opening"): the app's one orchestrated moment. Home opens on
/// the bare pad; when its first data is read (or `Opening.longestWait` has passed) the picture blooms in, then the verdict
/// card, the summary line and the two actions settle in, in that order. It plays once per run of the app, since every part
/// arrives once (`arrivesOnce`, each with its own place in the memory): not on coming back from the background, not when Home
/// is rebuilt, not for the example's Home, which is handed no opening.
struct HomeOpening: Sendable, Equatable {
    /// When the opening began; nil: not yet, its parts wait at their start.
    private(set) var begunAt: Date?

    var hasBegun: Bool { begunAt != nil }

    /// Starts the opening; later calls change nothing.
    mutating func begin(at now: Date = Date()) {
        if begunAt == nil { begunAt = now }
    }

    /// The moment `part` starts, once the opening has begun.
    func turn(of part: NotebookMotion.Opening.Part) -> Date? {
        begunAt?.addingTimeInterval(NotebookMotion.Opening.lead(part))
    }
}

extension View {
    /// One part of Home's opening: it waits at its start until the opening begins and its turn comes, then arrives, once per
    /// run of the app (the picture blooms, the rest is laid down like paper). With no opening (`nil`: the example's Home) the
    /// view is simply there. A part that only comes to be after the opening (the verdict card once the entitlement is known)
    /// arrives when it does, with no wait.
    @ViewBuilder
    func openingPart(_ part: NotebookMotion.Opening.Part, of opening: HomeOpening?) -> some View {
        if let opening {
            arrivesOnce(
                at: "home.opening." + String(part.rawValue), style: part == .picture ? .bloom : .card,
                isReleased: opening.hasBegun, notBefore: opening.turn(of: part)
            )
        } else {
            self
        }
    }
}

extension View {
    /// A landing card that can be flicked away (docs/specs/notebook-motion.md, "Paper settles"): dragged sideways it follows
    /// the finger and fades; let go past `Paper.flickDistance` (or thrown past `Paper.flickThrow` of its width) it leaves and
    /// `onFlick` is called, the same as closing it without an answer; let go short of that it settles back. A drag that is
    /// mostly vertical is left to the page's scrolling (`Paper.flickSlope`). Only in full motion; `isEnabled` false (the card
    /// has been answered) leaves it where it is.
    func flickedAway(isEnabled: Bool, onFlick: @escaping () -> Void) -> some View {
        modifier(FlickAway(isEnabled: isEnabled, onFlick: onFlick))
    }
}

private struct FlickAway: ViewModifier {
    let isEnabled: Bool
    let onFlick: () -> Void

    @Environment(\.notebookMotion) private var motion
    /// How far the card is dragged sideways, in points.
    @State private var dragged: CGFloat = 0
    @State private var width: CGFloat = 0

    @ViewBuilder
    func body(content: Content) -> some View {
        if motion == .full {
            content
                .offset(x: dragged)
                .opacity(1 - min(abs(dragged) / max(width, 1), 1) * 0.6)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.width
                } action: { newWidth in
                    width = newWidth
                }
                .simultaneousGesture(drag)
        } else {
            content
        }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { (value: DragGesture.Value) in
                guard isEnabled else { return }
                let sideways: Bool = NotebookMotion.Paper.dragsSideways(dx: Double(value.translation.width), dy: Double(value.translation.height))
                if sideways || dragged != 0 {
                    dragged = value.translation.width
                }
            }
            .onEnded { (value: DragGesture.Value) in
                guard isEnabled, dragged != 0 else { return }
                let flicks: Bool = NotebookMotion.Paper.flicksAway(
                    translation: Double(value.translation.width), predicted: Double(value.predictedEndTranslation.width), width: Double(width)
                )
                if flicks {
                    let direction: CGFloat = value.translation.width < 0 ? -1 : 1
                    withAnimation(NotebookMotion.Paper.fold.animation) {
                        dragged = direction * width
                    }
                    // It is gone when the fold is done.
                    let leave: Duration = .seconds(NotebookMotion.Paper.fold.duration)
                    Task { @MainActor in
                        try? await Task.sleep(for: leave)
                        onFlick()
                    }
                } else {
                    withAnimation(NotebookMotion.Paper.settle.animation) {
                        dragged = 0
                    }
                }
            }
    }
}
