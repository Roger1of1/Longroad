import AppPresentation
import FocusSession
import Insights
import SceneEngine
import SceneRendering
import SwiftUI

/// The scene Home (product v3, 13 November 2026; docs/plans/2026-11-13-product-v3.md): the picture is the page. It fills the screen
/// (`SceneHomePicture`), and what little is laid over it stands on its sky and on its ground (`SceneHomeOverlay`). Since 1 December 2026
/// no notes stand on the picture (Roger: they covered the figure and were a burden; D-UI-23). Where text would come down onto the figure
/// (a large text size) it scrolls in a view that ends above the figure. The header's mark opens the Notebook ("Details"); so does the
/// grabber on the grass in front of the road (`SceneNotebookHandleView`), and since 26 November 2026 a drag up from the grabber, the
/// picture or its words pulls the Notebook's paper up under the finger (`NotebookPull`); only the text's scroll view keeps its own
/// scrolling.
///
/// **Home is one picture, and the picture opens its own explanations** (D-UI-29 and D-UI-30, 25 and 26 December 2026;
/// `docs/plans/2026-12-26-picture-alone-and-living-widget.md`, 2). A touch on the road, the sky's piece or the person opens the page that
/// explains it (Recovery, Energy, You today; `ScenePart.page`), and nothing on Home changes. Until the picture has been touched once, one
/// quiet line over the grabber says that it can be (`SceneTouchHint`). At the foot stand two marks, the grabber and the quick note's; a card
/// comes only while a focus session runs (`SceneSessionFoot`), and the words at the top are then the session's. Until 26 December the
/// day's sentence stood at the top every day (now Details' title), and a card with "Focus 40 min" and "How do you feel?" at the foot (now a
/// row in Details, and the mark).
///
/// Home in every build a person gets, the App Store's too since 28 December 2026 (D-UI-34; `SceneHome`: in DEBUG with `-DVHome scene`),
/// wherever Home is not locked (`SceneScreenContent.scenePages`). Since UI plan lane 3 part 2 (U-1 step 1, 23 November 2026) it
/// draws its morning without a sleep record and the entitlement's pending seconds as the page before the paint: the notebook's paper,
/// the pencil's road and figure, the words in the notebook's inks (`SceneHomeSketch`); the locked Home and the example keep their own
/// pages.
///
/// - The cold-launch opening (docs/specs/notebook-motion.md): the picture blooms, then what stands at the foot; the still mode and Reduce
///   Motion show everything at rest (`openingPart`).
/// - VoiceOver reads the words where there are any, the picture's description, the header and the quick note's mark. The picture has an
///   action for each page a touch opens, named after the page (`ScenePictureActions`).
/// - On a sample day (D-UI-25, 24 December 2026) the same page stands at one moment (`fixedTime`) and wears the sample's stamp,
///   words and foot (`sample`, `SceneSampleChrome`, which says how to build one). Both nil: the person's own Home.
struct HomeScenePage: View {
    let model: SceneScreenModel
    /// What Home draws at a moment (`SceneScreenContent.homeFrame(at:)`).
    let homeFrame: (Date) -> HomeFrame
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions
    /// The one moment the page stands at, in place of the clock: the picture and its light, the words' ink, the geometry and the
    /// dates handed to `homeFrame`. Only the figure moves. Nil on the person's own Home.
    var fixedTime: Date? = nil
    /// The sample day's stamp, words and foot; nil on the person's own Home.
    var sample: SceneSampleChrome? = nil
    /// The cold launch's opening may play. False: the page is simply there (a sample day has just given way to it by a fade).
    var playsOpening: Bool = true

    /// The cold-launch opening: begun when Home's first data is read or after `Opening.longestWait`, played once per run of the app.
    @State private var opening = HomeOpening()
    /// The text column's measured height (`SceneHomeOverlay`), the size of the line on the ground and the height of the card at the foot,
    /// kept across the schedule's restarts.
    @State private var textBlockHeight: CGFloat?
    @State private var captionSize: CGSize?
    @State private var footHeight: CGFloat?
    /// The Notebook pulled up by hand: its paper, and the drag that moves it from any part of the page but the text's scroll view.
    @State private var pull = NotebookPull()
    /// Whether the line that says the picture can be touched still stands on this page (kept in `SceneHome.touchHint`).
    @State private var hint: SceneTouchHint = SceneHome.touchHint
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.notebookMotion) private var motion
    @Environment(\.locale) private var locale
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
    /// the status bar (`insets.top`, in `SceneHomeOverlay`), a card above the home indicator (`insets.bottom`); the marks at the foot where
    /// the picture's own geometry puts them.
    ///
    /// The Notebook's pull (`NotebookPull`) is on each layer, not on the page: the picture, the overlay's words and handle
    /// (`SceneHomeOverlay`), the card. A gesture on the page would sit over the text's scroll view too (a large text size), which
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
                    parts: parts(at: date), actions: actions, opening: openingForParts, onDataRead: { opening.begin() },
                    textBlockHeight: $textBlockHeight, captionSize: $captionSize, footHeight: footHeight, touches: touches, pull: pull,
                    sample: sample
                )
            }
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                foot(bottomInset: insets.bottom)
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
                    .environment(\.scenePictureActions, pictureActions(at: shown))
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

    /// The card at the foot: a running session's, on a schedule of its own, or a sample day's. None on every other day.
    @ViewBuilder
    private func foot(bottomInset: CGFloat) -> some View {
        if let sample {
            if let foot = sample.foot {
                card(bottomInset: bottomInset) { SceneSampleFoot(foot: foot, choices: sample.choices) }
            }
        } else {
            HomeTextTimeline(model: model, restarts: false) { date in
                sessionCard(homeFrame(date), bottomInset: bottomInset)
            }
        }
    }

    /// It comes and goes in the marks' place, as they do in its (`SceneHomeOverlay.groundMarks`).
    private func sessionCard(_ frame: HomeFrame, bottomInset: CGFloat) -> some View {
        ZStack {
            if frame.layout.showsSessionEntry, let panel = frame.panel {
                card(bottomInset: bottomInset) {
                    SceneSessionFoot(
                        panel: panel, now: frame.readouts.now, noted: noted,
                        onRateSegment: { prompt, rating in actions.rateSegment(prompt, rating, panel.progress.interval) },
                        onEnd: actions.endFocus
                    )
                }
                .transition(.opacity)
            }
        }
        .animation(motion == .still ? nil : NotebookMotion.Answer.words.animation, value: frame.layout.showsSessionEntry)
    }

    /// A card above the home indicator. Its height is measured (the marks and the text's scroll view keep above it): on the card itself, so
    /// that nothing is placed by the height of a foot without one, and from its upper edge: the air its footer keeps over it is ground (with
    /// that counted in, the first screen's line of words was 4 pt short of its room and was left out; 29 December 2026).
    private func card<Content: View>(bottomInset: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.bottom, max(bottomInset - 6, 0))
            .openingPart(.sceneStrip, of: openingForParts)
            // A container of its own, so that its place in VoiceOver's order is the card's as a whole (outside review A-16).
            .accessibilityElement(children: .contain)
            .accessibilitySortPriority(10)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height - NotebookMetrics.footerAir
            } action: { height in
                if footHeight != height { footHeight = height }
            }
            .notebookPull(pull, isOn: opensDetails, open: actions.openNotebook)
    }

    // MARK: - Touches

    /// The picture's parts that open their pages at `date`: on a settled morning (`SceneHomeSketch.Plan.pictureOpensPages`), once Home's
    /// readings are read, and not while a sample's days to try are up.
    private func parts(at date: Date) -> [ScenePart] {
        guard sample?.choices == nil, SceneHomePicture.plan(model: model, at: date).pictureOpensPages else { return [] }
        return homeFrame(date).readParts
    }

    /// The same pages for whoever does not tap the picture (VoiceOver, Voice Control, Switch Control).
    private func pictureActions(at date: Date) -> ScenePictureActions {
        let parts: [ScenePart] = parts(at: date)
        return ScenePictureActions(names: parts.map { $0.pageName.words(locale) }) { index in open(parts[index]) }
    }

    private var touches: SceneTouches {
        SceneTouches(hint: hint, open: open, captionShown: captionShown)
    }

    /// A touch on one of the picture's parts opens its page. The line that says so has then done its work; it goes once the page covers
    /// it, so that nothing under the finger moves.
    private func open(_ part: ScenePart) {
        actions.openDetail(part.page)
        guard hint != .learned else { return }
        SceneHome.touchHint = .learned
        Task {
            try? await Task.sleep(for: HomePictureCover.delay)
            hint = .learned
        }
    }

    /// The line stands on the person's own Home: from its first day there it has that day alone.
    private func captionShown(on today: LocalDay) {
        SceneHome.touchHint = SceneHome.touchHint.shown(on: today)
        hint = SceneHome.touchHint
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
