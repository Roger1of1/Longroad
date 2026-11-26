import AppCore
import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI

/// What is laid over the scene Home's picture at one moment (`HomeScenePage`): the header (the date, the notebook button and the
/// settings button), a notification's landing card, the verdict and the why line, the four annotations placed from the picture's
/// own geometry (`SceneGeometry`, `SceneAnnotationLayout`), and the taps on the sky's piece and the figure. All of it in the ink of the
/// time of day (`SceneInk`).
///
/// Nothing is guessed (20 November 2026, outside review A-1): the text block at the top (the date, a landing card, the verdict, the
/// why line) is measured here, the strip at the foot by the page (`footHeight`), and each note is drawn once, invisible, for its size.
/// The placement (`SceneAnnotationLayout.arrange`) stands each note beside what it names, between those two measured edges and
/// clear of every frame the figure draws (`SceneGeometry.figureZones`, 26 November 2026), when every note has a clear place there;
/// when one has none (a small screen, a three-line verdict, a landing card, a large text size), when the text block comes down onto
/// the figure, or when the text size is an accessibility size, the notes are a list under the why line in a scroll view that ends
/// above the figure (`SceneAnnotationLayout.listBottom`), and no word lies over it. Until the measures are in, no note is drawn (the
/// opening brings them in anyway). The notes scale with every text size, as the verdict does: on the picture up to the sizes it
/// holds, in the list beyond.
///
/// The Notebook's handle (21 November 2026, `SceneNotebookHandle`) stands in the band between the lowest ground note (or, with the
/// notes as a list, the sand under the figure's feet) and the foot's measured top: its grabber and, while its life lasts and off the
/// accessibility text sizes, its measured one-line caption; the grabber alone where the caption does not fit; nothing where not even
/// that does. A drag up from anything here but the list pulls the Notebook up (`NotebookPull`).
struct SceneHomeOverlay: View {
    let model: SceneScreenModel
    let frame: HomeFrame
    let date: Date
    let size: CGSize
    let insets: EdgeInsets
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions
    let opening: HomeOpening
    let onDataRead: () -> Void
    /// The notes' measured sizes, by kind.
    @Binding var measured: [SceneAnnotationLayout.Kind: CGSize]
    /// The text block's measured height (the date to the why line, without the status bar's inset).
    @Binding var textBlockHeight: CGFloat?
    /// The measured height of what stands at the foot: the strip, and a focus session's card over it (`HomeScenePage`).
    let footHeight: CGFloat?
    /// The Notebook handle's caption, measured at the current text size.
    @Binding var handleCaptionSize: CGSize?
    /// The handle's caption still shows (the page decides it as Home comes into sight).
    let showsHandleCaption: Bool
    /// The Notebook pulled up by hand (`NotebookPull`, the page's): on everything here but the notes' list, which scrolls.
    let pull: NotebookPull

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    /// The words on the page before the paint (`SceneHomeSketch.Plan.onPaper`): the notebook's own inks, in the appearance's
    /// colours (never the time of day's), with no veil (there is no wash under them).
    private static var paperWords: SceneInk.Words {
        SceneInk.Words(
            primary: NotebookColor.ink.color, secondary: NotebookColor.ink2.color, veil: .clear, veilStrength: 0, solid: false
        )
    }

    /// One zone's words: the time of day's over a painted picture, the notebook's on paper.
    private func inkWords(_ ink: SceneInk, _ zone: SceneInkTable.Zone, _ plan: SceneHomeSketch.Plan) -> SceneInk.Words {
        plan.onPaper ? Self.paperWords : ink.words(in: zone)
    }

    /// The pen's marks in the words' column (the first run's links, the backfill's rule): the words' ink over a painted picture,
    /// nil (the pen's own colours, by the appearance) on paper (`SceneHomeSketch.Plan.penTakesWordsInk`, D-UI-17).
    private func penInk(_ ink: SceneInk.Words, _ plan: SceneHomeSketch.Plan) -> Color? {
        plan.penTakesWordsInk ? ink.primary : nil
    }

    /// The backfill's rule's track over a painted picture: the words' ink at `ruleTrackOpacity`; nil (the printed rule) on paper.
    private func ruleTrackInk(_ ink: SceneInk.Words, _ plan: SceneHomeSketch.Plan) -> Color? {
        guard plan.penTakesWordsInk else { return nil }
        let opacity: Double = Self.ruleTrackOpacity(increasedContrast: contrast == .increased)
        return ink.primary.opacity(opacity)
    }

    /// How strong the rule's track is in the words' ink over a painted picture: quiet beside its progress (the full ink), by day
    /// and at night (the prototype's `?state=painted&words=fetching`, 24 November 2026); stronger under Increase Contrast, as the
    /// Notebook handle's grabber is (`SceneNotebookHandleView.gripOpacity`).
    static func ruleTrackOpacity(increasedContrast: Bool) -> Double {
        increasedContrast ? 0.34 : 0.22
    }

    /// Words 24 pt apart between the first run's two links: the links' own 6 pt of padding on either side, and 12.
    private static let linkSpacing: CGFloat = 12

    /// The text column's inner margins, as drawn (the date and the verdict start 22 pt in; the verdict keeps 28 pt on the right).
    private static let columnLeading: CGFloat = 22
    private static let columnTrailing: CGFloat = 28
    /// The why line's widest measure, so that it breaks as a sentence and not across the sky's piece on a wide screen.
    private static let whyLineMaxWidth: CGFloat = 330
    /// The column's air under the status bar.
    private static let columnTop: CGFloat = 2

    var body: some View {
        let parameters: SceneParameters = model.parameters(at: date, under: model.chrome)
        let figureBody: SceneFigureBody? = SceneHomePicture.figureBody(model: model, parameters: parameters, at: date)
        // The same context as the picture's (`SceneHomePicture`): the bottom inset moves the ground.
        let sceneContext: SceneRenderContext = .appFullScreen(screenBottomInset: insets.bottom)
        let geometry = SceneGeometry(size: size, parameters: parameters, context: sceneContext, figureBody: figureBody)
        let ink = SceneInk(
            daylight: SceneDaylight(at: date, calendar: .autoupdatingCurrent), contrast: contrast, reduceTransparency: reduceTransparency
        )
        let plan: SceneHomeSketch.Plan = SceneHomePicture.plan(model: model, at: date)
        let words: SceneHomeWords = homeWords(plan)
        let arrangement: SceneAnnotationLayout.Arrangement? = arrange(words, geometry, parameters)
        let asList: Bool = arrangement == .list
        ZStack(alignment: .topLeading) {
            // What a drag up from pulls the Notebook (`NotebookPull`): the taps on the picture, the words and the notes on it. Their
            // empty space is not theirs: a drag there starts on the picture, which pulls too.
            ZStack(alignment: .topLeading) {
                if plan.notes != .none {
                    taps(geometry)
                }
                if !asList {
                    column(words, ink, plan)
                        .padding(.top, insets.top + Self.columnTop)
                        .frame(width: size.width, alignment: .topLeading)
                    if case .onPicture(let placed)? = arrangement {
                        annotations(placed, words, ink, plan)
                    }
                }
            }
            .notebookPull(pull, open: actions.openNotebook)
            // The list keeps a vertical drag for its scrolling.
            if asList {
                listColumn(words, ink, plan, geometry)
            }
            // The handle takes its own taps and pulls (`SceneNotebookHandleView`).
            if plan.showsHandle, let placedHandle: SceneNotebookHandle.Placed = handlePlacement(arrangement, geometry) {
                handleView(placedHandle, ink, plan)
            }
            #if DEBUG
            if DebugLaunchScreen.marksFigureReach {
                figureReachMarks(geometry)
            }
            #endif
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(alignment: .topLeading) { measurers(words, ink, plan) }
        .onChange(of: frame.readouts.isLoaded, initial: true) { _, isLoaded in
            if isLoaded { onDataRead() }
        }
    }

    // MARK: - Words

    /// The why line and the annotations: nothing until the readouts are read, and during a focus session only the entries Home shows
    /// then (the session's own card sits where the ground pair would).
    /// In the sketch states (`SceneHomeSketch`): no words while the entitlement is pending, no notes on the first run, and on a
    /// morning without a sleep record only the notes that hold a reading.
    private func homeWords(_ plan: SceneHomeSketch.Plan) -> SceneHomeWords {
        guard plan.showsWords, frame.readouts.isLoaded, frame.layout.showsValues else { return .empty }
        let entries: [HomeLayout.Entry] = frame.layout.entries
        let all: SceneHomeWords = SceneHomeWords.make(
            slope: frame.readouts.slope, weather: frame.readouts.weather, road: frame.readouts.road,
            figureAge: frame.readouts.figureAge, entries: entries, now: date, calendar: .autoupdatingCurrent
        )
        switch plan.notes {
        case .none: return all.withoutNotes
        case .withReadingsOnly: return all.withReadingsOnly
        case .all: return all
        }
    }

    private func zone(of kind: SceneHomeWords.Annotation.Kind) -> SceneInkTable.Zone {
        switch kind {
        case .energy, .you: .skyMiddle
        case .recovery, .road: .ground
        }
    }

    private func openingPart(of kind: SceneHomeWords.Annotation.Kind) -> NotebookMotion.Opening.Part {
        switch kind {
        case .energy: .energyNote
        case .you: .youNote
        case .recovery: .recoveryNote
        case .road: .roadNote
        }
    }

    // MARK: - The column under the status bar

    /// The date, a landing card, the verdict and the why line; its height is measured (`textBlockHeight`) wherever it stands.
    private func column(_ words: SceneHomeWords, _ ink: SceneInk, _ plan: SceneHomeSketch.Plan) -> some View {
        let top: SceneInk.Words = inkWords(ink, .skyTop, plan)
        return VStack(alignment: .leading, spacing: 8) {
            header(top)
            if let landing = model.landing {
                landingCard(landing)
            }
            if plan.showsWords {
                verdictBlock(words, top, plan)
            }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            if textBlockHeight != height { textBlockHeight = height }
        }
    }

    /// The notes as a list under the why line (no clear place on the picture, the text reaching the figure, or an accessibility
    /// text size): the column and the list scroll together between the status bar and the figure's head
    /// (`SceneAnnotationLayout.listBottom`). Before 26 November 2026 the list ran on down to the strip, over the figure, on a
    /// veil: at a large text size the words covered the figure (Roger, on his phone).
    private func listColumn(
        _ words: SceneHomeWords, _ ink: SceneInk, _ plan: SceneHomeSketch.Plan, _ geometry: SceneGeometry
    ) -> some View {
        let stripTop: CGFloat = size.height - (footHeight ?? 0)
        let bottom: CGFloat = SceneAnnotationLayout.listBottom(figureZones: geometry.figureZones, stripTop: stripTop)
        return ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                column(words, ink, plan)
                notesList(words, ink, plan)
            }
            .padding(.top, Self.columnTop)
            .padding(.bottom, SceneAnnotationLayout.gapOverStrip)
            .frame(width: size.width, alignment: .topLeading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: size.width, height: max(bottom - insets.top, 0))
        .padding(.top, insets.top)
        .accessibilityIdentifier(AccessibilityID.Scene.notesList)
    }

    private func notesList(_ words: SceneHomeWords, _ ink: SceneInk, _ plan: SceneHomeSketch.Plan) -> some View {
        let listWords: SceneInk.Words = plan.onPaper
            ? Self.paperWords : ink.words(in: .skyMiddle).veiled(atLeast: SceneVeil.listStrength)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(words.annotations, id: \.kind) { annotation in
                SceneAnnotationView(annotation: annotation, words: listWords, style: .listRow) {
                    actions.openDetail(annotation.kind.entry)
                }
                .openingPart(openingPart(of: annotation.kind), of: opening)
            }
        }
        .padding(.leading, Self.columnLeading - SceneAnnotationLayout.paddingX)
        .padding(.trailing, Self.columnTrailing)
        .sceneVeil(listWords)
    }

    private func header(_ ink: SceneInk.Words) -> some View {
        HStack(spacing: 0) {
            TimelineView(.everyMinute) { context in
                Text(AppClock.shown(context.date), format: .dateTime.weekday(.wide).month(.wide).day())
                    .notebookText(.headerLabel, ink: ink.secondary)
                    .textCase(.lowercase)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.leading, Self.columnLeading)
            Spacer(minLength: 8)
            Button(action: actions.openNotebook) {
                MarkImage(.page)
                    .frame(width: iconSize, height: iconSize)
            }
            .buttonStyle(SceneIconButtonStyle(ink: ink.primary))
            .accessibilityLabel(Text("scene.notebook.button"))
            .accessibilityIdentifier(AccessibilityID.Scene.notebookButton)
            Button(action: actions.openSettings) {
                MarkImage(.settings)
                    .frame(width: iconSize, height: iconSize)
            }
            .buttonStyle(SceneIconButtonStyle(ink: ink.primary))
            .accessibilityLabel(Text("common.settings"))
            .accessibilityIdentifier(AccessibilityID.Scene.settingsButton)
            .padding(.trailing, 6)
        }
        .frame(minHeight: NotebookMetrics.minimumHitTarget)
        .sceneVeil(ink)
        // A container of its own, so that its place in VoiceOver's order is the header's as a whole (outside review A-16).
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(40)
    }

    private func landingCard(_ landing: NotificationLanding) -> some View {
        NotificationLandingCard(
            landing: landing,
            onFeedback: { notificationID, useful in
                Task { await model.landingFeedback(useful: useful, for: notificationID) }
            },
            onDismiss: { model.dismissLanding() },
            onCheckIn: actions.checkIn
        )
        // Each notification its own card: an answer given on one is never shown, or sent, as the next one's.
        .id(landing.notificationID)
        .padding(.horizontal, NotebookMetrics.trailingGutter)
        .transition(.opacity)
    }

    private func verdictBlock(_ words: SceneHomeWords, _ ink: SceneInk.Words, _ plan: SceneHomeSketch.Plan) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let verdict = frame.verdict {
                sentence(verdict.state, ink, firstPictureDay: verdict.firstPictureDay)
                    .modifier(SceneBackfillSpokenValue(fraction: verdict.backfillFill))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(AccessibilityID.Scene.chromeLine)
                    .accessibilitySortPriority(100)
                    .openingPart(.verdict, of: opening)
                // "Getting your history": the backfill's rule under the words, the column's width, quiet (as the classic Home's).
                if let fill = verdict.backfillFill {
                    BackfillRule(fraction: fill, progressInk: penInk(ink, plan), trackInk: ruleTrackInk(ink, plan))
                        .frame(height: 2)
                        .padding(.top, 2)
                        .accessibilityHidden(true)
                        .openingPart(.verdict, of: opening)
                }
            }
            if plan.showsWhenLink || frame.offersExample {
                firstRunLinks(plan, ink)
                    .padding(.leading, -6)
                    .accessibilitySortPriority(98)
                    .openingPart(.summary, of: opening)
            }
            if frame.layout.showsSummary, let why = SceneHomeText.why(words.why) {
                why
                    .notebookText(.homeSummary, ink: ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: Self.whyLineMaxWidth, alignment: .leading)
                    .accessibilityIdentifier(AccessibilityID.Scene.summary)
                    .accessibilitySortPriority(99)
                    .openingPart(.summary, of: opening)
            }
        }
        .padding(.leading, Self.columnLeading)
        .padding(.trailing, Self.columnTrailing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sceneVeil(ink)
    }

    /// The first run's two quiet links (U-1 step 1, the lead's change of 23 November 2026): "See an example" (while Home offers it,
    /// `ExampleEntry`) and "What comes when", which opens the first-run page as a sheet, as an entry does (`HomeDetailSheet` opens
    /// `FirstRunDetailPage` for the slope while there is no settled picture). On one line, the words 24 pt apart, where both fit;
    /// one under the other where they do not (`RowOrColumnLayout`).
    ///
    /// Their ink (24 November 2026, `SceneHomeSketch.Plan.penTakesWordsInk`, `penInk`): pen blue on paper, where the pen is the
    /// notebook's own; over a painted picture (the first run can paint: an unsettled snapshot paints its sky once this morning's
    /// main sleep is in the store) the words' ink, `ink.primary`, by the daylight the painting is lit at and under the verdict's
    /// veil (D-UI-17), as the verdict above them and the backfill's rule. Pen blue by the appearance would be dark on a night
    /// sky, light on a day sky.
    private func firstRunLinks(_ plan: SceneHomeSketch.Plan, _ ink: SceneInk.Words) -> some View {
        let linkInk: Color? = penInk(ink, plan)
        return RowOrColumnLayout(rowSpacing: Self.linkSpacing, columnSpacing: 0) {
            if frame.offersExample {
                ExampleLink(identifier: AccessibilityID.Scene.exampleLink, ink: linkInk, action: actions.seeExample)
            }
            if plan.showsWhenLink {
                Button(action: { actions.openDetail(.slope) }) {
                    LabelStampLayout(alignment: .center, gap: 2) {
                        Text("scene.firstRun.whenLink")
                            .fixedSize(horizontal: false, vertical: true)
                        LinkChevron()
                    }
                }
                .buttonStyle(.notebookLink(.regular, ink: linkInk))
                .accessibilityIdentifier(AccessibilityID.Scene.firstRunWhenLink)
            }
        }
    }

    /// The verdict's words, in Home's largest type, at most three lines; the links the classic Home's line holds are here too.
    @ViewBuilder
    private func sentence(
        _ state: SceneChromeState, _ ink: SceneInk.Words, firstPictureDay: FirstPictureOutlook.FirstPictureDay?
    ) -> some View {
        switch state {
        case .notice(let notice):
            verdictText(Text(notice.key), state, ink)
        case .firstRun(let status):
            verdictText(Text(status.key(firstPictureDay: firstPictureDay)), state, ink)
        case .subtitle(let text):
            verdictText(Text(verbatim: text), state, ink)
                .privacySensitive()
        case .setup(let prompt):
            Button(action: actions.openSetup) {
                verdictText(Text(prompt.key), state, ink)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("scene.setup.hint"))
            .accessibilityIdentifier(AccessibilityID.Scene.setupPrompt)
        case .trialEndingSoon:
            Button(action: actions.openTrialPaywall) {
                verdictText(Text("scene.trialEndingSoon"), state, ink)
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text("scene.trialEndingSoon.hint"))
            .accessibilityIdentifier(AccessibilityID.Scene.trialEndingSoon)
        case .pendingEntitlement, .locked, .empty:
            EmptyView()
        }
    }

    private func verdictText(_ text: Text, _ state: SceneChromeState, _ ink: SceneInk.Words) -> some View {
        text
            .notebookText(.homeVerdict, ink: ink.primary)
            .lineLimit(3)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .changesAsPaper(at: "home.verdict", content: MotionFingerprint.of(String(describing: state)))
    }

    // MARK: - Taps on the picture

    /// The sky's piece and the figure are buttons too: each opens the page its annotation does.
    @ViewBuilder
    private func taps(_ geometry: SceneGeometry) -> some View {
        let entries: [HomeLayout.Entry] = frame.readouts.isLoaded && frame.layout.showsValues ? frame.layout.entries : []
        if entries.contains(.weather), !geometry.skyRect.isEmpty {
            tap(on: geometry.skyRect, identifier: AccessibilityID.Scene.skyPiece) { actions.openDetail(.weather) }
        }
        if entries.contains(.figureAge) {
            tap(on: geometry.figureRect, identifier: AccessibilityID.Scene.figure) { actions.openDetail(.figureAge) }
        }
    }

    private func tap(on rect: CGRect, identifier: String, action: @escaping () -> Void) -> some View {
        let width: CGFloat = max(rect.width, NotebookMetrics.minimumHitTarget)
        let height: CGFloat = max(rect.height, NotebookMetrics.minimumHitTarget)
        return Button(action: action) {
            Color.clear
                .frame(width: width, height: height)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        // The annotation that names the same part is the accessible way in.
        .accessibilityHidden(true)
        .accessibilityIdentifier(identifier)
        .position(x: rect.midX, y: rect.midY)
    }

    // MARK: - The notes

    /// Where the notes go: on the picture, as a list, or (nil) nowhere yet, while a measure is missing. With no notes the words
    /// still go into the list when they would come down onto the figure (a first run at a large text size).
    private func arrange(
        _ words: SceneHomeWords, _ geometry: SceneGeometry, _ parameters: SceneParameters
    ) -> SceneAnnotationLayout.Arrangement? {
        let seated: Bool = parameters.posture == .resting || parameters.posture == .reading
        let scene: SceneAnnotationLayout.Scene? = textBlockHeight.map { height in
            SceneAnnotationLayout.Scene(
                geometry: geometry, figureU: parameters.position, seated: seated,
                textBlockBottom: insets.top + Self.columnTop + height, stripTop: size.height - (footHeight ?? 0)
            )
        }
        guard !words.annotations.isEmpty else {
            return scene.map { $0.textClearsFigure } == false ? .list : .onPicture([])
        }
        guard let scene, footHeight != nil else { return nil }
        var items: [SceneAnnotationLayout.Item] = []
        for annotation in words.annotations {
            let kind: SceneAnnotationLayout.Kind = annotation.kind.layoutKind
            guard let measuredSize = measured[kind] else { return nil }
            items.append(SceneAnnotationLayout.Item(kind: kind, size: measuredSize))
        }
        return SceneAnnotationLayout.arrange(
            items, on: scene, textFitsPicture: !dynamicTypeSize.isAccessibilitySize, groundGivesWay: frame.layout.showsSessionEntry
        )
    }

    private func annotations(
        _ placed: [SceneAnnotationLayout.Placed], _ words: SceneHomeWords, _ ink: SceneInk, _ plan: SceneHomeSketch.Plan
    ) -> some View {
        ForEach(placed, id: \.kind) { one in
            if let annotation = words.annotations.first(where: { $0.kind.layoutKind == one.kind }) {
                let zoneWords: SceneInk.Words = inkWords(ink, zone(of: annotation.kind), plan)
                ZStack(alignment: .topLeading) {
                    SceneLeaderView(leader: one.leader, ink: zoneWords.primary)
                    SceneAnnotationView(annotation: annotation, words: zoneWords, action: { actions.openDetail(annotation.kind.entry) })
                        .frame(width: one.frame.width, height: one.frame.height)
                        .sceneVeil(zoneWords)
                        .position(x: one.frame.midX, y: one.frame.midY)
                        .accessibilitySortPriority(Double(90 - order(of: annotation.kind)))
                }
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .openingPart(openingPart(of: annotation.kind), of: opening)
            }
        }
    }

    // MARK: - The Notebook's handle

    /// Where the handle stands: in the band from the lowest ground note (or, with the notes as a list or none on the ground, the
    /// bare sand under the figure's feet) to the foot's measured top, with its caption while it lives, off the accessibility
    /// sizes, measured. Nil until the foot is measured and the notes have their place. Never over the figure: where the strip
    /// comes up over the ground (the largest text sizes) there is no band and no handle; the header's button and the swipe remain.
    private func handlePlacement(_ arrangement: SceneAnnotationLayout.Arrangement?, _ geometry: SceneGeometry) -> SceneNotebookHandle.Placed? {
        guard let footHeight, let arrangement else { return nil }
        let footTop: CGFloat = size.height - footHeight
        let captionShows: Bool = showsHandleCaption && !dynamicTypeSize.isAccessibilitySize
        let caption: CGSize? = captionShows ? handleCaptionSize : nil
        let notes: [SceneAnnotationLayout.Placed]
        switch arrangement {
        case .onPicture(let placed): notes = placed
        case .list: notes = []
        }
        let top: CGFloat = SceneNotebookHandle.bandTop(notes: notes, geometry: geometry)
        return SceneNotebookHandle.place(bandTop: top, footTop: footTop, width: size.width, caption: caption)
    }

    /// The handle in the ground zone's ink; it arrives with the strip in the opening and opens the Notebook as the header's button does.
    private func handleView(_ placed: SceneNotebookHandle.Placed, _ ink: SceneInk, _ plan: SceneHomeSketch.Plan) -> some View {
        let groundWords: SceneInk.Words = inkWords(ink, .ground, plan)
        let chalk: Bool = plan.onPaper ? colorScheme == .dark : SceneInkTable.usesChalk(.ground, night: ink.night)
        return SceneNotebookHandleView(
            placed: placed, words: groundWords, chalk: chalk, increasedContrast: ink.increasedContrast, pull: pull,
            open: actions.openNotebook
        )
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .openingPart(.sceneStrip, of: opening)
    }

    #if DEBUG
    /// Where the figure's frames reach (`SceneGeometry.figureZones`), one invisible element per zone, for the UI tests that hold
    /// the words off the figure (`DebugLaunchScreen.marksFigureReach`). Nothing to see and nothing to touch.
    private func figureReachMarks(_ geometry: SceneGeometry) -> some View {
        let zones: [CGRect] = geometry.figureZones
        return ZStack(alignment: .topLeading) {
            ForEach(zones.indices, id: \.self) { index in
                let zone: CGRect = zones[index]
                Color.clear
                    .frame(width: max(zone.width, 1), height: max(zone.height, 1))
                    .accessibilityElement()
                    .accessibilityLabel(Text(verbatim: "figure reach \(index)"))
                    .accessibilityIdentifier(AccessibilityID.Scene.figureReach(index))
                    .position(x: zone.midX, y: zone.midY)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }
    #endif

    private func order(of kind: SceneHomeWords.Annotation.Kind) -> Int {
        SceneHomeWords.Annotation.Kind.allCases.firstIndex(of: kind) ?? 0
    }

    /// Each note drawn invisibly, for its size (its words at the current text size, in the language shown).
    private func measurers(_ words: SceneHomeWords, _ ink: SceneInk, _ plan: SceneHomeSketch.Plan) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(words.annotations, id: \.kind) { annotation in
                let zoneWords: SceneInk.Words = inkWords(ink, zone(of: annotation.kind), plan)
                let key: SceneAnnotationLayout.Kind = annotation.kind.layoutKind
                SceneAnnotationView(annotation: annotation, words: zoneWords)
                    .onGeometryChange(for: CGSize.self) { proxy in
                        proxy.size
                    } action: { newSize in
                        if measured[key] != newSize { measured[key] = newSize }
                    }
            }
            // The handle's caption on its one line.
            SceneNotebookHandleCaption(ink: ink.words(in: .ground).primary)
                .onGeometryChange(for: CGSize.self) { proxy in
                    proxy.size
                } action: { newSize in
                    if handleCaptionSize != newSize { handleCaptionSize = newSize }
                }
        }
        .hidden()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

/// The backfill's rule's three words for VoiceOver on the verdict, never a number (as the classic Home's `TodayLine`).
private struct SceneBackfillSpokenValue: ViewModifier {
    let fraction: Double?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let fraction {
            content.accessibilityValue(Text(QualitativeProgressValue.key(for: ProgressBucket.bucket(fraction: fraction))))
        } else {
            content
        }
    }
}

extension SceneHomeWords.Annotation.Kind {
    /// The placement's kind for the same note. The two enums live in modules that do not see each other (AppPresentation and
    /// SceneRendering); the switch, unlike a match by name, stops the build when either changes (outside review A-32).
    var layoutKind: SceneAnnotationLayout.Kind {
        switch self {
        case .energy: .energy
        case .you: .you
        case .recovery: .recovery
        case .road: .road
        }
    }
}
