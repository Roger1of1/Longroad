import AppPresentation
import SwiftUI

/// The Notebook pulled up by hand on the scene Home (26 November 2026, `NotebookMotion.Pull`). Roger, on his phone: a swipe up on
/// the handle at the foot of Home pulled nothing; only a tap brought the Notebook up. Two causes:
/// - With the notes as a list (an accessibility text size, or a note with no clear place on the picture), the page switched its
///   swipe off (`simultaneousGesture(_:including: .subviews)`) so that the list could scroll, and the handle, a plain button, took
///   taps only. Every swipe on the handle did nothing at all.
/// - On the picture, the swipe opened the Notebook only once the finger had been lifted 70 pt higher, and nothing moved under the
///   finger before that. A grabber that does not move reads as stuck.
///
/// Now the Notebook's own paper rises from the screen's bottom edge under the finger (`NotebookPullPaper`) and opens it past
/// `NotebookMotion.Pull.openDistance`, or falls back when let go short of it. The pull is attached to every part of the page but
/// the text's scroll view (the notes' list until the notes left the scene Home on 1 December 2026, D-UI-23), which keeps its own
/// scrolling: the picture, the words on it, the handle (`SceneNotebookHandleView`, which also takes the tap) and the strip. It
/// lives on the page, outside Home's text timeline, so a timeline that starts afresh mid-pull cannot strand it; a touch taken away
/// (the system's, or a view that went) settles it back.
@MainActor
@Observable
final class NotebookPull {
    enum Phase: Equatable {
        /// No finger, or one that has not yet moved `NotebookMotion.Pull.startDistance`.
        case rest
        /// A drag that is not a pull (sideways, downwards): left alone until the finger lifts.
        case declined
        /// The paper follows the finger.
        case pulling
        /// Let go to open: the paper goes on to the sheet's place while the sheet rises, and is taken away under it.
        case opening
    }

    private(set) var phase: Phase = .rest
    /// How high the paper stands over the screen's bottom edge (points).
    private(set) var lift: CGFloat = 0
    /// The paper is drawn (from the pull's start until it has settled back, or until the sheet covers it).
    private(set) var showsPaper = false
    /// The paper fades out where it stands (Reduce Motion's way back).
    private(set) var fading = false
    /// The highest the paper goes: the sheet's top, over the bottom edge (the page sets it from its size).
    @ObservationIgnored var highest: CGFloat = 0
    /// Takes the paper away once it has settled back or the sheet covers it.
    @ObservationIgnored private var pending: Task<Void, Never>?

    /// The finger has moved `translation` since it touched down (only once a drag has started).
    func moved(_ translation: CGSize) {
        switch phase {
        case .opening, .declined:
            return
        case .rest:
            guard NotebookMotion.Pull.pulls(dx: Double(translation.width), dy: Double(translation.height)) else {
                phase = .declined
                return
            }
            phase = .pulling
            pending?.cancel()
            fading = false
            showsPaper = true
        case .pulling:
            break
        }
        lift = CGFloat(NotebookMotion.Pull.lift(dy: Double(translation.height), highest: Double(highest)))
    }

    /// The finger lifted after `translation`, its projected end `predicted`: open (`open`) or fall back.
    func released(_ translation: CGSize, predicted: CGSize, motion: NotebookMotionMode, open: () -> Void) {
        guard phase == .pulling else {
            if phase == .declined { phase = .rest }
            return
        }
        guard NotebookMotion.Pull.opens(dy: Double(translation.height), predictedDY: Double(predicted.height)) else {
            settle(motion)
            return
        }
        phase = .opening
        // Full motion: the paper rises on to the sheet's place as the sheet comes up under it. Reduce Motion and the still mode:
        // it stays where the finger left it and the sheet covers it.
        if motion == .full {
            withAnimation(NotebookMotion.Pull.handOff.animation) { lift = highest }
        }
        open()
        later(NotebookMotion.Pull.paperStays) { pull in
            pull.clear()
        }
    }

    /// The touch was taken away without being let go: a pull settles back. Asked once the gesture's own end has had its turn, so a
    /// pull that ended normally is never undone here.
    func touchEnded(motion: NotebookMotionMode) {
        switch phase {
        case .pulling: settle(motion)
        case .declined: phase = .rest
        case .rest, .opening: break
        }
    }

    /// Back to the bottom edge: sliding on the paper's settle, a plain fade with Reduce Motion, at once in the still mode.
    private func settle(_ motion: NotebookMotionMode) {
        phase = .rest
        switch motion {
        case .full:
            withAnimation(NotebookMotion.Paper.settle.animation) { lift = 0 }
            later(NotebookMotion.Paper.settle.settlingTime()) { pull in
                pull.hideIfAtRest()
            }
        case .reduced:
            withAnimation(NotebookMotion.Reduced.fade.animation) { fading = true }
            later(NotebookMotion.Reduced.fade.duration) { pull in
                pull.hideIfAtRest()
            }
        case .still:
            hideIfAtRest()
        }
    }

    /// `step` after `seconds`, unless a new pull starts first.
    private func later(_ seconds: TimeInterval, _ step: @escaping @MainActor (NotebookPull) -> Void) {
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self else { return }
            step(self)
        }
    }

    /// The paper goes, unless a new pull has started meanwhile.
    private func hideIfAtRest() {
        guard phase == .rest else { return }
        showsPaper = false
        lift = 0
        fading = false
    }

    /// The sheet covers the paper: taken away at once, unseen.
    private func clear() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            phase = .rest
            hideIfAtRest()
        }
    }
}

extension View {
    /// The Notebook's pull on this part of the scene Home, beside its own gestures: its buttons keep their taps, and a drag up
    /// from anywhere on it lifts the Notebook's paper (`NotebookPull`). `isOn` false: there is nothing to pull up (a sample day
    /// that offers no Details), and a drag does nothing.
    func notebookPull(_ pull: NotebookPull, isOn: Bool = true, open: @escaping () -> Void) -> some View {
        modifier(NotebookPulling(pull: pull, isOn: isOn, open: open))
    }
}

private struct NotebookPulling: ViewModifier {
    let pull: NotebookPull
    let isOn: Bool
    let open: () -> Void

    @Environment(\.notebookMotion) private var motion
    /// A drag is under way here; it resets when the drag ends or is cancelled.
    @GestureState private var dragging = false

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(drag, including: isOn ? .all : .subviews)
            .onChange(of: dragging) { _, now in
                guard !now else { return }
                NotebookPull.afterEnd(pull, motion: motion)
            }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: CGFloat(NotebookMotion.Pull.startDistance), coordinateSpace: .global)
            .updating($dragging) { _, state, _ in
                state = true
            }
            .onChanged { (value: DragGesture.Value) in
                pull.moved(value.translation)
            }
            .onEnded { (value: DragGesture.Value) in
                pull.released(value.translation, predicted: value.predictedEndTranslation, motion: motion, open: open)
            }
    }
}

extension NotebookPull {
    /// A gesture's touch is over (`GestureState` reset, after an end or a cancel): on the next turn of the main actor, so that the
    /// gesture's own end, when there was one, has been handled first.
    static func afterEnd(_ pull: NotebookPull, motion: NotebookMotionMode) {
        Task { @MainActor in
            pull.touchEnded(motion: motion)
        }
    }
}

/// The Notebook's paper while it is pulled up: the hub's own sheet paper (`NotebookPaper(.sheet)`), its top corners rounded as the
/// sheet's and its pencil grabber where the sheet has it (`NotebookHubSheet`), standing `NotebookPull.lift` over the bottom edge.
/// It takes no touch and says nothing to VoiceOver: the finger that moves it is already on the page, and the sheet follows.
struct NotebookPullPaper: View {
    let pull: NotebookPull
    let size: CGSize

    /// How far under the screen's top safe-area inset the paper stops when it is let go to open: a little under the system sheet's
    /// own top at full height, so the sheet, rising under it, covers it as they meet.
    static let sheetGap: CGFloat = 20

    /// The highest the paper goes on a screen `height` tall whose top safe-area inset is `topInset`.
    static func highest(height: CGFloat, topInset: CGFloat) -> CGFloat {
        max(height - topInset - sheetGap, 0)
    }

    var body: some View {
        if pull.showsPaper {
            let corners = UnevenRoundedRectangle(
                topLeadingRadius: NotebookMetrics.sheetCornerRadius, topTrailingRadius: NotebookMetrics.sheetCornerRadius
            )
            NotebookPaper(.sheet, pattern: .grid(offset: 0), showsMarginRule: true)
                .overlay(alignment: .top) {
                    MarkImage(.grabber)
                        .frame(width: 40, height: 6)
                        .foregroundStyle(NotebookColor.ink3.color.opacity(0.75))
                        .padding(.top, 8)
                }
                .clipShape(corners)
                .shadow(color: .black.opacity(0.12), radius: 10, x: 0, y: -2)
                .frame(width: size.width, height: size.height)
                .offset(y: size.height - pull.lift)
                .opacity(pull.fading ? 0 : 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
