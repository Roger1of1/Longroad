import AppPresentation
import FocusSession
import SceneEngine
import SceneRendering
import SwiftUI

/// The scene Home (product v3, 13 November 2026; docs/plans/2026-11-13-product-v3.md): the picture is the page. It fills the screen
/// (`SceneHomePicture`), the verdict is set on its sky, and four small notes on the picture name what each of its parts means and
/// open its page (`SceneHomeOverlay`): Energy beside the sky's piece, You, today beside the figure's head, Recovery on the slope's
/// line, Day so far under the figure's feet. No line under the verdict says why (Roger, 28 November 2026): the notes say it. Where
/// they have no clear place between the measured
/// text block and the measured strip, or at an accessibility text size, the notes are a list under the verdict that scrolls. The
/// actions strip stays at the foot. The notebook button in the header opens the notebook; since 21 November 2026 a handle on the
/// sand between the ground notes and the strip shows the swipe (`SceneNotebookHandleView`) and opens it by a tap. Since 26 November
/// 2026 a drag up from the handle, the picture, its words or the strip pulls the Notebook's paper up under the finger
/// (`NotebookPull`), with the notes on the picture or as a list alike; only the list keeps its own scrolling.
///
/// Used in place of `HomePage` where `SceneHome` says so (the Beta builds' default, DEBUG's `-DVHome scene`; the public build never)
/// and Home is not locked (`SceneScreenContent.showsSceneHome`). Since UI plan lane 3 part 2 (U-1 step 1, 23 November 2026) it
/// draws its own first run, its morning without a sleep record and the entitlement's pending seconds as the page before the paint:
/// the notebook's paper, the pencil's road and figure, the words in the notebook's inks (`SceneHomeSketch`); the locked Home and the
/// example keep their own pages.
///
/// - The cold-launch opening (docs/specs/notebook-motion.md): the picture blooms, then the verdict (and on the first run its two
///   links), the four annotations 35 ms apart and the strip; the still mode and Reduce Motion show everything at rest
///   (`openingPart`).
/// - VoiceOver reads the verdict, the four annotations, the picture's description, then the actions.
struct HomeScenePage: View {
    let model: SceneScreenModel
    /// What Home draws at a moment (`SceneScreenContent.homeFrame(at:)`).
    let homeFrame: (Date) -> HomeFrame
    /// The footer's part of it alone (`SceneScreenContent.homeLayout(at:)`).
    let homeLayout: (Date) -> HomeLayout.Layout
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions

    /// The cold-launch opening: begun when Home's first data is read or after `Opening.longestWait`, played once per run of the app.
    @State private var opening = HomeOpening()
    /// The annotations' measured sizes (`SceneHomeOverlay`), kept across the schedule's restarts.
    @State private var measured: [SceneAnnotationLayout.Kind: CGSize] = [:]
    /// The text block's measured height (`SceneHomeOverlay`) and the foot's (the strip, a session's card over it).
    @State private var textBlockHeight: CGFloat?
    @State private var footHeight: CGFloat?
    /// The Notebook pulled up by hand: its paper, and the drag that moves it from any part of the page but the notes' list.
    @State private var pull = NotebookPull()
    /// The Notebook handle's caption, measured (`SceneHomeOverlay`).
    @State private var handleCaptionSize: CGSize?
    /// The handle's caption still shows: decided as Home comes into sight (it appears, or the app comes back to the foreground),
    /// never while the person looks at it, from how often the Notebook has been opened (`SceneHome.notebookOpens`).
    @State private var showsHandleCaption: Bool = SceneNotebookHandle.showsCaption(afterOpens: SceneHome.notebookOpens)
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.notebookMotion) private var motion
    /// Whether the picture painted when last drawn (nil: not drawn yet), for the first paint's bloom (`paintedPicture`).
    @State private var lastPaints: Bool?
    /// Since when the app has been active (nil: it is not).
    @State private var activeSince: Date?

    var body: some View {
        // Two readers. The outer keeps to the safe area, only to learn its insets: a reader that ignores the safe area is told
        // none, which left the header under the status bar and the strip on the home indicator (Mac round on 477ff45c, 17 November
        // 2026). The inner one ignores it, so the page is laid out over the whole screen, in the screen's own coordinates.
        GeometryReader { safe in
            let insets: EdgeInsets = safe.safeAreaInsets
            GeometryReader { proxy in
                page(size: proxy.size, insets: insets)
            }
            .ignoresSafeArea()
        }
        // The container's insets only (the status bar, the home indicator), never a keyboard's.
        .ignoresSafeArea(.keyboard)
        .onAppear { showsHandleCaption = SceneNotebookHandle.showsCaption(afterOpens: SceneHome.notebookOpens) }
        .onChange(of: scenePhase) { _, phase in
            // Decided while the app is out of sight, so it holds when the app comes back.
            if phase == .background {
                showsHandleCaption = SceneNotebookHandle.showsCaption(afterOpens: SceneHome.notebookOpens)
            }
            // A pull the system interrupted (a call, the app switcher) settles back.
            if phase != .active { pull.touchEnded(motion: motion) }
        }
        .task {
            // Never held up by a slow store: the opening starts at the latest after `Opening.longestWait`. A page that leaves
            // before then (the task is cancelled) begins nothing.
            do {
                try await Task.sleep(for: .seconds(NotebookMotion.Opening.longestWait))
            } catch {
                return
            }
            opening.begin()
        }
    }

    /// The page over the whole screen (`size`, safe areas included): the picture to every edge; the header and the verdict below
    /// the status bar (`insets.top`, in `SceneHomeOverlay`), the strip above the home indicator (`insets.bottom`); the notes where
    /// the picture's own geometry puts them, between the measured text block and the measured foot.
    ///
    /// The Notebook's pull (`NotebookPull`) is on each layer, not on the page: the picture, the overlay's words, notes and handle
    /// (`SceneHomeOverlay`), the strip. A gesture on the page would sit over the notes' list too, which must keep a vertical drag
    /// for its own scrolling; the list is the one layer without it. Over everything, the Notebook's paper while it is pulled.
    private func page(size: CGSize, insets: EdgeInsets) -> some View {
        let highest: CGFloat = NotebookPullPaper.highest(height: size.height, topInset: insets.top)
        return ZStack(alignment: .topLeading) {
            paintedPicture(size: size, bottomInset: insets.bottom)
                .openingPart(.picture, of: opening)
                .contentShape(.rect)
                .notebookPull(pull, open: actions.openNotebook)
            HomeTextTimeline(model: model) { date in
                SceneHomeOverlay(
                    model: model, frame: homeFrame(date), date: date, size: size, insets: insets, mentionsWhoop: mentionsWhoop,
                    noted: noted, actions: actions, opening: opening, onDataRead: { opening.begin() }, measured: $measured,
                    textBlockHeight: $textBlockHeight, footHeight: footHeight, handleCaptionSize: $handleCaptionSize,
                    showsHandleCaption: showsHandleCaption, pull: pull
                )
            }
            // The footer keeps its own schedule and its place across the session starting (Start focus becomes End focus).
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                foot(insets: insets)
                    .notebookPull(pull, open: actions.openNotebook)
            }
            .frame(width: size.width, height: size.height)
            NotebookPullPaper(pull: pull, size: size)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .onChange(of: highest, initial: true) { _, value in
            pull.highest = value
        }
    }

    /// The picture over the notebook's paper (UI plan lane 3 part 2): a full sketch leaves its sky clear on the paper, in the
    /// appearance's colours, without the margin rule (the scene Home's words start at 22 pt); a painted picture covers it to every
    /// edge. When the picture goes from a sketch to a painting while the page is on screen (the first day's settlement, minutes
    /// after "Get started"), the painting blooms in over the paper as the opening's picture does and the sketch fades under it
    /// (`NotebookMotion.Opening.paintBlooms` decides when: in session only, never over the cold launch's own opening, never on a
    /// return from the background); with Reduce Motion a plain fade; in the still mode, and from a painting to a sketch, at once.
    private func paintedPicture(size: CGSize, bottomInset: CGFloat) -> some View {
        let now: Date = Date()
        let paints: Bool = model.parameters(at: AppClock.shown(now), under: model.chrome).paintsWash
        let openingEndsAt: Date? = opening.turn(of: .picture).map { $0.addingTimeInterval(NotebookMotion.Opening.sceneLength) }
        let blooms: Bool = NotebookMotion.Opening.paintBlooms(
            wasPainting: lastPaints, paints: paints, isActive: scenePhase == .active, openingEndsAt: openingEndsAt,
            activeSince: activeSince, now: now
        )
        let bloom: Animation? = blooms ? motion.movement(NotebookMotion.Opening.bloom.animation) : nil
        return ZStack {
            NotebookPaper(.page, pattern: .grid(offset: NotebookMetrics.homeGridOffset), showsMarginRule: false)
            SceneHomePicture(model: model, size: size, bottomInset: bottomInset)
                .id(paints)
                .transition(Self.paintTransition(motion))
        }
        .frame(width: size.width, height: size.height)
        .animation(bloom, value: paints)
        .onChange(of: paints, initial: true) { _, painted in lastPaints = painted }
        .onChange(of: scenePhase, initial: true) { _, phase in activeSince = phase == .active ? Date() : nil }
    }

    /// How the painting comes and the sketch goes when the first paint blooms: the opening's bloom (opacity with a slight growth
    /// from `Opening.bloomScale`) over the sketch fading out; with Reduce Motion both a plain fade.
    private static func paintTransition(_ motion: NotebookMotionMode) -> AnyTransition {
        switch motion {
        case .full:
            let grows: AnyTransition = .modifier(
                active: BloomScale(scale: CGFloat(NotebookMotion.Opening.bloomScale)), identity: BloomScale(scale: 1)
            )
            return .asymmetric(insertion: AnyTransition.opacity.combined(with: grows), removal: .opacity)
        case .reduced:
            return .opacity
        case .still:
            return .identity
        }
    }

    /// A session's card over the strip, and the strip; their height together is measured (the notes keep above it).
    private func foot(insets: EdgeInsets) -> some View {
        VStack(spacing: 0) {
            // While a focus session runs, its entry in a card of its own above the strip.
            HomeTextTimeline(model: model) { date in
                sessionCard(homeFrame(date))
            }
            HomeTextTimeline(model: model, restarts: false) { date in
                // While the entitlement is pending (a few seconds, never in the purchase-free builds) nothing to act on
                // (`SceneHomeSketch`); the strip keeps its place, so nothing moves when it comes.
                let shows: Bool = SceneHomePicture.plan(model: model, at: date).showsStrip
                HomeFooter(layout: homeLayout(date), actions: actions)
                    .opacity(shows ? 1 : 0)
                    .allowsHitTesting(shows)
                    .accessibilityHidden(!shows)
            }
            .padding(.bottom, max(insets.bottom - 6, 0))
            .openingPart(.sceneStrip, of: opening)
            // A container of its own, so that its place in VoiceOver's order is the strip's as a whole (outside review A-16).
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(10)
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            if footHeight != height { footHeight = height }
        }
    }

    @ViewBuilder
    private func sessionCard(_ frame: HomeFrame) -> some View {
        if frame.layout.showsSessionEntry, let panel = frame.panel {
            SessionEntry(
                panel: panel, now: frame.readouts.now, mentionsWhoop: mentionsWhoop, noted: noted, firstUse: frame.focusFirstUse,
                placement: .ownCard,
                onRateSegment: { prompt, rating in actions.rateSegment(prompt, rating, panel.progress.interval) }
            )
            .padding(.horizontal, NotebookMetrics.trailingGutter)
            .padding(.bottom, 4)
            .accessibilitySortPriority(20)
        }
    }
}

/// The painting's slight growth as it blooms in (`HomeScenePage.paintTransition`), as the opening's picture grows
/// (`PaperArrivalStyle.bloom`).
private struct BloomScale: ViewModifier {
    let scale: CGFloat

    func body(content: Content) -> some View {
        content.scaleEffect(scale)
    }
}
