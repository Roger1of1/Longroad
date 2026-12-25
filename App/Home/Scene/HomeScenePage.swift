import AppPresentation
import FocusSession
import SceneEngine
import SceneRendering
import SwiftUI

/// The scene Home (product v3, 13 November 2026; docs/plans/2026-11-13-product-v3.md): the picture is the page. It fills the screen
/// (`SceneHomePicture`), and the date and the day's sentence are set on its sky (`SceneHomeOverlay`). Since 1 December 2026 no notes
/// stand on the picture (Roger: they covered the figure and were a burden; D-UI-23). Where the text would come down onto the figure
/// (a large text size) it scrolls in a view that ends above the figure. The actions strip stays at the foot. The header's button
/// opens the Notebook ("Details"); since 21 November 2026 so does the grabber on the sand between the ground line and the strip
/// (`SceneNotebookHandleView`), and since 26 November 2026 a drag up from the grabber, the picture, its words or the strip pulls the
/// Notebook's paper up under the finger (`NotebookPull`); only the text's scroll view keeps its own scrolling.
///
/// **The picture explains itself** (D-UI-25, 25 December 2026; `docs/plans/2026-12-24-clear-first-minute.md`, 3.3, 3.4 and 3.10). The
/// foot card's first row is the key to it (`SceneKeyRow`: Energy, Recovery, You today). A touch on a cell, or on the sky's piece, the
/// hill or the person, is answered at the top in the words' place, with a light tick and nothing before it; the part then answers
/// quietly in the picture (`sceneHighlight`). The second touch opens its page. What a touch does is `SceneTouch`'s, which this page
/// keeps; how long an answer stands is `SceneAnswerClock`'s. `asked` lets a link from outside have a part answered.
///
/// Used in place of `HomePage` where `SceneHome` says so (the Beta builds' default, DEBUG's `-DVHome scene`; the public build never)
/// and Home is not locked (`SceneScreenContent.showsSceneHome`). Since UI plan lane 3 part 2 (U-1 step 1, 23 November 2026) it
/// draws its own first run, its morning without a sleep record and the entitlement's pending seconds as the page before the paint:
/// the notebook's paper, the pencil's road and figure, the words in the notebook's inks (`SceneHomeSketch`); the locked Home and the
/// example keep their own pages.
///
/// - The cold-launch opening (docs/specs/notebook-motion.md): the picture blooms, then the verdict (and on the first run its two
///   links), then the strip with the handle; the still mode and Reduce Motion show everything at rest (`openingPart`).
/// - VoiceOver reads the words (and on the first run their links), the picture's description, then the key row's three buttons, each
///   with its whole answer, and the actions. A double tap on a cell opens its page.
/// - On a sample day (D-UI-25, 24 December 2026) the same page stands at one moment (`fixedTime`) and wears the sample's stamp,
///   words and foot (`sample`, `SceneSampleChrome`, which says how to build one). Both nil: the person's own Home.
struct HomeScenePage: View {
    let model: SceneScreenModel
    /// What Home draws at a moment (`SceneScreenContent.homeFrame(at:)`).
    let homeFrame: (Date) -> HomeFrame
    /// The footer's part of it alone (`SceneScreenContent.homeLayout(at:)`).
    let homeLayout: (Date) -> HomeLayout.Layout
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions
    /// The one moment the page stands at, in place of the clock: the picture and its light, the words' ink, the geometry and the
    /// dates handed to `homeFrame` and `homeLayout`. Only the figure moves. Nil on the person's own Home.
    var fixedTime: Date? = nil
    /// The sample day's stamp, words and foot in place of the date, the day's sentence and Home's actions; nil on the person's own
    /// Home.
    var sample: SceneSampleChrome? = nil
    /// The cold launch's opening may play. False: the page is simply there (a sample day has just given way to it by a fade).
    var playsOpening: Bool = true
    /// A part to have answered as if it had been touched, asked for from outside the page: the widget's answer opens the app on it
    /// (`SceneScreenContent`). Taken, and set back to nil, once Home's readings are in.
    var asked: Binding<ScenePart?> = .constant(nil)

    /// The cold-launch opening: begun when Home's first data is read or after `Opening.longestWait`, played once per run of the app.
    @State private var opening = HomeOpening()
    /// The text column's measured height (`SceneHomeOverlay`) and the foot's (the strip, a session's card over it), kept across
    /// the schedule's restarts.
    @State private var textBlockHeight: CGFloat?
    @State private var footHeight: CGFloat?
    /// The Notebook pulled up by hand: its paper, and the drag that moves it from any part of the page but the text's scroll view.
    @State private var pull = NotebookPull()
    /// What was touched last, on the picture, in the key row or on the words, and stands answered at the top.
    @State private var touch = SceneTouch()
    /// How many answers a finger has asked for: each new one is felt as a light tick.
    @State private var ticks = 0
    /// Whether the line that says the picture can be touched still stands (kept in `SceneHome.touchHint`).
    @State private var hint: SceneTouchHint = SceneHome.touchHint
    /// Home's readings have been read once; before that nothing can answer.
    @State private var isRead = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.sceneAnimationPaused) private var isHidden
    @Environment(\.notebookMotion) private var motion
    /// Whether the picture painted when last drawn (nil: not drawn yet), for the first paint's bloom (`paintedPicture`).
    @State private var lastPaints: Bool?
    /// Since when the app has been active (nil: it is not).
    @State private var activeSince: Date?
    /// Which sample day's picture lies on top while one dissolves into the next.
    @State private var sampleLayers = SampleLayers()

    /// What the opening's parts are handed: nil where nothing plays (a sample day, `playsOpening` false).
    private var openingForParts: HomeOpening? {
        sample == nil && playsOpening ? opening : nil
    }

    /// The page opens Details: its header button, the grabber and the pull (a sample day may not).
    private var opensDetails: Bool {
        sample?.showsDetails ?? true
    }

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
        .modifier(SceneAnswerClock(touch: $touch, inSight: isRead && !isCovered))
        .choiceFeedback(ticks)
        .onChange(of: OutsideAsk(part: asked.wrappedValue, isRead: isRead), initial: true) { _, ask in
            answerFromOutside(ask)
        }
        // Another sample day: what was asked of the one before is put away.
        .onChange(of: sample?.day) { touch.putAway() }
        // A sample day opened over Home may have taught what the hint says.
        .onChange(of: isCovered) { _, covered in
            if !covered { hint = SceneHome.touchHint }
        }
        .onChange(of: scenePhase) { _, phase in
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
    /// the status bar (`insets.top`, in `SceneHomeOverlay`), the strip above the home indicator (`insets.bottom`); the handle where
    /// the picture's own geometry and the measured foot put it.
    ///
    /// The Notebook's pull (`NotebookPull`) is on each layer, not on the page: the picture, the overlay's words and handle
    /// (`SceneHomeOverlay`), the strip. A gesture on the page would sit over the text's scroll view too (a large text size), which
    /// must keep a vertical drag for its own scrolling; it is the one layer without it. Over everything, the Notebook's paper while
    /// it is pulled.
    private func page(size: CGSize, insets: EdgeInsets) -> some View {
        let highest: CGFloat = NotebookPullPaper.highest(height: size.height, topInset: insets.top)
        return ZStack(alignment: .topLeading) {
            paintedPicture(size: size, bottomInset: insets.bottom)
                .openingPart(.picture, of: openingForParts)
                .contentShape(.rect)
                .notebookPull(pull, isOn: opensDetails, open: actions.openNotebook)
            // A sample's words change with its day, in place; its moment never does.
            HomeTextTimeline(model: model, restarts: sample == nil) { scheduled in
                let date: Date = fixedTime ?? scheduled
                SceneHomeOverlay(
                    model: model, frame: homeFrame(date), date: date, size: size, insets: insets, mentionsWhoop: mentionsWhoop,
                    noted: noted, actions: actions, opening: openingForParts, onDataRead: readingsAreIn,
                    textBlockHeight: $textBlockHeight, footHeight: footHeight, touch: touch, touches: touches, pull: pull, sample: sample
                )
            }
            // The footer keeps its own schedule and its place across the session starting (Start focus becomes End focus).
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                foot(insets: insets)
                    .notebookPull(pull, isOn: opensDetails, open: actions.openNotebook)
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
    ///
    /// On a sample page another `SceneSampleChrome.day` dissolves in over the one before (`sampleTransition`). The pictures have a
    /// stack of their own, so that one that leaves goes under the one that comes, never under the paper.
    private func paintedPicture(size: CGSize, bottomInset: CGFloat) -> some View {
        let now: Date = Date()
        let shown: Date = fixedTime ?? AppClock.shown(now)
        let paints: Bool = model.parameters(at: shown, under: model.chrome).paintsWash
        let openingEndsAt: Date? = opening.turn(of: .picture).map { $0.addingTimeInterval(NotebookMotion.Opening.sceneLength) }
        let blooms: Bool = NotebookMotion.Opening.paintBlooms(
            wasPainting: lastPaints, paints: paints, isActive: scenePhase == .active, openingEndsAt: openingEndsAt,
            activeSince: activeSince, now: now
        )
        let bloom: Animation? = blooms ? motion.movement(NotebookMotion.Opening.bloom.animation) : nil
        let transition: AnyTransition = sample == nil ? Self.paintTransition(motion) : Self.sampleTransition(motion)
        return ZStack {
            NotebookPaper(.page, pattern: .grid(offset: NotebookMetrics.homeGridOffset), showsMarginRule: false)
            ZStack {
                SceneHomePicture(model: model, size: size, bottomInset: bottomInset, fixedTime: fixedTime)
                    .environment(\.sceneHighlight, touch.part)
                    .id(PictureIdentity(paints: paints, day: sample?.day))
                    .transition(transition)
                    .zIndex(sampleLayers.layer(of: sample?.day))
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(bloom, value: paints)
        .animation(motion.sampleDissolve, value: sample?.day)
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

    /// How one sample day's picture gives way to the next: the new one dissolves in over the old one, which stays whole until it is
    /// covered and only then goes. Two half-clear pictures would let the paper through between them, a dark flash in the dark
    /// appearance.
    private static func sampleTransition(_ motion: NotebookMotionMode) -> AnyTransition {
        guard let dissolve = motion.sampleDissolveCurve else { return .identity }
        let covered: Animation = Animation.linear(duration: 0.01).delay(dissolve.duration)
        return .asymmetric(
            insertion: AnyTransition.opacity.animation(dissolve.animation), removal: AnyTransition.opacity.animation(covered)
        )
    }

    /// A session's card over the strip, and the strip; their height together is measured (the handle and the text's scroll view
    /// keep above it).
    private func foot(insets: EdgeInsets) -> some View {
        VStack(spacing: 0) {
            // While a focus session runs, its entry in a card of its own above the strip (a sample day has none).
            if sample == nil {
                HomeTextTimeline(model: model) { date in
                    sessionCard(homeFrame(date))
                }
            }
            strip
                .padding(.bottom, max(insets.bottom - 6, 0))
                .openingPart(.sceneStrip, of: openingForParts)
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

    /// Home's actions with the key row over them, or the sample day's own card.
    @ViewBuilder
    private var strip: some View {
        if let sample {
            HomeTextTimeline(model: model, restarts: false) { scheduled in
                let date: Date = fixedTime ?? scheduled
                SceneSampleFoot(sample: sample, layout: homeLayout(date), actions: actions) { keyRow(at: date) }
            }
        } else {
            HomeTextTimeline(model: model, restarts: false) { date in
                let plan: SceneHomeSketch.Plan = SceneHomePicture.plan(model: model, at: date)
                let layout: HomeLayout.Layout = homeLayout(date)
                HomeFooter(layout: layout, actions: actions) {
                    // Not on the first run, which has nothing to read yet, nor beside a session's own entry.
                    if layout.showsKeyRow, plan.pictureOpensPages {
                        SceneFootRow { keyRow(at: date) }
                    }
                }
                // While the entitlement is pending (a few seconds, never in the purchase-free builds) nothing to act on
                // (`SceneHomeSketch`); the strip keeps its place, so nothing moves when it comes.
                .opacity(plan.showsStrip ? 1 : 0)
                .allowsHitTesting(plan.showsStrip)
                .accessibilityHidden(!plan.showsStrip)
            }
        }
    }

    private func keyRow(at date: Date) -> SceneKeyRow {
        SceneKeyRow(
            cells: homeFrame(date).keyCells(calendar: .autoupdatingCurrent),
            daylight: SceneDaylight(at: date, calendar: .autoupdatingCurrent), family: model.figureFamily, answering: touch.part,
            touched: { part in touched(.part(part)) }, open: { part in open(.page(part.page)) }
        )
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

    // MARK: - Touches

    /// A sheet lies over the page, or is on its way: Home's own (`SceneScreenModel`), or whatever hides a sample's picture.
    private var isCovered: Bool {
        isHidden || model.otherSheetPresented || model.endSheet != nil
    }

    private var touches: SceneTouches {
        SceneTouches(
            hint: hint, touched: { target, day in touched(target, day: day) }, open: open,
            hintShown: { today in remember(hint.shown(on: today)) }
        )
    }

    /// Every touch comes through here: a cell's, the picture's, the words'. The words change with this very update, the tick with them;
    /// the picture's own answer runs after (`sceneHighlight`). `day`: what stands behind the day's sentence, where the words were touched.
    private func touched(_ target: SceneTouch.Target, day: SceneDayAdvice? = nil) {
        let before: SceneTouch.Asked? = touch.asked
        let opening: SceneTouch.Opening? = touch.touch(target, day: day)
        if touch.asked != before, touch.asked != nil { ticks += 1 }
        if case .part = target { remember(.learned) }
        if let opening { open(opening) }
    }

    private func open(_ opening: SceneTouch.Opening) {
        switch opening {
        case .page(let page): actions.openDetail(page)
        case .details: actions.openNotebook()
        }
    }

    private func remember(_ newHint: SceneTouchHint) {
        guard newHint != hint else { return }
        hint = newHint
        SceneHome.touchHint = newHint
    }

    private func readingsAreIn() {
        opening.begin()
        isRead = true
    }

    /// A part asked for from outside, and whether it can be answered yet.
    private struct OutsideAsk: Equatable {
        let part: ScenePart?
        let isRead: Bool
    }

    /// Answers the part a link asked for, without a tick: no finger is on the page. A part that does not answer here (the person, with
    /// body age off) leaves the day's words.
    private func answerFromOutside(_ ask: OutsideAsk) {
        guard let part = ask.part, ask.isRead else { return }
        asked.wrappedValue = nil
        guard homeLayout(fixedTime ?? AppClock.shown(Date())).parts.contains(part) else { return }
        touch = SceneTouch(asked: .part(part))
    }
}

/// What makes the page's picture another one: a painting after a sketch, or another sample day.
private struct PictureIdentity: Hashable {
    let paints: Bool
    let day: String?
}

/// The order the sample days were drawn in: each new one lies over the last while it dissolves in. Written as the page is drawn
/// and read there alone, so nothing observes it.
@MainActor
private final class SampleLayers {
    private var day: String?
    private var top: Double = 0

    func layer(of day: String?) -> Double {
        if self.day != day {
            self.day = day
            top += 1
        }
        return top
    }
}

extension NotebookMotionMode {
    /// How long one sample day's picture takes to give way to the next; nil: at once (the still mode).
    fileprivate var sampleDissolveCurve: MotionCurve? {
        switch self {
        case .full: NotebookMotion.Sample.dissolve
        case .reduced: NotebookMotion.Sample.reducedDissolve
        case .still: nil
        }
    }

    fileprivate var sampleDissolve: Animation? {
        sampleDissolveCurve?.animation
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
