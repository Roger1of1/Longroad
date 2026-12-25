import AppCore
import AppPresentation
import SceneEngine
import SceneRendering
import SwiftUI

/// What is laid over the scene Home's picture at one moment (`HomeScenePage`): the header (the date, the notebook button and the
/// settings button), a notification's landing card, the verdict (and on the first run its two links), the Notebook's handle, and
/// the taps on the sky's piece and the figure. All of it in the ink of the time of day (`SceneInk`). No line under the verdict says
/// why (Roger, 28 November 2026, the UI text audit's L1), and since 1 December 2026 no notes stand on the picture: Roger, "人上面有
/// 那个 energy you today recovery 那些东西，完全就是就是一个累赘，完全就是遮住的，一点用都没有。那一块要整个去掉，就整个 app 给它做的干净一点"
/// (the Energy, You today, Recovery and Day so far notes over the figure were a burden and covered it; D-UI-23). The same readings
/// are the Notebook's Today cards, each opening the same page.
///
/// Nothing is guessed (20 November 2026, outside review A-1): the text column at the top (the date, a landing card, the verdict
/// and, on the first run, its two links) is measured here, the strip at the foot by the page (`footHeight`). The column stands on
/// the picture while it ends above the figure; where it would come down onto the figure (a large text size, a three-line verdict on
/// a small screen, a landing card) it scrolls in a view that ends above the figure (`SceneTextColumn`), so no word lies over it
/// (26 November 2026, Roger on his phone).
///
/// The Notebook's handle (21 November 2026, `SceneNotebookHandle`) stands in the band between the ground line's low end (or the
/// figure's lowest reach, where that is lower) and the foot's measured top: its grabber and, while its life lasts and off the
/// accessibility text sizes, its measured one-line caption; the grabber alone where the caption does not fit; nothing where not
/// even that does. A drag up from anything here but the column's scroll view pulls the Notebook up (`NotebookPull`).
///
/// On a sample day (`sample`, D-UI-25) the stamp stands where the date does, and the sample's words where the day's do.
struct SceneHomeOverlay: View {
    let model: SceneScreenModel
    let frame: HomeFrame
    let date: Date
    let size: CGSize
    let insets: EdgeInsets
    let mentionsWhoop: Bool
    let noted: NotedSegment?
    let actions: HomeActions
    /// The cold launch's opening; nil where nothing plays (`HomeScenePage.openingForParts`).
    let opening: HomeOpening?
    let onDataRead: () -> Void
    /// The text column's measured height (the date to the verdict, or to the first run's links; without the status bar's inset).
    @Binding var textBlockHeight: CGFloat?
    /// The measured height of what stands at the foot: the strip, and a focus session's card over it (`HomeScenePage`).
    let footHeight: CGFloat?
    /// The Notebook handle's caption, measured at the current text size.
    @Binding var handleCaptionSize: CGSize?
    /// The handle's caption still shows (the page decides it as Home comes into sight).
    let showsHandleCaption: Bool
    /// The Notebook pulled up by hand (`NotebookPull`, the page's): on everything here but the column's scroll view, which scrolls.
    let pull: NotebookPull
    /// The sample day's stamp and words; nil on the person's own Home.
    var sample: SceneSampleChrome? = nil

    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = NotebookMetrics.marginIcon
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    /// Home offers Details here, and Settings: always on the person's own Home, on a sample day as it asks.
    private var opensDetails: Bool { sample?.showsDetails ?? true }
    private var opensSettings: Bool { sample?.showsSettings ?? true }
    /// The picture's parts answer a touch: always on the person's own Home, on a sample day where its readings stand in the foot card.
    private var partsAnswer: Bool { sample.map { $0.choices == nil } ?? true }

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
    /// The column's air under the status bar.
    private static let columnTop: CGFloat = 2
    /// The air under the column's last line inside its scroll view.
    private static let scrollFoot: CGFloat = 8

    var body: some View {
        let parameters: SceneParameters = model.parameters(at: date, under: model.chrome)
        let figureBody: SceneFigureBody? = SceneHomePicture.figureBody(
            model: model, parameters: parameters, at: date, isSample: sample != nil
        )
        // The same context as the picture's (`SceneHomePicture`): the bottom inset moves the ground.
        let sceneContext: SceneRenderContext = .appFullScreen(screenBottomInset: insets.bottom)
        let geometry = SceneGeometry(size: size, parameters: parameters, context: sceneContext, figureBody: figureBody)
        let ink = SceneInk(
            daylight: SceneDaylight(at: date, calendar: .autoupdatingCurrent), contrast: contrast, reduceTransparency: reduceTransparency
        )
        let plan: SceneHomeSketch.Plan = SceneHomePicture.plan(model: model, at: date)
        let scrolls: Bool = columnPlacement(geometry) == .scrolls
        let placedHandle: SceneNotebookHandle.Placed? = plan.showsHandle && opensDetails ? handlePlacement(geometry) : nil
        ZStack(alignment: .topLeading) {
            // The parts a drag up pulls the Notebook from (`NotebookPull`): the taps on the picture and the words on it. The space
            // between them is the picture's, which pulls too.
            ZStack(alignment: .topLeading) {
                if plan.pictureOpensPages, partsAnswer {
                    taps(geometry)
                }
                // While the days to try are up, a touch on him draws the next one.
                if let choices = sample?.choices, let next = choices.next {
                    tap(on: geometry.figureRect, identifier: AccessibilityID.Scene.figure) { choices.choose(next) }
                }
                if !scrolls {
                    column(ink, plan)
                        .padding(.top, insets.top + Self.columnTop)
                        .frame(width: size.width, alignment: .topLeading)
                }
            }
            .notebookPull(pull, isOn: opensDetails, open: actions.openNotebook)
            // The scroll view keeps a vertical drag for its scrolling.
            if scrolls {
                scrollingColumn(ink, plan, geometry)
            }
            // The handle takes its own taps and pulls (`SceneNotebookHandleView`).
            if let placedHandle {
                handleView(placedHandle, ink, plan)
            }
            #if DEBUG
            if DebugLaunchScreen.marksScene {
                sceneMarks(geometry, handle: placedHandle)
            }
            #endif
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background(alignment: .topLeading) { captionMeasurer(ink) }
        .onChange(of: frame.readouts.isLoaded, initial: true) { _, isLoaded in
            if isLoaded { onDataRead() }
        }
    }

    // MARK: - The column under the status bar

    /// Where the text column stands (`SceneTextColumn`): on the picture until it is measured and while it ends above the figure;
    /// in a scroll view that ends above the figure where it would come down onto it.
    private func columnPlacement(_ geometry: SceneGeometry) -> SceneTextColumn.Placement {
        guard let textBlockHeight else { return .onPicture }
        let column = SceneTextColumn(
            geometry: geometry, textBottom: insets.top + Self.columnTop + textBlockHeight, stripTop: size.height - (footHeight ?? 0)
        )
        return column.placement
    }

    /// The date, a landing card and the verdict (with the first run's links); its height is measured (`textBlockHeight`) wherever
    /// it stands.
    private func column(_ ink: SceneInk, _ plan: SceneHomeSketch.Plan) -> some View {
        let top: SceneInk.Words = inkWords(ink, .skyTop, plan)
        return VStack(alignment: .leading, spacing: 8) {
            header(top)
            if let landing = model.landing {
                landingCard(landing)
            }
            if let sample {
                sampleBlock(sample, top, plan)
            } else if plan.showsWords {
                verdictBlock(top, plan)
            }
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            if textBlockHeight != height { textBlockHeight = height }
        }
    }

    /// The column in a scroll view between the status bar and the figure's head (`SceneTextColumn.scrollBottom`), where on the
    /// picture it would come down onto the figure. Before 26 November 2026 the list of notes this grew from ran on down to the
    /// strip, over the figure, on a veil: at a large text size the words covered the figure (Roger, on his phone).
    private func scrollingColumn(_ ink: SceneInk, _ plan: SceneHomeSketch.Plan, _ geometry: SceneGeometry) -> some View {
        let stripTop: CGFloat = size.height - (footHeight ?? 0)
        let bottom: CGFloat = SceneTextColumn.scrollBottom(figureZones: geometry.figureZones, stripTop: stripTop)
        return ScrollView {
            column(ink, plan)
                .padding(.top, Self.columnTop)
                .padding(.bottom, Self.scrollFoot)
                .frame(width: size.width, alignment: .topLeading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: size.width, height: max(bottom - insets.top, 0))
        .padding(.top, insets.top)
        .accessibilityIdentifier(AccessibilityID.Scene.textScroll)
    }

    private func header(_ ink: SceneInk.Words) -> some View {
        HStack(spacing: 0) {
            dateOrStamp(ink)
                .padding(.leading, Self.columnLeading)
            Spacer(minLength: 8)
            if opensDetails {
                Button(action: actions.openNotebook) { detailsLabel }
                    .buttonStyle(SceneIconButtonStyle(ink: ink.primary))
                    .accessibilityLabel(Text("scene.notebook.button"))
                    .accessibilityIdentifier(AccessibilityID.Scene.notebookButton)
            }
            if opensSettings {
                Button(action: actions.openSettings) {
                    MarkImage(.settings)
                        .frame(width: iconSize, height: iconSize)
                }
                .buttonStyle(SceneIconButtonStyle(ink: ink.primary))
                .accessibilityLabel(Text("common.settings"))
                .accessibilityIdentifier(AccessibilityID.Scene.settingsButton)
            }
        }
        .padding(.trailing, 6)
        .frame(minHeight: NotebookMetrics.minimumHitTarget)
        .sceneVeil(ink)
        // A container of its own, so that its place in VoiceOver's order is the header's as a whole (outside review A-16).
        .accessibilityElement(children: .contain)
        .accessibilitySortPriority(40)
    }

    /// The day the picture is of: today's date, or the sample's stamp, outlined so that it does not read as a date.
    @ViewBuilder
    private func dateOrStamp(_ ink: SceneInk.Words) -> some View {
        if let sample {
            headerLabel(Text(sample.stamp), ink)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .overlay {
                    RoundedRectangle(cornerRadius: 4).strokeBorder(ink.secondary, lineWidth: NotebookMetrics.hairline)
                }
                .accessibilityIdentifier(AccessibilityID.Sample.stamp)
        } else {
            TimelineView(.everyMinute) { context in
                headerLabel(Text(AppClock.shown(context.date), format: .dateTime.weekday(.wide).month(.wide).day()), ink)
            }
        }
    }

    private func headerLabel(_ text: Text, _ ink: SceneInk.Words) -> some View {
        text
            .notebookText(.headerLabel, ink: ink.secondary)
            .textCase(.lowercase)
            .fixedSize(horizontal: false, vertical: true)
    }

    /// The button that opens Details says its name: nobody guessed the page icon (D-UI-25). At the accessibility text sizes, where
    /// the word would leave the date no room, the icon stands for it.
    @ViewBuilder
    private var detailsLabel: some View {
        if dynamicTypeSize.isAccessibilitySize {
            MarkImage(.page)
                .frame(width: iconSize, height: iconSize)
        } else {
            Text("scene.notebook.button")
                .notebookFont(NotebookFont.button)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 8)
        }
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

    private func verdictBlock(_ ink: SceneInk.Words, _ plan: SceneHomeSketch.Plan) -> some View {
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
        }
        .padding(.leading, Self.columnLeading)
        .padding(.trailing, Self.columnTrailing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sceneVeil(ink)
    }

    /// A sample day's words: its headline (its own sentence where it has none), the quieter line, the thin rule and the link.
    private func sampleBlock(_ sample: SceneSampleChrome, _ ink: SceneInk.Words, _ plan: SceneHomeSketch.Plan) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            sampleHeadline(sample, ink)
                .modifier(SceneBackfillSpokenValue(fraction: sample.progress))
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(AccessibilityID.Scene.chromeLine)
                .accessibilitySortPriority(100)
            if let line = sample.line {
                Text(line)
                    .notebookText(.lead, ink: ink.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier(AccessibilityID.Sample.line)
                    .accessibilitySortPriority(99)
                    .answersAtOnce(line)
            }
            if let progress = sample.progress {
                BackfillRule(fraction: progress, progressInk: penInk(ink, plan), trackInk: ruleTrackInk(ink, plan))
                    .frame(height: 2)
                    .padding(.top, 2)
                    .accessibilityHidden(true)
            }
            if let link = sample.link {
                penLink(Text(link.title), ink, plan, open: link.open)
                    .accessibilityIdentifier(link.identifier)
                    .accessibilitySortPriority(98)
            }
        }
        .padding(.leading, Self.columnLeading)
        .padding(.trailing, Self.columnTrailing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sceneVeil(ink)
    }

    /// The sample's largest words: its own, as a button where they ask for something (as "Add your birthday" does on Home); without
    /// any, the sample day's own sentence.
    @ViewBuilder
    private func sampleHeadline(_ sample: SceneSampleChrome, _ ink: SceneInk.Words) -> some View {
        if let headline = sample.headline {
            Group {
                if let open = headline.open {
                    Button(action: open) {
                        headlineText(Text(verbatim: headline.text), ink)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(Text("scene.setup.hint"))
                } else {
                    headlineText(Text(verbatim: headline.text), ink)
                }
            }
            .accessibilityIdentifier(headline.identifier ?? "")
            .answersAtOnce(headline.text)
        } else if let verdict = frame.verdict {
            sentence(verdict.state, ink, firstPictureDay: verdict.firstPictureDay)
        }
    }

    /// A pen link with its chevron, its words on the column's edge.
    private func penLink(
        _ words: Text, _ ink: SceneInk.Words, _ plan: SceneHomeSketch.Plan, open: @escaping () -> Void
    ) -> some View {
        Button(action: open) {
            LabelStampLayout(alignment: .center, gap: 2) {
                words
                    .fixedSize(horizontal: false, vertical: true)
                LinkChevron()
            }
        }
        .buttonStyle(.notebookLink(.regular, ink: penInk(ink, plan)))
        .padding(.leading, -6)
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

    /// The verdict's words, in Home's largest type, at most three lines; the links the classic Home's line holds are here too. A
    /// settled day's own sentence carries `AccessibilityID.Scene.dayVerdict` (the container keeps `chromeLine` in every state); an
    /// unsettled picture's sentence, which a first run without a ready night source can show, carries none (an empty identifier
    /// keeps the view's structure the same either way).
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
                .accessibilityIdentifier(model.hasSettledSnapshot ? AccessibilityID.Scene.dayVerdict : "")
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
        headlineText(text, ink)
            .changesAsPaper(at: "home.verdict", content: MotionFingerprint.of(String(describing: state)))
    }

    /// The largest words over the picture, whoever says them.
    private func headlineText(_ text: Text, _ ink: SceneInk.Words) -> some View {
        text
            .notebookText(.homeVerdict, ink: ink.primary)
            .lineLimit(3)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Taps on the picture

    /// The sky's piece and the figure are buttons too, on a settled morning (`SceneHomeSketch.Plan.pictureOpensPages`): the sky's
    /// opens the Energy page, the figure's the page of today's age, once Home's readouts are read and while Home shows those
    /// entries. Hidden from VoiceOver: the Notebook's button in the header is its way to the same pages (the Notebook's Today cards).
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
        // A shortcut for touch: VoiceOver reaches the same pages through the Notebook (the header's button).
        .accessibilityHidden(true)
        .accessibilityIdentifier(identifier)
        .position(x: rect.midX, y: rect.midY)
    }

    // MARK: - The Notebook's handle

    /// Where the handle stands: in the band from the ground line's low end (or the figure's lowest reach, where that is lower) to
    /// the foot's measured top, with its caption while it lives, off the accessibility sizes, measured. Nil until the foot is
    /// measured. Never over the figure: where the strip comes up over the ground (the largest text sizes) there is no band and no
    /// handle; the header's button and the swipe remain.
    private func handlePlacement(_ geometry: SceneGeometry) -> SceneNotebookHandle.Placed? {
        guard let footHeight else { return nil }
        let footTop: CGFloat = size.height - footHeight
        let captionShows: Bool = showsHandleCaption && !dynamicTypeSize.isAccessibilitySize
        let caption: CGSize? = captionShows ? handleCaptionSize : nil
        let top: CGFloat = SceneNotebookHandle.bandTop(geometry: geometry)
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
    /// DEBUG's marks for the UI tests (`DebugLaunchScreen.marksScene`): one invisible element per zone where the figure's frames
    /// reach (`SceneGeometry.figureZones`), which the tests hold the words off; and one where the Notebook's handle takes its touches
    /// (its target), which is hidden from VoiceOver and has no element of its own a test could find. Nothing to see and nothing to
    /// touch: a tap on the handle's mark lands on the handle.
    private func sceneMarks(_ geometry: SceneGeometry, handle: SceneNotebookHandle.Placed?) -> some View {
        let zones: [CGRect] = geometry.figureZones
        return ZStack(alignment: .topLeading) {
            ForEach(zones.indices, id: \.self) { index in
                mark(on: zones[index], label: "figure reach \(index)", identifier: AccessibilityID.Scene.figureReach(index))
            }
            if let handle, handle.mode != .none {
                mark(on: handle.target, label: "notebook handle", identifier: AccessibilityID.Scene.handleMark)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    private func mark(on rect: CGRect, label: String, identifier: String) -> some View {
        Color.clear
            .frame(width: max(rect.width, 1), height: max(rect.height, 1))
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: label))
            .accessibilityIdentifier(identifier)
            .position(x: rect.midX, y: rect.midY)
    }
    #endif

    /// The handle's caption drawn invisibly on its one line, for its size (at the current text size, in the language shown).
    private func captionMeasurer(_ ink: SceneInk) -> some View {
        SceneNotebookHandleCaption(ink: ink.words(in: .ground).primary)
            .onGeometryChange(for: CGSize.self) { proxy in
                proxy.size
            } action: { newSize in
                if handleCaptionSize != newSize { handleCaptionSize = newSize }
            }
            .hidden()
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}

extension View {
    /// Words that change under a finger: when `content` changes, the new ones are there in a plain 0.12 s fade in place
    /// (`NotebookMotion.Answer.words`), with no fold and no slide (`changesAsPaper` is for words that change by themselves). The same
    /// fade under Reduce Motion; at once in the still mode.
    func answersAtOnce<Content: Equatable>(_ content: Content) -> some View {
        modifier(AnswerWords(content: content))
    }
}

private struct AnswerWords<Words: Equatable>: ViewModifier {
    let content: Words

    @Environment(\.notebookMotion) private var motion

    init(content: Words) {
        self.content = content
    }

    func body(content view: Content) -> some View {
        // New words are a new view, so the two cross over; told apart by their description, because a catalogue key cannot be hashed.
        ZStack(alignment: .topLeading) {
            view
                .id(MotionFingerprint.of(String(describing: content)))
                .transition(.opacity)
        }
        .animation(motion == .still ? nil : NotebookMotion.Answer.words.animation, value: content)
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
